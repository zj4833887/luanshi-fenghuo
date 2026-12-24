extends Node

const ItemDatabase := preload("res://game/scripts/item_database.gd")

const STACK_LINEAR := "linear"
const STACK_DIMINISHING := "diminishing"
const STACK_EXPONENTIAL := "exponential"

const STACK_CAPS := {
    "G01": 5, "G02": 5, "G03": 1, "G04": 1, "G05": 1, "G06": 5, "G07": 1, "G08": 1,
    "W01": 5, "W02": 5, "W03": 1, "W04": 5, "W05": 1, "W06": 5, "W07": 1, "W08": 1,
    "H01": 5, "H02": 1, "H03": 1, "H04": 5, "H05": 1, "H06": 5, "H07": 1, "H08": 1,
    "F01": 5, "F02": 5, "F03": 1, "F04": 5, "F05": 1, "F06": 5, "F07": 1, "F08": 1,
    "E01": 5, "E02": 5, "E03": 1, "E04": 5, "E05": 1, "E06": 5, "E07": 1, "E08": 1,
    "R01": 1, "R02": 1, "R03": 1, "R04": 1, "R05": 1, "R06": 1, "R07": 1, "R08": 1,
    "C01": 1, "C02": 1, "C03": 1, "C04": 1, "C05": 1
}

const STACK_KINDS := {
    "G01": "linear", "G02": "linear", "G04": "linear", "G05": "linear", "G06": "linear",
    "W01": "linear", "W02": "linear", "W04": "linear", "W06": "linear",
    "H01": "diminishing", "H02": "linear", "H04": "linear", "H05": "linear", "H06": "diminishing",
    "F01": "diminishing", "F02": "linear", "F04": "linear", "F06": "diminishing",
    "E01": "linear", "E02": "linear", "E04": "linear", "E06": "linear",
    "R01": "linear", "R02": "linear", "R03": "linear", "R04": "linear", "R05": "linear",
    "R06": "linear", "R07": "linear", "R08": "linear"
}

## Cross-element synergies. The five 3-piece sets are vertical (stack one
## element); these are horizontal, so a run can chase a second build without
## abandoning the first. Threshold is 2 + 2 so it comes online earlier than a
## 3-piece set and gives players a reason to mix elements at all.
const SYNERGY_THRESHOLD := 2
const SYNERGIES := {
    "steam": {"elements": ["火", "水"], "name": "蒸云"},
    "melt": {"elements": ["金", "火"], "name": "熔甲"},
    "bulwark": {"elements": ["木", "土"], "name": "壁垒"},
    "frost_armor": {"elements": ["水", "土"], "name": "霜甲"},
    "shatter": {"elements": ["金", "水"], "name": "碎冰"},
    "wildfire": {"elements": ["火", "木"], "name": "燎原"},
    "thorn": {"elements": ["金", "木"], "name": "荆棘"},
    "avalanche": {"elements": ["土", "金"], "name": "崩山"},
}

var _counts: Dictionary = {}
var _cooldowns: Dictionary = {}
var _counters: Dictionary = {}
var _interval_elapsed: Dictionary = {}
var _burning_until: Dictionary = {}
var _owner_player: Node
var _connected: bool = false
var _active_sets: Dictionary = {}
var _active_synergies: Dictionary = {}
var _trigger_accumulator: float = 0.0

func setup(player_node: Node) -> void:
    _owner_player = player_node
    if _connected or CombatEventBus == null:
        return
    CombatEventBus.combat_event.connect(_on_combat_event)
    _connected = true

func _exit_tree() -> void:
    if _connected and CombatEventBus != null:
        CombatEventBus.combat_event.disconnect(_on_combat_event)
        _connected = false

func _process(delta: float) -> void:
    if _owner_player == null or not is_instance_valid(_owner_player):
        return
    if not BattleAuthority.is_authority:
        return
    _trigger_accumulator += delta
    if _trigger_accumulator < 0.5:
        return
    var step := _trigger_accumulator
    _trigger_accumulator = 0.0
    _tick_interval_items(step)
    _cleanup_burn_marks()

func add_item(item: Dictionary) -> bool:
    var item_id: String = item.get("id", "")
    if item_id == "":
        return false
    var cap: int = int(STACK_CAPS.get(item_id, 1))
    var current: int = int(_counts.get(item_id, 0))
    if current >= cap:
        return false
    _counts[item_id] = current + 1
    _refresh_element_sets()
    return true

