extends Node

## Actions that get a keyboard binding when one is missing.
const ACTIONS_WITH_KEYS := [
    "move_left", "move_right", "move_up", "move_down",
    "jump", "attack", "dash", "skill", "ultimate", "talisman", "revive",
    "interact",
    "skill_1", "skill_2", "skill_3", "skill_4",
]

## Every gameplay action must expose both a keyboard and a gamepad binding.
const GAMEPLAY_ACTIONS := [
    "move_left", "move_right", "jump", "attack", "dash", "skill", "ultimate",
    "talisman", "revive", "move_up", "move_down",
    "interact",
    "skill_1", "skill_2", "skill_3", "skill_4",
]

## Face buttons and shoulders. Each action may list several buttons.
##
## One physical button may only belong to ONE action. The previous table bound
## A to both attack and jump, LB to both talisman and skill_1, and RB to both
## dash and skill_2, so a single press fired two behaviours and the pad felt
## broken. The layout below is the standard action-game split:
##   A jump · X attack · B roll · Y ultimate · LB/RB/L3/R3 skill 1-4
const PAD_BUTTONS := {
    "attack": [JOY_BUTTON_X],
    "dash": [JOY_BUTTON_B],
    "ultimate": [JOY_BUTTON_Y],
    "jump": [JOY_BUTTON_A],
    # Legacy "skill" is an alias for skill slot 1: player.gd checks "skill"
    # first and only falls through to skill_1..4 when it did not fire, so the
    # shared LB press can never double-cast.
    "skill": [JOY_BUTTON_LEFT_SHOULDER],
    # Hold-to-revive on a face button that nothing else uses.
    "revive": [JOY_BUTTON_BACK],
    # 符箓放在 LT，交互放在十字键上；LB/RB 留给技能槽。
    "talisman": [],
    "interact": [JOY_BUTTON_DPAD_UP],
    # D-pad drives the 8-way move axes; right stick mirrors it.
    "move_left": [JOY_BUTTON_DPAD_LEFT],
    "move_right": [JOY_BUTTON_DPAD_RIGHT],
    "move_up": [JOY_BUTTON_DPAD_UP],
    "move_down": [JOY_BUTTON_DPAD_DOWN],
    # Skill slots: LB / RB / L3 / R3.
    "skill_1": [JOY_BUTTON_LEFT_SHOULDER],
    "skill_2": [JOY_BUTTON_RIGHT_SHOULDER],
    "skill_3": [JOY_BUTTON_LEFT_STICK],
    "skill_4": [JOY_BUTTON_RIGHT_STICK],
    "pause": [JOY_BUTTON_START],
    "ui_accept": [JOY_BUTTON_A],
    "ui_cancel": [JOY_BUTTON_B],
    "ui_up": [JOY_BUTTON_DPAD_UP],
    "ui_down": [JOY_BUTTON_DPAD_DOWN],
    "ui_left": [JOY_BUTTON_DPAD_LEFT],
    "ui_right": [JOY_BUTTON_DPAD_RIGHT],
    "ui_focus_next": [JOY_BUTTON_DPAD_DOWN],
    "ui_focus_prev": [JOY_BUTTON_DPAD_UP],
}

## Analog sticks and triggers.
const PAD_AXES := {
    "move_left": [JOY_AXIS_LEFT_X, -1.0],
    "move_right": [JOY_AXIS_LEFT_X, 1.0],
    # Both sticks drive the depth axis. The left stick is what a player reaches
    # for by default; only mapping the right stick made the hero feel locked to
    # a single line on a pad even though the code supported 8-way movement.
    "move_up": [JOY_AXIS_LEFT_Y, -1.0],
    "move_down": [JOY_AXIS_LEFT_Y, 1.0],
    "talisman": [JOY_AXIS_TRIGGER_LEFT, 1.0],
    "attack": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}

## Extra axis bindings for actions that already own a primary stick axis. The
## right stick still works as a secondary depth control, which is what twin-stick
## players expect.
const PAD_EXTRA_AXES := {
    "move_up": [JOY_AXIS_RIGHT_Y, -1.0],
    "move_down": [JOY_AXIS_RIGHT_Y, 1.0],
}

## Fallback keyboard bindings, used when project.godot does not define the
## action yet. Physical keycodes keep AZERTY/QWERTZ layouts working.
const PAD_FALLBACK_KEYS := {
    "jump": KEY_SPACE,
    "attack": KEY_J,
    "dash": KEY_K,
    "skill": KEY_L,
    "ultimate": KEY_U,
    "talisman": KEY_T,
    "revive": KEY_E,
    "interact": KEY_F,
    "move_up": KEY_W,
    "move_down": KEY_S,
    "skill_1": KEY_1,
    "skill_2": KEY_2,
    "skill_3": KEY_3,
    "skill_4": KEY_4,
}

