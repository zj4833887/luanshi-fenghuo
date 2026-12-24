extends Node

## Per-player runtime for hex augments. Stats are exposed as multipliers the
## player reads at the moment it acts (damage, attack interval, armor, ...), so
## hexes stack on top of items instead of mutating the same base numbers and
## fighting every item pickup. Event-driven effects (explosions, thunder, ...)
## listen on CombatEventBus and only execute on the authority, matching items.

const HexDatabase := preload("res://game/scripts/combat/hex_database.gd")
const HexAlly := preload("res://game/scripts/combat/hex_ally.gd")

const LOW_HP_THRESHOLD := 0.35
const EXECUTE_THRESHOLD := 0.30
const KILLS_PER_SUMMON := 10
const SUMMON_COOLDOWN := 20.0
const SUMMON_LIFETIME := 15.0
const SUMMON_ATTACK_RATIO := 0.35
const STAND_SHIELD_DELAY := 1.5
const STAND_SHIELD_COOLDOWN := 8.0
const DOUBLE_CAST_DELAY := 0.35
const DOUBLE_CAST_RATIO := 0.85
const SNOWBALL_CAP := 60
const GLASS_CANNON_TAKEN := 0.10

var _player: Node = null
var hex_ids: Array[String] = []
var _counts: Dictionary = {}
var _connected: bool = false

var _dash_empower_ready: bool = false
var _cheat_death_used: bool = false
var _basic_attack_counter: int = 0
var _kill_counter: int = 0
var _summon_ready_at: float = 0.0
var _stand_timer: float = 0.0
var _stand_ready_at: float = 0.0
var _snowball_bonus: int = 0
var _last_position: Vector2 = Vector2.ZERO
var _double_cast_pending: bool = false
var _ally_serial: int = 0

func setup(player_node: Node) -> void:
    _player = player_node
    _last_position = player_node.global_position
    if _connected:
        return
    if CombatEventBus != null:
        CombatEventBus.combat_event.connect(_on_combat_event)
    if _player.has_signal("roll_started"):
        _player.roll_started.connect(_on_roll_started)
    if _player.has_signal("roll_finished"):
        _player.roll_finished.connect(_on_roll_finished)
    _connected = true

func _exit_tree() -> void:
    if not _connected:
        return
    if CombatEventBus != null and CombatEventBus.combat_event.is_connected(_on_combat_event):
        CombatEventBus.combat_event.disconnect(_on_combat_event)
    if _player != null and is_instance_valid(_player):
        if _player.has_signal("roll_started") and _player.roll_started.is_connected(_on_roll_started):
            _player.roll_started.disconnect(_on_roll_started)
        if _player.has_signal("roll_finished") and _player.roll_finished.is_connected(_on_roll_finished):
            _player.roll_finished.disconnect(_on_roll_finished)
    _connected = false

func add_hex(hex_id: String) -> bool:
    var hex_entry := HexDatabase.get_hex(hex_id)
    if hex_entry.is_empty() or hex_ids.has(hex_id):
        return false
    hex_ids.append(hex_id)
    var effect := str(hex_entry.get("effect", ""))
    _counts[effect] = int(_counts.get(effect, 0)) + 1
    _apply_on_acquire(effect, float(hex_entry.get("value", 0.0)))
    return true

## Clears owned hexes without touching player stats. Used by snapshot restore,
## where the caller has already reset the player to character base stats.
func reset_state() -> void:
    hex_ids.clear()
    _counts.clear()
    _dash_empower_ready = false
    _cheat_death_used = false
    _basic_attack_counter = 0
    _kill_counter = 0
    _summon_ready_at = 0.0
    _stand_timer = 0.0
    _stand_ready_at = 0.0
    _snowball_bonus = 0
    _double_cast_pending = false
    _ally_serial = 0

func sync_from_list(ids: Array) -> void:
    reset_state()
    for raw_id in ids:
        add_hex(str(raw_id))

func get_owned_ids() -> Array:
    return hex_ids.duplicate()

func has_effect(effect: String) -> bool:
    return int(_counts.get(effect, 0)) > 0

func effect_stacks(effect: String) -> int:
    return int(_counts.get(effect, 0))

func has_hex(hex_id: String) -> bool:
    return hex_ids.has(hex_id)