func clear() -> void:
    _counts.clear()
    _cooldowns.clear()
    _counters.clear()
    _interval_elapsed.clear()
    _burning_until.clear()
    _active_sets.clear()
    _active_synergies.clear()

func stack_count(item_id: String) -> int:
    return int(_counts.get(item_id, 0))

## Every item id this player currently holds at least one of. Used by the boss
## relic roll so a run never drops a relic the party already owns.
func get_owned_item_ids() -> Array:
    var owned := []
    for item_id in _counts.keys():
        if int(_counts[item_id]) > 0:
            owned.append(str(item_id))
    return owned

func get_stack_value(item_id: String) -> float:
    var item: Dictionary = _find_item(item_id)
    if item.is_empty():
        return 0.0
    var stacks: int = int(_counts.get(item_id, 0))
    if stacks == 0:
        return 0.0
    var base: float = float(item.get("value", 0))
    var kind: String = STACK_KINDS.get(item_id, STACK_LINEAR)
    var multiplier := _item_multiplier()
    match kind:
        STACK_DIMINISHING:
            return base * (1.0 - pow(0.7, stacks)) / 0.3 * multiplier
        STACK_EXPONENTIAL:
            return base * pow(1.35, stacks - 1) * multiplier
    return base * stacks * multiplier

## "五行共鸣" prismatic hex doubles every item's effect value. Kept as a
## multiplier rather than mutating stacks so removing/restoring a snapshot
## never double-applies.
func _item_multiplier() -> float:
    if _owner_player == null or not is_instance_valid(_owner_player):
        return 1.0
    if _owner_player.has_method("_hex_item_multiplier"):
        return maxf(float(_owner_player.call("_hex_item_multiplier")), 1.0)
    return 1.0

func get_element_counts() -> Dictionary:
    var result: Dictionary = {}
    for item_id in _counts.keys():
        var item := _find_item(item_id)
        if item.is_empty():
            continue
        var element: String = item.get("element", "无")
        result[element] = int(result.get(element, 0)) + int(_counts[item_id])
    return result

func has_element_set(element: String, threshold: int = 3) -> bool:
    return int(get_element_counts().get(element, 0)) >= threshold

func get_active_element_sets() -> Dictionary:
    return _active_sets.duplicate()

func has_synergy(synergy_id: String) -> bool:
    return bool(_active_synergies.get(synergy_id, false))

## Human-readable list for the HUD, e.g. ["蒸云", "熔甲"].
func get_active_synergy_names() -> Array[String]:
    var names: Array[String] = []
    for synergy_id in SYNERGIES.keys():
        if bool(_active_synergies.get(synergy_id, false)):
            names.append(str(SYNERGIES[synergy_id].get("name", synergy_id)))
    return names

func _refresh_element_sets() -> void:
    var counts := get_element_counts()
    for element in ["金", "木", "水", "火", "土"]:
        var active: bool = int(counts.get(element, 0)) >= 3
        if active == bool(_active_sets.get(element, false)):
            continue
        _active_sets[element] = active
        if active:
            _apply_element_set_bonus(element)
    _refresh_synergies(counts)

func _refresh_synergies(counts: Dictionary) -> void:
    for synergy_id in SYNERGIES.keys():
        var config: Dictionary = SYNERGIES[synergy_id]
        var elements: Array = config.get("elements", [])
        if elements.size() < 2:
            continue
        var active := true
        for element in elements:
            if int(counts.get(str(element), 0)) < SYNERGY_THRESHOLD:
                active = false
                break
        if active == bool(_active_synergies.get(synergy_id, false)):
            continue
        _active_synergies[synergy_id] = active
        if active:
            _apply_synergy_bonus(synergy_id)

