extends Node

const ItemDatabase := preload("res://game/scripts/item_database.gd")

const STACK_LINEAR := "linear"
const STACK_DIMINISHING := "diminishing"
const STACK_EXPONENTIAL := "exponential"

const STACK_CAPS := {
    "G01": 5, "G02": 5, "G03": 1, "G04": 5, "G05": 5,
    "W01": 5, "W02": 5, "W03": 1, "W04": 5, "W05": 1,
    "H01": 5, "H02": 5, "H03": 1, "H04": 5, "H05": 5,
    "F01": 5, "F02": 5, "F03": 1, "F04": 5, "F05": 1,
    "E01": 5, "E02": 5, "E03": 1, "E04": 5, "E05": 1,
    "R01": 1, "R02": 1, "R03": 1, "R04": 1, "R05": 1,
    "C01": 1, "C02": 1, "C03": 1, "C04": 1, "C05": 1
}

const STACK_KINDS := {
    "G01": "linear", "G02": "linear", "G04": "linear", "G05": "linear",
    "W01": "linear", "W02": "linear", "W04": "linear",
    "H01": "diminishing", "H02": "linear", "H04": "linear", "H05": "linear",
    "F01": "diminishing", "F02": "linear", "F04": "linear",
    "E01": "linear", "E02": "linear", "E04": "linear",
    "R01": "linear", "R02": "linear", "R03": "linear", "R04": "linear", "R05": "linear"
}

var _counts: Dictionary = {}
var _cooldowns: Dictionary = {}
var _owner_player: Node
var _connected: bool = false
var _active_sets: Dictionary = {}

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
    _active_sets.clear()

func stack_count(item_id: String) -> int:
    return int(_counts.get(item_id, 0))

func get_stack_value(item_id: String) -> float:
    var item: Dictionary = _find_item(item_id)
    if item.is_empty():
        return 0.0
    var stacks: int = int(_counts.get(item_id, 0))
    if stacks == 0:
        return 0.0
    var base: float = float(item.get("value", 0))
    var kind: String = STACK_KINDS.get(item_id, STACK_LINEAR)
    match kind:
        STACK_DIMINISHING:
            return base * (1.0 - pow(0.7, stacks)) / 0.3
        STACK_EXPONENTIAL:
            return base * pow(1.35, stacks - 1)
    return base * stacks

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

func _refresh_element_sets() -> void:
    var counts := get_element_counts()
    for element in ["金", "木", "水", "火", "土"]:
        var active: bool = int(counts.get(element, 0)) >= 3
        if active == bool(_active_sets.get(element, false)):
            continue
        _active_sets[element] = active
        if active:
            _apply_element_set_bonus(element)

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
            BattleAuthority.request_heal(_owner_player.network_owner_id, set_shield)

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
    if _try_element_proc(attack_id, target_id, proc, "F01", 0.2):
        var burn_damage := maxi(int(_owner_player.attack_damage * 0.2), 1)
        _apply_delayed_damage(event.get("target"), burn_damage, 3, 0.6)
    if _try_element_proc(attack_id, target_id, proc, "H01", 0.2):
        _slow_target(event.get("target"), 0.2, 2.0)
    if has_element_set("火") and _try_set_proc(attack_id, target_id, proc):
        var spread := maxi(int(_owner_player.attack_damage * 0.35), 1)
        _aoe_damage(event.get("position", Vector2.ZERO), 150.0, spread, target_id)
    if has_element_set("水") and _try_set_proc(attack_id, target_id, proc):
        _slow_target(event.get("target"), 0.35, 2.5)

func _on_kill(event: Dictionary) -> void:
    if stack_count("W01") > 0:
        var heal_amount := maxi(int(_owner_player.maximum_health * 0.02), 1)
        BattleAuthority.request_heal(_owner_player.network_owner_id, heal_amount)
    if stack_count("F02") > 0:
        var burst := maxi(int(_owner_player.attack_damage * 0.5), 1)
        _aoe_damage(event.get("position", Vector2.ZERO), 120.0, burst, event.get("target_id", 0))

func _on_hurt(_event: Dictionary) -> void:
    if stack_count("E01") > 0 and _ready_off_cooldown("E01", 15.0):
        var shield := maxi(int(_owner_player.maximum_health * 0.08), 1)
        BattleAuthority.request_heal(_owner_player.network_owner_id, shield)
    if has_element_set("土") and _ready_off_cooldown("set_earth", 12.0):
        var earth_shield := maxi(int(_owner_player.maximum_health * 0.12), 1)
        BattleAuthority.request_heal(_owner_player.network_owner_id, earth_shield)

func _on_skill_cast(event: Dictionary) -> void:
    if stack_count("F04") > 0 and event.get("character_id", "") == "zhugeliang":
        if _ready_off_cooldown("F04", 1.0):
            _owner_player.add_rage(2)
    if has_element_set("木") and _ready_off_cooldown("set_wood", 6.0):
        var heal_amount := maxi(int(_owner_player.maximum_health * 0.04), 10)
        BattleAuthority.request_heal(_owner_player.network_owner_id, heal_amount)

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
