extends Node

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const PLAYER := preload("res://game/scenes/characters/player.tscn")
const ENEMY := preload("res://game/scenes/enemies/enemy.tscn")

var checks: Array[String] = []

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)
    BattleAuthority.setup_host()
    var scene: Node = BATTLE.instantiate()
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().physics_frame
    await get_tree().physics_frame

    await _test_basic("huangzhong", 300.0)
    await _wait_until(
        func() -> bool: return get_tree().get_nodes_in_group("skill_vfx").is_empty(), 3.0
    )
    await _test_basic("zhugeliang", 260.0)
    await _wait_until(
        func() -> bool: return get_tree().get_nodes_in_group("skill_vfx").is_empty(), 3.0
    )
    await _test_melee_unchanged()
    await _test_skills("huangzhong")
    await _test_skills("zhugeliang")
    await _test_vfx_cleanup()
    _finish()

func _spawn_player(character_id: String) -> Node:
    var player := PLAYER.instantiate()
    get_tree().current_scene.add_child(player)
    player.setup_network_owner(10, true)
    player.global_position = Vector2(300.0, 500.0)
    player.apply_character_data(CharacterDatabase.get_character(character_id))
    return player

func _spawn_enemy(x: float) -> Node:
    var enemy := ENEMY.instantiate()
    get_tree().current_scene.add_child(enemy)
    enemy.global_position = Vector2(300.0 + x, 500.0)
    enemy.maximum_health = 100000
    enemy.current_health = enemy.maximum_health
    enemy.set("depth_offset", 0.0)
    enemy.set("_depth_target", 0.0)
    return enemy

func _test_basic(character_id: String, enemy_x: float) -> void:
    var player := _spawn_player(character_id)
    await get_tree().physics_frame
    await get_tree().physics_frame
    var enemy := _spawn_enemy(enemy_x)
    await get_tree().physics_frame
    var before: int = int(enemy.current_health)
    Input.action_press("attack")
    await get_tree().physics_frame
    Input.action_release("attack")
    await get_tree().process_frame
    var bolts := get_tree().get_nodes_in_group("hero_bolt")
    _check("%s_basic_spawns_bolt" % character_id, bolts.size() >= 1)
    var landed := await _wait_until(func() -> bool: return int(enemy.current_health) < before, 3.0)
    if not landed:
        print("BASIC_DAMAGE_MISS %s before=%d after=%d" % [character_id, before, enemy.current_health])
    _check("%s_basic_damages_distant_enemy" % character_id, landed)
    player.queue_free()
    enemy.queue_free()
    await get_tree().process_frame
    await _wait_until(
        func() -> bool: return get_tree().get_nodes_in_group("skill_vfx").is_empty(), 3.0
    )

func _test_melee_unchanged() -> void:
    var player := _spawn_player("guanyu")
    await get_tree().physics_frame
    await get_tree().physics_frame
    var enemy := _spawn_enemy(50.0)
    await get_tree().physics_frame
    var before: int = int(enemy.current_health)
    Input.action_press("attack")
    await get_tree().physics_frame
    Input.action_release("attack")
    await get_tree().process_frame
    _check("melee_no_hero_bolt", get_tree().get_nodes_in_group("hero_bolt").is_empty())
    _check("melee_still_damages", int(enemy.current_health) < before)
    player.queue_free()
    enemy.queue_free()
    await get_tree().process_frame

func _test_skills(character_id: String) -> void:
    var player := _spawn_player(character_id)
    await get_tree().physics_frame
    await get_tree().physics_frame
    for slot in [1, 2, 3, 4]:
        await _wait_until(
            func() -> bool: return get_tree().get_nodes_in_group("skill_vfx").is_empty(), 2.0
        )
        await _wait_until(
            func() -> bool: return player.get("_slot_cooldowns")[slot - 1] <= 0.0, 2.0
        )
        var before_bolts := get_tree().get_nodes_in_group("hero_bolt").size()
        var before_vfx := get_tree().get_nodes_in_group("skill_vfx").size()
        player.call("use_skill_slot_public", slot)
        await _wait_until(
            func() -> bool: return get_tree().get_nodes_in_group("skill_vfx").size() > before_vfx,
            0.12
        )
        var spawned_bolts := get_tree().get_nodes_in_group("hero_bolt").size() > before_bolts
        var spawned_vfx := get_tree().get_nodes_in_group("skill_vfx").size() > before_vfx
        _check("%s_skill_%d_vfx" % [character_id, slot], spawned_bolts or spawned_vfx)
        await _wait_until(
            func() -> bool: return get_tree().get_nodes_in_group("skill_vfx").is_empty(), 3.0
        )
    await _wait_until(
        func() -> bool: return get_tree().get_nodes_in_group("skill_vfx").is_empty(), 3.0
    )
    player.queue_free()
    await get_tree().process_frame

func _test_vfx_cleanup() -> void:
    var drained := await _wait_until(
        func() -> bool:
            return get_tree().get_nodes_in_group("hero_bolt").is_empty() \
                and get_tree().get_nodes_in_group("skill_vfx").is_empty(),
        3.0
    )
    _check("ranged_vfx_self_frees", drained)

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
    var summary := " ".join(checks)
    print("RESULT total=%d failed=%d" % [checks.size(), _failed_count()])
    print("RESULT " + summary)
    get_tree().quit(1 if _failed_count() > 0 else 0)

func _failed_count() -> int:
    var count := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            count += 1
    return count