## Synergies are one-time unlocks per run, like the element sets: they reward a
## deliberate mix instead of a stack race, and never double-apply.
func _apply_synergy_bonus(synergy_id: String) -> void:
    if _owner_player == null or not is_instance_valid(_owner_player):
        return
    match synergy_id:
        "steam":
            # Fire + Water: burning enemies take extra damage and slow on hit.
            _owner_player.attack_damage = int(_owner_player.attack_damage * 1.08) + 3
        "melt":
            # Metal + Fire: crit-adjacent damage against armoured targets.
            _owner_player.attack_damage = int(_owner_player.attack_damage * 1.06) + 4
        "bulwark":
            var bulwark_health := maxi(int(_owner_player.maximum_health * 0.10), 40)
            _owner_player.maximum_health += bulwark_health
            _owner_player.current_health += bulwark_health
            _owner_player.health_changed.emit(
                _owner_player.current_health, _owner_player.maximum_health
            )
        "frost_armor":
            _owner_player.move_speed += 22.0
        "shatter":
            _owner_player.attack_cooldown = maxf(_owner_player.attack_cooldown * 0.94, 0.16)
        "wildfire":
            # Fire + Wood: damage-over-time builds get a flat damage lift so a
            # burn build keeps pace with a burst build.
            _owner_player.attack_damage = int(_owner_player.attack_damage * 1.05) + 2
            if "skill_damage" in _owner_player:
                _owner_player.skill_damage = int(_owner_player.skill_damage * 1.08) + 4
        "thorn":
            # Metal + Wood: trading hits is now part of the plan.
            var thorn_health := maxi(int(_owner_player.maximum_health * 0.06), 25)
            _owner_player.maximum_health += thorn_health
            _owner_player.current_health += thorn_health
            _owner_player.health_changed.emit(
                _owner_player.current_health, _owner_player.maximum_health
            )
        "avalanche":
            # Earth + Metal: heavy hits that break armour and shove the line.
            _owner_player.attack_damage = int(_owner_player.attack_damage * 1.07) + 3

func _apply_element_set_bonus(element: String) -> void:
    if _owner_player == null or not is_instance_valid(_owner_player):
        return
    match element:
        "金":
            _owner_player.attack_damage = int(_owner_player.attack_damage * 1.15) + 5
        "木":
            var bonus_health := maxi(int(_owner_player.maximum_health * 0.15), 50)
            _owner_player.maximum_health += bonus_health
            _owner_player.current_health += bonus_health
            _owner_player.health_changed.emit(
                _owner_player.current_health, _owner_player.maximum_health
            )
        "水":
            _owner_player.move_speed += 40.0
            _owner_player.attack_cooldown = maxf(_owner_player.attack_cooldown * 0.9, 0.18)
        "火":
            _owner_player.skill_damage = int(_owner_player.skill_damage * 1.15) + 8
            _owner_player.ultimate_damage = int(_owner_player.ultimate_damage * 1.15) + 8
        "土":
            var set_shield := maxi(int(_owner_player.maximum_health * 0.12), 60)
            BattleAuthority.request_shield(_owner_player.network_owner_id, set_shield)

func _find_item(item_id: String) -> Dictionary:
    for item in ItemDatabase.ITEMS:
        if item.get("id", "") == item_id:
            return item
    return {}

func _on_combat_event(event: Dictionary) -> void:
    if _owner_player == null or not is_instance_valid(_owner_player):
        return
    if not BattleAuthority.is_authority:
        return
    if event.get("source") != _owner_player:
        return
    var event_type: String = event.get("type", "")
    match event_type:
        "hit":
            _on_hit(event)
        "kill":
            _on_kill(event)
        "hurt":
            if BattleAuthority.is_authority:
                _on_hurt(event)
        "skill_cast":
            _on_skill_cast(event)

func _on_hit(event: Dictionary) -> void:
    var attack_id: int = int(event.get("attack_id", 0))
    var target_id: int = int(event.get("target_id", 0))
    var proc: float = float(event.get("proc", 1.0))
    var target: Node = event.get("target")
    var position: Vector2 = event.get("position", Vector2.ZERO)
    _run_trigger("hit", event, attack_id, target_id, proc, position, target)
    if has_element_set("火") and _try_set_proc(attack_id, target_id, proc):
        var spread := maxi(int(_owner_player.attack_damage * 0.35), 1)
        _aoe_damage(position, 150.0, spread, target_id)
    if has_element_set("水") and _try_set_proc(attack_id, target_id, proc):
        _slow_target(target, 0.35, 2.5)
    _apply_synergy_on_hit(target, position, attack_id, target_id, proc)