## Arrow-key bindings for all four move axes. project.godot only ships W/A/S/D
## for movement, which makes the d-pad-like arrow keys silently do nothing for
## up/down even though left/right work. Ensure both wasd and arrows always move.
const MOVE_ARROW_KEYS := {
    "move_left": [KEY_LEFT],
    "move_right": [KEY_RIGHT],
    "move_up": [KEY_UP],
    "move_down": [KEY_DOWN],
}

## Actions whose trigger/analog threshold should be forgiving.
const ANALOG_SENSITIVE_ACTIONS := ["attack", "skill", "jump"]

const DEFAULT_DEADZONE := 0.24
const DEFAULT_TRIGGER_DEADZONE := 0.35

## Configurable deadzones.
var joystick_deadzone: float = DEFAULT_DEADZONE
var trigger_deadzone: float = DEFAULT_TRIGGER_DEADZONE

## Vibration profile, in the 0..1 range expected by Input.start_joy_vibration.
var vibration_weak: float = 0.35
var vibration_strong: float = 0.75
var vibration_duration: float = 0.12
var vibration_enabled: bool = true

func _ready() -> void:
    _disable_ime()
    _remap_actions_to_keycode()
    _ensure_fallback_keyboard_bindings()
    _ensure_move_arrow_bindings()
    _setup_gamepad()
    _apply_deadzones()
    if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
        Input.joy_connection_changed.connect(_on_joy_connection_changed)

func _on_joy_connection_changed(device: int, connected: bool) -> void:
    if connected:
        print("手柄已连接：设备 %d（%s）" % [device, Input.get_joy_name(device)])
        # A pad plugged in after boot still needs the gamepad events present in
        # InputMap. Rebuild idempotently so a late connect happens on this very
        # session instead of requiring a restart.
        _setup_gamepad()
        _apply_deadzones()
    else:
        print("手柄已断开：设备 %d" % device)

func _setup_gamepad() -> void:
    for action in PAD_BUTTONS.keys():
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        for button_index in _button_list(PAD_BUTTONS[action]):
            if _has_joy_button_event(action, int(button_index), -1):
                continue
            var button_event := InputEventJoypadButton.new()
            button_event.button_index = int(button_index)
            button_event.device = -1
            button_event.pressed = true
            InputMap.action_add_event(action, button_event)
    for action in PAD_AXES.keys():
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        if _has_joy_axis_event(action, int(PAD_AXES[action][0]), float(PAD_AXES[action][1]), -1):
            continue
        var axis_event := InputEventJoypadMotion.new()
        axis_event.axis = int(PAD_AXES[action][0])
        axis_event.axis_value = float(PAD_AXES[action][1])
        axis_event.device = -1
        InputMap.action_add_event(action, axis_event)
    for action in PAD_EXTRA_AXES.keys():
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        if _has_joy_axis_event(action, int(PAD_EXTRA_AXES[action][0]), float(PAD_EXTRA_AXES[action][1]), -1):
            continue
        var extra_event := InputEventJoypadMotion.new()
        extra_event.axis = int(PAD_EXTRA_AXES[action][0])
        extra_event.axis_value = float(PAD_EXTRA_AXES[action][1])
        extra_event.device = -1
        InputMap.action_add_event(action, extra_event)

## Recreate every gamepad-bearing action from its current event list.
## Godot 4.4 can leave an existing project action's live state stale after a
## key event is erased and re-added (attack is the visible case because it
## also owns a mouse button and right trigger). The InputMap data looks
## correct, but Input.is_action_pressed("attack") stays false for X. Rebuilding
## the action resets that state without changing any bindings or deadzones.
func canonicalize_gamepad_actions() -> void:
    var actions: Array[String] = []
    for action in PAD_BUTTONS.keys():
        var name := str(action)
        if not actions.has(name):
            actions.append(name)
    for action in PAD_AXES.keys():
        var name := str(action)
        if not actions.has(name):
            actions.append(name)
    for action in PAD_EXTRA_AXES.keys():
        var name := str(action)
        if not actions.has(name):
            actions.append(name)
    for action in actions:
        if not InputMap.has_action(action):
            continue
        var events := InputMap.action_get_events(action)
        var deadzone := InputMap.action_get_deadzone(action)
        InputMap.erase_action(action)
        InputMap.add_action(action, deadzone)
        for event in events:
            InputMap.action_add_event(action, event)

func _has_joy_button_event(action: String, button_index: int, device: int) -> bool:
    for event in InputMap.action_get_events(action):
        if event is InputEventJoypadButton \
                and (event as InputEventJoypadButton).button_index == button_index \
                and (event as InputEventJoypadButton).device == device:
            return true
    return false

func _has_joy_axis_event(action: String, axis: int, axis_value: float, device: int) -> bool:
    for event in InputMap.action_get_events(action):
        if event is InputEventJoypadMotion \
                and (event as InputEventJoypadMotion).axis == axis \
                and is_equal_approx((event as InputEventJoypadMotion).axis_value, axis_value) \
                and (event as InputEventJoypadMotion).device == device:
            return true
    return false

