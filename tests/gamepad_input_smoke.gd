extends Node

## Exercises real InputEventJoypadButton / InputEventJoypadMotion matching
## after autoload setup. Static InputMap inspection misses stale action state:
## attack used to advertise X in the map while Input.is_action_pressed("attack")
## still returned false for an actual X button event.

const BUTTON_CASES := [
    [JOY_BUTTON_A, "jump"],
    [JOY_BUTTON_B, "dash"],
    [JOY_BUTTON_X, "attack"],
    [JOY_BUTTON_Y, "ultimate"],
    [JOY_BUTTON_LEFT_SHOULDER, "skill"],
    [JOY_BUTTON_LEFT_SHOULDER, "skill_1"],
    [JOY_BUTTON_RIGHT_SHOULDER, "skill_2"],
    [JOY_BUTTON_LEFT_STICK, "skill_3"],
    [JOY_BUTTON_RIGHT_STICK, "skill_4"],
    [JOY_BUTTON_BACK, "revive"],
    [JOY_BUTTON_DPAD_LEFT, "move_left"],
    [JOY_BUTTON_DPAD_RIGHT, "move_right"],
    [JOY_BUTTON_DPAD_UP, "move_up"],
    [JOY_BUTTON_DPAD_UP, "interact"],
    [JOY_BUTTON_DPAD_DOWN, "move_down"],
    [JOY_BUTTON_START, "pause"],
]

const AXIS_CASES := [
    [JOY_AXIS_LEFT_X, 1.0, "move_right"],
    [JOY_AXIS_LEFT_X, -1.0, "move_left"],
    [JOY_AXIS_LEFT_Y, -1.0, "move_up"],
    [JOY_AXIS_LEFT_Y, 1.0, "move_down"],
    [JOY_AXIS_RIGHT_Y, -1.0, "move_up"],
    [JOY_AXIS_RIGHT_Y, 1.0, "move_down"],
    [JOY_AXIS_TRIGGER_RIGHT, 1.0, "attack"],
    [JOY_AXIS_TRIGGER_LEFT, 1.0, "talisman"],
]

var _failed: int = 0
var _passed: int = 0

func _ready() -> void:
    # Let GameSettings.apply_all() finish its startup rebind before checking.
    await get_tree().process_frame
    await get_tree().process_frame
    for entry in BUTTON_CASES:
        await _check_button(int(entry[0]), str(entry[1]))
    for entry in AXIS_CASES:
        await _check_axis(int(entry[0]), float(entry[1]), str(entry[2]))
    print("RESULT total=%d failed=%d" % [_passed + _failed, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_button(button: int, action: String) -> void:
    var down := InputEventJoypadButton.new()
    down.device = 0
    down.button_index = button
    down.pressed = true
    Input.parse_input_event(down)
    await get_tree().process_frame
    var ok := Input.is_action_pressed(action) and Input.get_action_strength(action) > 0.0
    _record("button_%d_%s" % [button, action], ok)
    var up := InputEventJoypadButton.new()
    up.device = 0
    up.button_index = button
    up.pressed = false
    Input.parse_input_event(up)
    await get_tree().process_frame
    _record("button_%d_%s_releases" % [button, action], not Input.is_action_pressed(action))

func _check_axis(axis: int, value: float, action: String) -> void:
    var event := InputEventJoypadMotion.new()
    event.device = 0
    event.axis = axis
    event.axis_value = value
    Input.parse_input_event(event)
    await get_tree().process_frame
    var ok := Input.is_action_pressed(action) and Input.get_action_strength(action) > 0.0
    _record("axis_%d_%+.1f_%s" % [axis, value, action], ok)
    event.axis_value = 0.0
    Input.parse_input_event(event)
    await get_tree().process_frame
    _record("axis_%d_%+.1f_%s_releases" % [axis, value, action], not Input.is_action_pressed(action))

func _record(label: String, ok: bool) -> void:
    if ok:
        _passed += 1
    else:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
