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

    var settle := 0.0
    while not player.is_on_floor() and settle < 3.0:
        await get_tree().physics_frame
        settle += get_physics_process_delta_time()
    await get_tree().physics_frame

    var start_y: float = player.global_position.y
    Input.action_press("move_up")
    await get_tree().create_timer(0.35, true, false, true).timeout
    Input.action_release("move_up")
    await get_tree().physics_frame
    _check("depth_moves_up", player.depth_offset < -8.0)
    _check("depth_visual_applied", absf(player.get_node("Sprite2D").position.y - player._base_sprite_position.y) > 2.0)
    # Depth must persist while the key is held and after release. If it springs
    # back to 0 the player can never stand above/below the enemy line.
    var held_up: float = player.depth_offset
    _check("depth_held_while_pressed", held_up < -8.0)

    Input.action_press("move_down")
    await get_tree().create_timer(0.9, true, false, true).timeout
    Input.action_release("move_down")
    await get_tree().physics_frame
    await get_tree().create_timer(0.3, true, false, true).timeout
    var settled_depth: float = player.depth_offset
    await get_tree().create_timer(0.3, true, false, true).timeout
    _check("depth_moves_down", player.depth_offset > 0.0)
    _check("depth_clamped", absf(player.depth_offset) <= player.depth_limit + 0.01)
    _check("body_y_stable", absf(player.global_position.y - start_y) < 60.0)
    _check("depth_persists_after_release", absf(player.depth_offset - settled_depth) < 6.0)
    _check("depth_limit_reaches_lane", player.depth_limit >= 110.0)
    _check("move_up_bound_to_arrow_up", _action_has_physical_key("move_up", KEY_UP))
    _check("move_down_bound_to_arrow_down", _action_has_physical_key("move_down", KEY_DOWN))

    var loadout: Array = player.get_skill_loadout()
    _check("loadout_has_four", loadout.size() == 4)
    var named := true
    for entry in loadout:
        if str(entry.get("name", "")) == "":
            named = false
    _check("loadout_names", named)
    _check("passive_available", not player.get_passive_info().is_empty())
    _check("variant_available", not player.get_variant_info().is_empty())

    var enemy := ENEMY.instantiate()
    enemy.maximum_health = 200000
    scene.add_child(enemy)
    enemy.global_position = player.global_position + Vector2(player.facing * 70.0, 0.0)
    await get_tree().physics_frame
    var hp_before: int = enemy.current_health

    Input.action_press("skill_1")
    await get_tree().physics_frame
    Input.action_release("skill_1")
    await get_tree().process_frame
    await get_tree().process_frame
    _check("slot1_cast_damages", enemy.current_health < hp_before)
    _check("slot1_on_cooldown", not player.get_skill_slot_ready(1))
    _check("slot1_progress_partial", player.get_skill_slot_progress(1) < 1.0)
    _check("slot2_independent", player.get_skill_slot_ready(2))

    var hp_before_slot2: int = enemy.current_health
    Input.action_press("skill_2")
    await get_tree().physics_frame
    Input.action_release("skill_2")
    await get_tree().process_frame
    await get_tree().process_frame
    _check("slot2_cast_works", enemy.current_health <= hp_before_slot2)
    _check("slot2_on_cooldown", not player.get_skill_slot_ready(2))

    Input.action_press("skill_1")
    await get_tree().physics_frame
    Input.action_release("skill_1")
    await get_tree().process_frame
    _check("cooldown_blocks_recast", not player.get_skill_slot_ready(1))

    _finish()

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _action_has_physical_key(action: String, keycode: int) -> bool:
    if not InputMap.has_action(action):
        return false
    for event in InputMap.action_get_events(action):
        if event is InputEventKey and event.physical_keycode == keycode:
            return true
    return false

func _finish() -> void:
    var summary := " ".join(checks)
    print("RESULT total=%d %s" % [checks.size(), summary])
    get_tree().quit(0 if not "FAIL" in summary else 1)