## Normalizes a button entry that may be a single index or an array.
func _button_list(value) -> Array:
    if value is Array:
        return value
    return [value]

## project.godot ships physical_keycode-only events. Some platforms still
## expect a keycode copy, so mirror every physical binding onto a keycode one.
func _remap_actions_to_keycode() -> void:
    for action in ACTIONS_WITH_KEYS:
        if not InputMap.has_action(action):
            continue
        var events := InputMap.action_get_events(action)
        var additions: Array[InputEventKey] = []
        for event in events:
            var key_event := event as InputEventKey
            if key_event == null:
                continue
            if key_event.physical_keycode == 0 or key_event.keycode != 0:
                continue
            var remapped := InputEventKey.new()
            remapped.keycode = key_event.physical_keycode
            remapped.pressed = true
            additions.append(remapped)
        for remapped in additions:
            InputMap.action_add_event(action, remapped)

## Guarantee every gameplay action owns at least one keyboard event even if
## project.godot has not been updated yet.
func _ensure_fallback_keyboard_bindings() -> void:
    for action in PAD_FALLBACK_KEYS.keys():
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        if _has_keyboard_event(action):
            continue
        var key_event := InputEventKey.new()
        key_event.physical_keycode = int(PAD_FALLBACK_KEYS[action])
        key_event.keycode = int(PAD_FALLBACK_KEYS[action])
        key_event.pressed = true
        InputMap.action_add_event(action, key_event)

## Adds an arrow-key copy for every movement axis if it is missing. This keeps
## the physical-keycode convention used everywhere else so AZERTY/QWERTZ layouts
## stay correct and the IME fix in the remap pass still applies to the arrows.
func _ensure_move_arrow_bindings() -> void:
    for action in MOVE_ARROW_KEYS.keys():
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        for key in _key_list(MOVE_ARROW_KEYS[action]):
            if _has_physical_key_event(action, key):
                continue
            var key_event := InputEventKey.new()
            key_event.physical_keycode = int(key)
            key_event.keycode = int(key)
            key_event.pressed = true
            InputMap.action_add_event(action, key_event)

func _has_physical_key_event(action: String, physical_keycode: int) -> bool:
    for event in InputMap.action_get_events(action):
        if event is InputEventKey and event.physical_keycode == physical_keycode:
            return true
    return false

func _key_list(value) -> Array:
    if value is Array:
        return value
    return [value]

func _has_keyboard_event(action: String) -> bool:
    for event in InputMap.action_get_events(action):
        if event is InputEventKey:
            return true
    return false

func _apply_deadzones() -> void:
    for action in GAMEPLAY_ACTIONS:
        if not InputMap.has_action(action):
            continue
        var threshold := trigger_deadzone if action in ANALOG_SENSITIVE_ACTIONS else joystick_deadzone
        InputMap.action_set_deadzone(action, threshold)

## True when the action owns at least one joypad button event.
func has_gamepad_binding(action: String) -> bool:
    if not InputMap.has_action(action):
        return false
    for event in InputMap.action_get_events(action):
        if event is InputEventJoypadButton:
            return true
    return false

## True when the action owns at least one joypad axis event.
func has_gamepad_axis_binding(action: String) -> bool:
    if not InputMap.has_action(action):
        return false
    for event in InputMap.action_get_events(action):
        if event is InputEventJoypadMotion:
            return true
    return false

## True when the action owns at least one keyboard event.
func has_keyboard_binding(action: String) -> bool:
    return InputMap.has_action(action) and _has_keyboard_event(action)

func vibrate(weak: float = -1.0, strong: float = -1.0, duration: float = -1.0) -> void:
    if not vibration_enabled:
        return
    var weak_value: float = vibration_weak if weak < 0.0 else clampf(weak, 0.0, 1.0)
    var strong_value: float = vibration_strong if strong < 0.0 else clampf(strong, 0.0, 1.0)
    var duration_value: float = vibration_duration if duration < 0.0 else maxf(duration, 0.0)
    for device in Input.get_connected_joypads():
        Input.start_joy_vibration(device, weak_value, strong_value, duration_value)

## Stop any in-flight rumble, e.g. when the player is downed.
func stop_vibration() -> void:
    for device in Input.get_connected_joypads():
        Input.stop_joy_vibration(device)

## Scale the global rumble profile. Values are clamped to 0..1.
func set_vibration(weak: float, strong: float, duration: float = -1.0) -> void:
    vibration_weak = clampf(weak, 0.0, 1.0)
    vibration_strong = clampf(strong, 0.0, 1.0)
    if duration >= 0.0:
        vibration_duration = maxf(duration, 0.0)

func _notification(what: int) -> void:
    match what:
        NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
            _disable_ime()

func _disable_ime() -> void:
    if DisplayServer.get_name() == "headless":
        return
    if DisplayServer.has_method("window_set_ime_active"):
        DisplayServer.window_set_ime_active(false)