## Synergy procs are deliberately independent of the 3-piece set procs so a
## mixed build still fires when neither element reaches three pieces.
func _apply_synergy_on_hit(
    target: Node, position: Vector2, attack_id: int, target_id: int, proc: float
) -> void:
    if has_synergy("steam") and _try_set_proc(attack_id, target_id, proc):
        var steam := maxi(int(_owner_player.attack_damage * 0.3), 1)
        _aoe_damage(position, 130.0, steam, target_id)
        _slow_target(target, 0.3, 1.6)
    if has_synergy("melt") and _try_set_proc(attack_id, target_id, proc):
        var melt := maxi(int(_owner_player.attack_damage * 0.4), 1)
        _damage_target(target, melt)
    if has_synergy("shatter") and _is_slowed(target):
        var shatter := maxi(int(_owner_player.attack_damage * 0.28), 1)
        _damage_target(target, shatter)
    if has_synergy("wildfire") and _is_burning_id(target_id) and _try_set_proc(attack_id, target_id, proc):
        var wildfire := maxi(int(_owner_player.attack_damage * 0.22), 1)
        _aoe_damage(position, 120.0, wildfire, target_id)
    if has_synergy("thorn") and _try_set_proc(attack_id, target_id, proc):
        var thorn := maxi(int(_owner_player.maximum_health * 0.03), 4)
        BattleAuthority.request_heal(_owner_player.network_owner_id, thorn)
    if has_synergy("avalanche") and _try_set_proc(attack_id, target_id, proc):
        var avalanche := maxi(int(_owner_player.attack_damage * 0.26), 1)
        _damage_target(target, avalanche)
        _slow_target(target, 0.25, 1.2)

func _on_kill(event: Dictionary) -> void:
    var target_id: int = int(event.get("target_id", 0))
    _run_trigger(
        "kill",
        event,
        0,
        target_id,
        1.0,
        event.get("position", Vector2.ZERO),
        event.get("target")
    )

func _on_hurt(event: Dictionary) -> void:
    _run_trigger(
        "hurt",
        event,
        0,
        0,
        1.0,
        _owner_player.global_position,
        null
    )
    if has_element_set("土") and _ready_off_cooldown("set_earth", 12.0):
        var earth_shield := maxi(int(_owner_player.maximum_health * 0.12), 1)
        BattleAuthority.request_shield(_owner_player.network_owner_id, earth_shield)
    if has_synergy("frost_armor") and _ready_off_cooldown("synergy_frost", 9.0):
        _slow_area(_owner_player.global_position, 190.0, 0.4, 2.0)

func _on_skill_cast(event: Dictionary) -> void:
    var skill_name := str(event.get("skill", ""))
    var trigger := "ult" if skill_name == "ultimate" else "skill"
    _run_trigger(trigger, event, 0, 0, 1.0, _owner_player.global_position, null)
    if has_element_set("木") and _ready_off_cooldown("set_wood", 6.0):
        var heal_amount := maxi(int(_owner_player.maximum_health * 0.04), 10)
        BattleAuthority.request_heal(_owner_player.network_owner_id, heal_amount)

func _run_trigger(
    trigger: String,
    event: Dictionary,
    attack_id: int,
    target_id: int,
    proc: float,
    position: Vector2,
    target: Node
) -> void:
    for item_id in _counts.keys():
        if int(_counts[item_id]) <= 0:
            continue
        var item := _find_item(item_id)
        if item.is_empty() or str(item.get("trigger", "")) != trigger:
            continue
        if str(item.get("effect", "")) == "burn_spread" and not _is_burning_id(target_id):
            continue
        var stacks := int(_counts[item_id])
        if not _trigger_gate(item_id, item, attack_id, target_id, proc, stacks):
            continue
        _execute_item_effect(item, stacks, target, position, event)

func _trigger_gate(
    item_id: String,
    item: Dictionary,
    attack_id: int,
    target_id: int,
    proc: float,
    stacks: int
) -> bool:
    var chance := float(item.get("chance", 0.0))
    if chance > 0.0:
        var scaled := clampf(chance + 0.03 * float(stacks - 1), 0.0, 0.95)
        if not CombatEventBus.try_proc(attack_id, target_id, scaled * proc):
            return false
    var every_n := int(item.get("every_n", 0))
    if every_n > 0:
        var count := int(_counters.get(item_id, 0)) + 1
        _counters[item_id] = count
        if count % every_n != 0:
            return false
    return true

