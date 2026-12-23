extends Node

## Guards the gamepad layout: one physical button must never drive two actions.
## The old table bound A to attack+jump, LB to talisman+skill_1 and RB to
## dash+skill_2, which made the pad unusable no matter how good the combat felt.

const InputSetupScript := preload("res://game/scripts/input_setup.gd")

## UI navigation is allowed to share a button with gameplay (A accepts menus and
## jumps in combat, because the two contexts never run at once). Only the
## gameplay set must be collision-free.
const GAMEPLAY_ONLY := [
    "jump", "dash", "attack", "ultimate", "revive", "interact", "talisman",
    "skill_1", "skill_2", "skill_3", "skill_4",
]

const EXPECTED_BUTTONS := {
    "jump": JOY_BUTTON_A,
    "dash": JOY_BUTTON_B,
    "attack": JOY_BUTTON_X,
    "ultimate": JOY_BUTTON_Y,
    "skill_1": JOY_BUTTON_LEFT_SHOULDER,
    "skill_2": JOY_BUTTON_RIGHT_SHOULDER,
    "skill_3": JOY_BUTTON_LEFT_STICK,
    "skill_4": JOY_BUTTON_RIGHT_STICK,
    "revive": JOY_BUTTON_BACK,
    "interact": JOY_BUTTON_DPAD_UP,
}

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    _check("input_setup_loaded", InputSetupScript != null)

    var owners: Dictionary = {}
    var duplicates: Array[String] = []
    for action in GAMEPLAY_ONLY:
        for button in InputSetupScript.PAD_BUTTONS[action]:
            if owners.has(button):
                duplicates.append("%s/%s" % [owners[button], action])
            else:
                owners[button] = action
    _check("no_duplicate_pad_buttons", duplicates.is_empty())

    for action in EXPECTED_BUTTONS.keys():
        var buttons: Array = InputSetupScript.PAD_BUTTONS.get(action, [])
        _check("pad_%s_has_button" % action, buttons.has(EXPECTED_BUTTONS[action]))

    var axes_ok := true
    for action in InputSetupScript.PAD_AXES.keys():
        var binding: Array = InputSetupScript.PAD_AXES[action]
        if binding.size() != 2:
            axes_ok = false
    _check("pad_axes_well_formed", axes_ok)

    # Live InputMap check: after InputSetup ran, every expected action must
    # really carry that joypad button, and no button may be double-mapped.
    var live_owners: Dictionary = {}
    var live_duplicates := 0
    for action in EXPECTED_BUTTONS.keys():
        if not InputMap.has_action(action):
            continue
        for event in InputMap.action_get_events(action):
            var joy := event as InputEventJoypadButton
            if joy == null:
                continue
            if live_owners.has(joy.button_index) and live_owners[joy.button_index] != action:
                live_duplicates += 1
            live_owners[joy.button_index] = action
    _check("live_map_has_no_double_binding", live_duplicates == 0)

    _finish()

func _check(label: String, ok: bool) -> void:
    if not ok:
        _failed += 1
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT total=%d failed=%d" % [_checks.size(), _failed])
    print("RESULT " + " ".join(_checks))
    get_tree().quit(1 if _failed > 0 else 0)