func _apply_on_acquire(effect: String, value: float) -> void:
    if _player == null or not is_instance_valid(_player):
        return
    match effect:
        "max_health_pct":
            var bonus := maxi(int(round(float(_player.maximum_health) * value)), 1)
            _player.maximum_health += bonus
            _player.current_health = mini(_player.current_health + bonus, _player.maximum_health)
            if _player.has_signal("health_changed"):
                _player.health_changed.emit(_player.current_health, _player.maximum_health)
        "max_health_pct_instant":
            pass

## ------------------------------------------------------------ stat accessors

func attack_interval_multiplier() -> float:
    var speed := 1.0 + 0.15 * float(effect_stacks("attack_speed"))
    if is_low_hp() and has_effect("low_hp_rage"):
        speed *= 1.0 + 0.20 * float(effect_stacks("low_hp_rage"))
    return 1.0 / maxf(speed, 0.1)

func move_speed_multiplier() -> float:
    return 1.0 + 0.10 * float(effect_stacks("move_speed"))

func bonus_crit_chance() -> float:
    return clampf(0.10 * float(effect_stacks("crit_chance")), 0.0, 0.75)

func armor_flat() -> float:
    return 20.0 * float(effect_stacks("armor"))

func damage_taken_multiplier() -> float:
    var taken := 1.0 - 0.08 * float(effect_stacks("damage_reduction"))
    if has_effect("glass_cannon"):
        taken *= 1.0 + GLASS_CANNON_TAKEN
    return clampf(taken, 0.1, 3.0)

func lifesteal_ratio() -> float:
    return 0.03 * float(effect_stacks("lifesteal"))

func rage_multiplier() -> float:
    return 1.0 + 0.25 * float(effect_stacks("rage_gain"))

func gold_multiplier() -> float:
    return 1.0 + 0.20 * float(effect_stacks("gold_gain"))

func cooldown_multiplier() -> float:
    return clampf(1.0 - 0.10 * float(effect_stacks("cooldown_reduction")), 0.2, 1.0)

func dash_cooldown_multiplier() -> float:
    if not has_effect("dash_mastery"):
        return 1.0
    return clampf(1.0 - float(_effect_value("dash_mastery")), 0.2, 1.0)

func ult_is_free() -> bool:
    return has_effect("infinite_ult")

func ult_cooldown_multiplier() -> float:
    if not has_effect("infinite_ult"):
        return 1.0
    return clampf(float(_effect_value("infinite_ult")), 0.1, 1.0)

func item_multiplier() -> float:
    if not has_effect("item_double"):
        return 1.0
    return maxf(float(_effect_value("item_double")), 1.0)

func is_low_hp() -> bool:
    if _player == null or not is_instance_valid(_player):
        return false
    var maximum := float(_player.maximum_health)
    if maximum <= 0.0:
        return false
    return float(_player.current_health) / maximum <= LOW_HP_THRESHOLD

## Damage multiplier for basic attacks / ultimates. `target` enables execute.
func damage_multiplier(target: Node = null) -> float:
    var mult := 1.0
    mult *= 1.0 + 0.12 * float(effect_stacks("attack_pct"))
    mult *= 1.0 + 0.25 * float(effect_stacks("glass_cannon"))
    if is_low_hp() and has_effect("low_hp_rage"):
        mult *= 1.0 + 0.35 * float(effect_stacks("low_hp_rage"))
    if target != null and is_instance_valid(target) and has_effect("execute"):
        var maximum := float(target.get("maximum_health"))
        if maximum > 0.0 and float(target.get("current_health")) / maximum <= EXECUTE_THRESHOLD:
            mult *= 1.0 + 0.40 * float(effect_stacks("execute"))
    return mult

## Skill damage multiplier (skills route through SkillEffects.damage_for).
func skill_multiplier() -> float:
    var mult := 1.0 + 0.15 * float(effect_stacks("skill_pct"))
    mult *= 1.0 + 0.25 * float(effect_stacks("glass_cannon"))
    if is_low_hp() and has_effect("low_hp_rage"):
        mult *= 1.0 + 0.35 * float(effect_stacks("low_hp_rage"))
    return mult

func consume_dash_empower() -> float:
    if not _dash_empower_ready or not has_effect("dash_empower"):
        return 0.0
    _dash_empower_ready = false
    return float(_effect_value("dash_empower"))

