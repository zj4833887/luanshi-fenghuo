extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const ENEMY := preload("res://game/scenes/enemies/enemy.tscn")

var checks: Array[String] = []
var failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    # Synthetic keyboard events are only delivered by a real display server;
    # the headless driver drops them, so this probe must run windowed.
    if DisplayServer.get_name() == "headless":
        print("RESULT skipped_headless=1")
        get_tree().quit(0)
        return

    _check("attack_has_j_key", _action_has_physical_key("attack", KEY_J))
    _check("move_right_has_d_key", _action_has_physical_key("move_right", KEY_D))
    _check("pad_attack_bound", InputSetup.has_gamepad_binding("attack"))
    _check("pad_dash_bound", InputSetup.has_gamepad_binding("dash"))
    _check("pad_skill_bound", InputSetup.has_gamepad_binding("skill"))
    _check("pad_ultimate_bound", InputSetup.has_gamepad_binding("ultimate"))
    _check("pad_move_axis_bound", InputSetup.has_gamepad_axis_binding("move_right"))

    var scene := BATTLE.instantiate()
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

    var enemy := ENEMY.instantiate()
    scene.add_child(enemy)
    enemy.global_position = player.global_position + Vector2(40, 0)
    await get_tree().physics_frame
    await get_tree().physics_frame
    var hp_before: int = enemy.current_health
    _check("enemy_in_range", player.attack_area.get_overlapping_bodies().has(enemy))

    _hold_key(KEY_J, true)
    var registered := await _wait_until(
        func() -> bool: return Input.is_action_pressed("attack"), 0.5
    )
    _check("j_key_registers_as_attack", registered)
    await get_tree().physics_frame
    _hold_key(KEY_J, false)
    await get_tree().physics_frame
    await get_tree().physics_frame
    print("HP %d -> %d  rage=%d" % [hp_before, enemy.current_health, player.rage])
    _check("j_key_deals_damage", enemy.current_health < hp_before)

    await _wait_until(func() -> bool: return player.can_attack, 3.0)
    var start_x: float = player.global_position.x
    _hold_key(KEY_D, true)
    await _wait_until(
        func() -> bool: return Input.get_axis("move_left", "move_right") > 0.5, 0.5
    )
    for i in range(24):
        await get_tree().physics_frame
    _hold_key(KEY_D, false)
    await get_tree().physics_frame
    print("X %.1f -> %.1f" % [start_x, player.global_position.x])
    _check("d_key_moves_right", absf(player.global_position.x - start_x) > 24.0)

    _finish()

func _action_has_physical_key(action: String, key: int) -> bool:
    if not InputMap.has_action(action):
        return false
    for event in InputMap.action_get_events(action):
        if event is InputEventKey and int(event.physical_keycode) == key:
            return true
    return false

func _tap_key(key: int) -> void:
    _hold_key(key, true)
    _hold_key(key, false)

func _hold_key(key: int, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = key
    event.keycode = key
    event.pressed = pressed
    Input.parse_input_event(event)

func _wait_until(predicate: Callable, timeout: float) -> bool:
    var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
    while Time.get_ticks_msec() < deadline:
        if predicate.call():
            return true
        await get_tree().physics_frame
    return false

func _check(name: String, condition: bool) -> void:
    checks.append("%s:%s" % [name, "PASS" if condition else "FAIL"])
    if not condition:
        failed += 1
        push_error("CHECK FAILED: " + name)

func _finish() -> void:
    print("RESULT ", " ".join(checks))
    print("RESULT failed=%d" % failed)
    get_tree().quit(0 if failed == 0 else 1)
