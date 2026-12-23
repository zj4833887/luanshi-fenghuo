extends Node

const SETTINGS_SCENE := preload("res://game/scenes/ui/settings_panel.tscn")
const SETTINGS_PATH := "user://settings.cfg"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
    await _run()
    print("RESULT total=%d failed=%d" % [_passed + _failed, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, condition: bool) -> void:
    if condition:
        _passed += 1
        print("PASS %s" % label)
    else:
        _failed += 1
        print("FAIL %s" % label)

func _run() -> void:
    await get_tree().process_frame
    var original := GameSettings.keep_awake

    GameSettings.set_keep_awake(false)
    _check("keep_awake_can_disable", not GameSettings.keep_awake)

    GameSettings.set_keep_awake(true)
    _check("keep_awake_can_enable", GameSettings.keep_awake)

    var config := ConfigFile.new()
    var loaded := config.load(SETTINGS_PATH) == OK
    _check("keep_awake_saved", loaded and bool(config.get_value("display", "keep_awake", false)))

    var panel := SETTINGS_SCENE.instantiate()
    add_child(panel)
    await get_tree().process_frame
    var check: CheckButton = panel.get_node_or_null(
        "Center/Frame/Margin/Body/RowsScroll/Rows/Row_KeepAwake/Check_KeepAwake"
    )
    _check("settings_has_keep_awake", check != null)
    if check != null:
        check.button_pressed = false
        _check("settings_toggles_keep_awake", not GameSettings.keep_awake)
        check.button_pressed = true
        _check("settings_restores_keep_awake", GameSettings.keep_awake)

    panel.queue_free()
    await get_tree().process_frame
    GameSettings.set_keep_awake(original)