func try_cheat_death() -> bool:
    if not has_effect("cheat_death") or _cheat_death_used:
        return false
    _cheat_death_used = true
    return true

func _effect_value(effect: String) -> float:
    for hex_id in hex_ids:
        var hex_entry := HexDatabase.get_hex(hex_id)
        if str(hex_entry.get("effect", "")) == effect:
            return float(hex_entry.get("value", 0.0))
    return 0.0

## ------------------------------------------------------------ player hooks

func notify_basic_attack() -> void:
    if not has_effect("fifth_thunder"):
        return
    _basic_attack_counter += 1
    if _basic_attack_counter % 5 != 0:
        return
    if not BattleAuthority.is_authority or _player == null or not is_instance_valid(_player):
        return
    _cast_thunder()

func notify_combo_finisher(origin: Vector2, facing: int) -> void:
    if not has_effect("combo_wave"):
        return
    if not BattleAuthority.is_authority or _player == null or not is_instance_valid(_player):
        return
    var ratio := float(_effect_value("combo_wave"))
    var amount := maxi(int(round(float(_player.attack_damage) * ratio)), 1)
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if enemy == null or not is_instance_valid(enemy):
            continue
        var offset: Vector2 = enemy.global_position - origin
        if offset.x * float(facing) < -20.0:
            continue
        if absf(offset.x) <= 220.0 and absf(offset.y) <= 90.0:
            _damage(enemy, amount, origin)

func schedule_double_cast(slot: int) -> void:
    if _double_cast_pending or not has_effect("double_cast"):
        return
    _double_cast_pending = true
    await get_tree().create_timer(DOUBLE_CAST_DELAY).timeout
    _double_cast_pending = false
    if _player == null or not is_instance_valid(_player):
        return
    if int(_player.current_health) <= 0 or bool(_player.get("is_downed")):
        return
    if _player.has_method("hex_double_cast_slot"):
        _player.call("hex_double_cast_slot", slot, DOUBLE_CAST_RATIO)

func _on_roll_started(_direction: int) -> void:
    if not BattleAuthority.is_authority or _player == null or not is_instance_valid(_player):
        return
    if has_effect("dash_mastery"):
        var amount := maxi(int(round(float(_player.attack_damage) * 1.0)), 1)
        _aoe_damage(_player.global_position, 130.0, amount, 0)

func _on_roll_finished() -> void:
    if has_effect("dash_empower"):
        _dash_empower_ready = true

## ------------------------------------------------------------ combat events

func _on_combat_event(event: Dictionary) -> void:
    if _player == null or not is_instance_valid(_player):
        return
    if not BattleAuthority.is_authority:
        return
    if event.get("source") != _player:
        return
    match str(event.get("type", "")):
        "hit":
            _on_hit(event)
        "crit":
            _on_crit(event)
        "kill":
            _on_kill(event)

func _on_hit(event: Dictionary) -> void:
    var attack_kind := str(event.get("attack_kind", ""))
    var amount := int(event.get("amount", 0))
    var target: Node = event.get("target")
    if attack_kind == "basic" and has_effect("lifesteal") and amount > 0:
        var heal_amount := maxi(int(round(float(amount) * lifesteal_ratio())), 1)
        BattleAuthority.request_heal(int(_player.network_owner_id), heal_amount)
    if has_effect("enemy_confusion") and target != null and is_instance_valid(target):
        if target.has_method("apply_confusion"):
            target.call("apply_confusion", float(_effect_value("enemy_confusion")))

func _on_crit(event: Dictionary) -> void:
    if not has_effect("crit_splash"):
        return
    var position_value: Vector2 = event.get("position", _player.global_position)
    var amount := maxi(int(round(float(_player.attack_damage) * float(_effect_value("crit_splash")))), 1)
    _aoe_damage(position_value, 140.0, amount, int(event.get("target_id", 0)))