func _execute_item_effect(
    item: Dictionary,
    stacks: int,
    target: Node,
    position: Vector2,
    event: Dictionary
) -> void:
    var effect := str(item.get("effect", "none"))
    var value := float(item.get("value", 0)) * float(stacks) * _item_multiplier()
    var attack_power := float(_owner_player.attack_damage)
    var cooldown := float(item.get("cooldown", 0.0))
    var item_id := str(item.get("id", ""))
    if cooldown > 0.0 and not _ready_off_cooldown(item_id, cooldown):
        return
    match effect:
        "echo":
            var amount := maxi(int(attack_power * value / 100.0), 1)
            if target != null and is_instance_valid(target):
                _damage_target(target, amount)
        "execute":
            var threshold := float(item.get("threshold", 25)) / 100.0
            var bonus := 2.0 if _is_below_health(target, threshold) else 1.0
            var amount := maxi(int(attack_power * value / 100.0 * bonus), 1)
            if target != null and is_instance_valid(target):
                _damage_target(target, amount)
        "aoe":
            var amount := maxi(int(attack_power * value / 100.0), 1)
            _aoe_damage(position, float(item.get("radius", 140)), amount, int(event.get("target_id", 0)))
        "burn":
            if target != null and is_instance_valid(target):
                _mark_burning(target, float(item.get("duration", 3.0)))
                var tick := maxi(int(attack_power * value / 100.0), 1)
                _apply_delayed_damage(target, tick, 3, 0.8)
        "skill_burn":
            var amount := maxi(int(attack_power * value / 100.0), 1)
            _aoe_damage(position, float(item.get("radius", 200)), amount, 0)
            _burn_area(position, float(item.get("radius", 200)), float(item.get("duration", 3.0)))
        "skill_aoe":
            var amount := maxi(int(attack_power * value / 100.0), 1)
            _aoe_damage(position, float(item.get("radius", 220)), amount, 0)
        "ult_aoe":
            var amount := maxi(int(attack_power * value / 100.0), 1)
            _aoe_damage(position, float(item.get("radius", 240)), amount, 0)
        "slow":
            _slow_target(target, clampf(value / 100.0, 0.0, 0.8), float(item.get("duration", 2.0)))
        "kill_slow":
            _slow_area(
                position,
                float(item.get("radius", 160)),
                clampf(value / 100.0, 0.0, 0.8),
                float(item.get("duration", 2.0))
            )
        "self_slow":
            _slow_area(
                _owner_player.global_position,
                float(item.get("radius", 160)),
                clampf(value / 100.0, 0.0, 0.8),
                float(item.get("duration", 2.0))
            )
        "freeze":
            _slow_target(target, 0.9, float(item.get("duration", 1.0)))
        "bonus_vs_slowed":
            if _is_slowed(target):
                var amount := maxi(int(attack_power * value / 100.0), 1)
                _damage_target(target, amount)
        "heal_percent":
            var amount := maxi(int(float(_owner_player.maximum_health) * value / 100.0), 1)
            BattleAuthority.request_heal(_owner_player.network_owner_id, amount)
        "low_hp_heal":
            var threshold := float(item.get("threshold", 35)) / 100.0
            var ratio := float(_owner_player.current_health) / float(maxi(_owner_player.maximum_health, 1))
            var multiplier := 2.0 if ratio <= threshold else 1.0
            var amount := maxi(int(float(_owner_player.maximum_health) * value / 100.0 * multiplier), 1)
            BattleAuthority.request_heal(_owner_player.network_owner_id, amount)
        "team_heal":
            var amount := maxi(int(float(_owner_player.maximum_health) * value / 100.0), 1)
            _team_heal(_owner_player.global_position, float(item.get("radius", 240)), amount)
        "shield":
            var amount := maxi(int(float(_owner_player.maximum_health) * value / 100.0), 1)
            BattleAuthority.request_shield(_owner_player.network_owner_id, amount)
        "thorns":
            var amount := maxi(int(attack_power * value / 100.0), 1)
            _aoe_damage(_owner_player.global_position, float(item.get("radius", 170)), amount, 0)
        "burn_spread":
            var amount := maxi(int(attack_power * value / 100.0), 1)
            _aoe_damage(position, float(item.get("radius", 180)), amount, int(event.get("target_id", 0)))
            _burn_area(position, float(item.get("radius", 180)), float(item.get("duration", 3.0)))

func _try_element_proc(
    attack_id: int, target_id: int, proc: float, item_id: String, chance: float
) -> bool:
    if stack_count(item_id) <= 0:
        return false
    var scaled := clampf(chance + 0.05 * float(stack_count(item_id) - 1), 0.0, 0.9)
    return CombatEventBus.try_proc(attack_id, target_id, scaled * proc)

