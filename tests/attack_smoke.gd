extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const ENEMY := preload("res://game/scenes/enemies/enemy.tscn")

var scene: Node
var checks: Array[String] = []

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    scene = BATTLE.instantiate()
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene

    await get_tree().physics_frame
    await get_tree().physics_frame

    var player: Node = scene.get("player")
    _check("player_spawned", player != null)
    if player == null:
        _finish()
        return
    _check("player_is_local", player.is_local_player)
    _check("authority_offline", BattleAuthority.is_authority)

    var enemy := ENEMY.instantiate()
    scene.add_child(enemy)
    enemy.global_position = player.global_position + Vector2(40, 0)
    enemy.set("depth_offset", 0.0)
    enemy.set("_depth_target", 0.0)
    await get_tree().physics_frame
    await get_tree().physics_frame
    var before: int = enemy.current_health
    print("ENEMY_HP_BEFORE=%d overlap=%d" % [before, player.attack_area.get_overlapping_bodies().size()])
    _check("enemy_in_attack_area", player.attack_area.get_overlapping_bodies().has(enemy))

    Input.action_press("attack")
    await get_tree().physics_frame
    Input.action_release("attack")
    await get_tree().physics_frame
    await get_tree().physics_frame

    print("ENEMY_HP_AFTER=%d" % enemy.current_health)
    _check("enemy_took_damage", enemy.current_health < before)
    _check("rage_gained", player.rage >= 3)
    _check("attack_ready_after_cooldown", await _wait_until(func() -> bool: return player.can_attack, 3.0))

    var dummy := ENEMY.instantiate()
    dummy.maximum_health = 100000
    scene.add_child(dummy)
    dummy.global_position = player.global_position + Vector2(40, 0)
    dummy.set("depth_offset", 0.0)
    dummy.set("_depth_target", 0.0)
    await get_tree().physics_frame
    var hp_before_second: int = dummy.current_health
    await _press_attack()
    _check("second_attack_works", dummy.current_health < hp_before_second)

    await _wait_until(func() -> bool: return player.can_attack, 3.0)
    var arc_enemy := ENEMY.instantiate()
    arc_enemy.maximum_health = 100000
    scene.add_child(arc_enemy)
    arc_enemy.global_position = player.global_position + Vector2(player.facing * 96.0, 0)
    # Depth is a separate hit gate now; keep this probe on the player's lane so
    # it still proves the X-only arc fallback outside the Area2D footprint.
    arc_enemy.set("depth_offset", player.get("depth_offset"))
    await get_tree().physics_frame
    var arc_hp: int = arc_enemy.current_health
    await _press_attack()
    _check("arc_hit_outside_area2d", arc_enemy.current_health < arc_hp)

    var behind := ENEMY.instantiate()
    behind.maximum_health = 100000
    scene.add_child(behind)
    behind.global_position = player.global_position - Vector2(player.facing * 40.0, 0)
    behind.set("depth_offset", player.get("depth_offset"))
    await get_tree().physics_frame
    await _wait_until(func() -> bool: return player.can_attack, 3.0)
    var behind_hp: int = behind.current_health
    await _press_attack()
    _check("no_hit_behind", behind.current_health == behind_hp)

    var spawned: bool = await _wait_until(
        func() -> bool:
            return get_tree().get_nodes_in_group("enemies").size() >= 5,
        12.0
    )
    print("ENEMIES_TOTAL=%d" % get_tree().get_nodes_in_group("enemies").size())
    _check("spawner_produced_enemies", spawned)
    _finish()

func _press_attack() -> void:
    Input.action_press("attack")
    await get_tree().physics_frame
    Input.action_release("attack")
    await get_tree().physics_frame
    await get_tree().physics_frame

func _wait_until(condition: Callable, timeout: float) -> bool:
    var waited := 0.0
    while waited < timeout:
        if condition.call():
            return true
        await get_tree().process_frame
        waited += get_process_delta_time()
    return false

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT " + " ".join(checks))
    get_tree().quit(0 if not "FAIL" in " ".join(checks) else 1)