func _on_kill(event: Dictionary) -> void:
    var position_value: Vector2 = event.get("position", _player.global_position)
    var target_id := int(event.get("target_id", 0))
    if has_effect("kill_explosion"):
        var amount := maxi(int(round(float(_player.attack_damage) * float(_effect_value("kill_explosion")))), 1)
        _aoe_damage(position_value, 160.0, amount, target_id)
    if has_effect("kill_cdr") and _player.has_method("reduce_skill_cooldowns"):
        _player.call("reduce_skill_cooldowns", float(_effect_value("kill_cdr")))
    if has_effect("kill_snowball"):
        var heal_amount := maxi(int(round(float(_player.maximum_health) * float(_effect_value("kill_snowball")))), 1)
        BattleAuthority.request_heal(int(_player.network_owner_id), heal_amount)
        if _snowball_bonus < SNOWBALL_CAP:
            _snowball_bonus += 2
            _player.attack_damage = int(_player.attack_damage) + 2
    if has_effect("summon_allies"):
        _kill_counter += 1
        var now := Time.get_ticks_msec() / 1000.0
        if _kill_counter >= KILLS_PER_SUMMON and now >= _summon_ready_at:
            _kill_counter = 0
            _summon_ready_at = now + SUMMON_COOLDOWN
            _summon_allies()

func _summon_allies() -> void:
    var count := int(maxf(_effect_value("summon_allies"), 1.0))
    var damage := maxi(int(round(float(_player.attack_damage) * SUMMON_ATTACK_RATIO)), 1)
    for index in count:
        _ally_serial += 1
        var offset := Vector2(-70.0 + float(index) * 70.0, 0.0)
        var controller: Node = _player.get_parent()
        if controller != null and controller.has_method("spawn_hex_ally"):
            controller.call("spawn_hex_ally", int(_player.network_owner_id), _player.global_position + offset, _ally_serial, damage, SUMMON_LIFETIME)
        else:
            var ally := HexAlly.new()
            ally.name = "HexAlly_%d" % _ally_serial
            ally.setup(_player, int(_player.network_owner_id), SUMMON_LIFETIME, damage)
            _player.get_parent().add_child(ally)
            ally.global_position = _player.global_position + offset

func _cast_thunder() -> void:
    var enemies: Array = []
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if enemy == null or not is_instance_valid(enemy):
            continue
        if int(enemy.get("current_health")) <= 0:
            continue
        enemies.append(enemy)
    if enemies.is_empty():
        return
    var chosen: Node = enemies[randi() % enemies.size()]
    var center: Vector2 = chosen.global_position
    var amount := maxi(int(round(float(_player.attack_damage) * float(_effect_value("fifth_thunder")))), 1)
    _aoe_damage(center, 130.0, amount, 0)

## ------------------------------------------------------------------- ticking

func _process(delta: float) -> void:
    if _player == null or not is_instance_valid(_player):
        return
    if not BattleAuthority.is_authority:
        return
    if has_effect("stand_shield"):
        _tick_stand_shield(delta)

func _tick_stand_shield(delta: float) -> void:
    var moved: bool = _player.global_position.distance_to(_last_position) > 2.0
    _last_position = _player.global_position
    var moving: bool = moved or absf(float(_player.velocity.x)) > 6.0 or bool(_player.get("is_dashing"))
    if moving:
        _stand_timer = 0.0
        return
    _stand_timer += delta
    var now := Time.get_ticks_msec() / 1000.0
    if _stand_timer < STAND_SHIELD_DELAY or now < _stand_ready_at:
        return
    _stand_timer = 0.0
    _stand_ready_at = now + STAND_SHIELD_COOLDOWN
    var shield := maxi(int(round(float(_player.maximum_health) * float(_effect_value("stand_shield")))), 1)
    BattleAuthority.request_shield(int(_player.network_owner_id), shield)

func _aoe_damage(center: Vector2, radius: float, amount: int, exclude_id: int) -> void:
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if enemy == null or not is_instance_valid(enemy):
            continue
        if int(enemy.get_instance_id()) == exclude_id:
            continue
        if int(enemy.get("current_health")) <= 0:
            continue
        if enemy.global_position.distance_to(center) <= radius:
            _damage(enemy, amount, center)

func _damage(enemy: Node, amount: int, source_position: Vector2) -> void:
    if enemy == null or not is_instance_valid(enemy):
        return
    if not enemy.has_method("take_damage"):
        return
    if "_last_hit_attacker" in enemy:
        enemy.set("_last_hit_attacker", _player)
    BattleAuthority.request_enemy_damage(enemy, amount, source_position)