func _try_set_proc(attack_id: int, target_id: int, proc: float) -> bool:
    return CombatEventBus.try_proc(attack_id, target_id, 0.25 * proc)

func _ready_off_cooldown(item_id: String, cooldown: float) -> bool:
    var now := Time.get_ticks_msec() / 1000.0
    var ready_at: float = float(_cooldowns.get(item_id, 0.0))
    if now < ready_at:
        return false
    _cooldowns[item_id] = now + cooldown
    return true

func _apply_delayed_damage(target: Node, amount: int, ticks: int, interval: float) -> void:
    if target == null or not is_instance_valid(target):
        return
    for _tick in range(ticks):
        await get_tree().create_timer(interval).timeout
        if not is_instance_valid(target) or not target.has_method("take_damage"):
            return
        if "_last_hit_attacker" in target:
            target.set("_last_hit_attacker", _owner_player)
        BattleAuthority.request_enemy_damage(target, amount, target.global_position)

func _slow_target(target: Node, amount: float, duration: float) -> void:
    if target == null or not is_instance_valid(target):
        return
    BattleAuthority.request_enemy_slow(target, amount, duration)

func _aoe_damage(center: Vector2, radius: float, amount: int, exclude_id: int) -> void:
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if int(enemy.get_instance_id()) == exclude_id:
            continue
        if enemy.global_position.distance_to(center) <= radius and enemy.has_method("take_damage"):
            if "_last_hit_attacker" in enemy:
                enemy.set("_last_hit_attacker", _owner_player)
            BattleAuthority.request_enemy_damage(enemy, amount, center)

func _tick_interval_items(delta: float) -> void:
    for item_id in _counts.keys():
        if int(_counts[item_id]) <= 0:
            continue
        var item := _find_item(item_id)
        if item.is_empty() or str(item.get("trigger", "")) != "interval":
            continue
        var interval := maxf(float(item.get("interval", 8.0)), 1.0)
        var elapsed := float(_interval_elapsed.get(item_id, 0.0)) + delta
        if elapsed < interval:
            _interval_elapsed[item_id] = elapsed
            continue
        _interval_elapsed[item_id] = 0.0
        _execute_item_effect(
            item,
            int(_counts[item_id]),
            null,
            _owner_player.global_position,
            {}
        )

func _cleanup_burn_marks() -> void:
    var now := Time.get_ticks_msec()
    for target_id in _burning_until.keys():
        if int(_burning_until[target_id]) <= now:
            _burning_until.erase(target_id)

func _is_burning_id(target_id: int) -> bool:
    if target_id <= 0:
        return false
    return int(_burning_until.get(str(target_id), 0)) > Time.get_ticks_msec()

func _mark_burning(target: Node, duration: float) -> void:
    if target == null or not is_instance_valid(target):
        return
    var key := str(int(target.get_instance_id()))
    var until := Time.get_ticks_msec() + int(maxf(duration, 0.0) * 1000.0)
    if int(_burning_until.get(key, 0)) < until:
        _burning_until[key] = until

func _burn_area(center: Vector2, radius: float, duration: float) -> void:
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if enemy.global_position.distance_to(center) <= radius:
            _mark_burning(enemy, duration)

func _damage_target(target: Node, amount: int) -> void:
    if target == null or not is_instance_valid(target) or not target.has_method("take_damage"):
        return
    if "_last_hit_attacker" in target:
        target.set("_last_hit_attacker", _owner_player)
    BattleAuthority.request_enemy_damage(target, amount, target.global_position)

func _slow_area(center: Vector2, radius: float, amount: float, duration: float) -> void:
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if enemy.global_position.distance_to(center) <= radius:
            _slow_target(enemy, amount, duration)

func _is_slowed(target: Node) -> bool:
    if target == null or not is_instance_valid(target):
        return false
    return int(target.get_meta("slow_until_msec", 0)) > Time.get_ticks_msec()

func _is_below_health(target: Node, ratio: float) -> bool:
    if target == null or not is_instance_valid(target):
        return false
    var maximum := float(target.get("maximum_health"))
    if maximum <= 0.0:
        return false
    return float(target.get("current_health")) / maximum <= ratio

func _team_heal(center: Vector2, radius: float, amount: int) -> void:
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.global_position.distance_to(center) > radius:
            continue
        if not ("network_owner_id" in player_node):
            continue
        BattleAuthority.request_heal(int(player_node.network_owner_id), amount)
