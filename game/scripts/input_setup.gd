extends Node

const ACTIONS_WITH_KEYS := [
    "move_left", "move_right", "jump", "attack", "dash", "skill", "ultimate", "talisman"
]

const PAD_BUTTONS := {
    "jump": JOY_BUTTON_A,
    "attack": JOY_BUTTON_X,
    "dash": JOY_BUTTON_B,
    "skill": JOY_BUTTON_Y,
    "ultimate": JOY_BUTTON_RIGHT_SHOULDER,
    "talisman": JOY_BUTTON_LEFT_SHOULDER,
    "pause": JOY_BUTTON_START,
    "ui_accept": JOY_BUTTON_A,
    "ui_cancel": JOY_BUTTON_B,
    "ui_up": JOY_BUTTON_DPAD_UP,
    "ui_down": JOY_BUTTON_DPAD_DOWN,
    "ui_left": JOY_BUTTON_DPAD_LEFT,
    "ui_right": JOY_BUTTON_DPAD_RIGHT,
    "ui_focus_next": JOY_BUTTON_DPAD_DOWN,
    "ui_focus_prev": JOY_BUTTON_DPAD_UP,
}

const PAD_AXES := {
    "move_left": [JOY_AXIS_LEFT_X, -1.0],
    "move_right": [JOY_AXIS_LEFT_X, 1.0],
}

func _ready() -> void:
    _disable_ime()
    _remap_actions_to_keycode()
    _setup_gamepad()
    Input.joy_connection_changed.connect(_on_joy_connection_changed)

func _on_joy_connection_changed(device: int, connected: bool) -> void:
    if connected:
        print("手柄已连接：设备 %d（%s）" % [device, Input.get_joy_name(device)])
    else:
        print("手柄已断开：设备 %d" % device)

func _setup_gamepad() -> void:
    for action in PAD_BUTTONS.keys():
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        var button_event := InputEventJoypadButton.new()
        button_event.button_index = int(PAD_BUTTONS[action])
        button_event.device = -1
        InputMap.action_add_event(action, button_event)
    for action in PAD_AXES.keys():
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        var axis_event := InputEventJoypadMotion.new()
        axis_event.axis = int(PAD_AXES[action][0])
        axis_event.axis_value = float(PAD_AXES[action][1])
        axis_event.device = -1
        InputMap.action_add_event(action, axis_event)

func vibrate(weak: float = 0.4, strong: float = 0.7, duration: float = 0.12) -> void:
    for device in Input.get_connected_joypads():
        Input.start_joy_vibration(device, weak, strong, duration)

func _notification(what: int) -> void:
    match what:
        NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
            _disable_ime()

func _disable_ime() -> void:
    if DisplayServer.get_name() == "headless":
        return
    if DisplayServer.has_method("window_set_ime_active"):
        DisplayServer.window_set_ime_active(false)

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
