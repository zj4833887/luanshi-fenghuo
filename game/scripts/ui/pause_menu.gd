extends CanvasLayer

@onready var resume_button: Button = $CenterContainer/PauseBox/ResumeButton
@onready var menu_button: Button = $CenterContainer/PauseBox/MenuButton

var _paused: bool = false
var _returning_to_menu: bool = false

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
        _toggle_pause()

func _toggle_pause() -> void:
    _paused = not _paused
    get_tree().paused = _paused
    visible = _paused
    if _paused:
        AudioDirector.pause_music()
        resume_button.grab_focus()
    else:
        AudioDirector.resume_music()

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    resume_button.pressed.connect(_toggle_pause)
    menu_button.pressed.connect(_on_return_menu)
    resume_button.focus_mode = Control.FOCUS_ALL
    menu_button.focus_mode = Control.FOCUS_ALL
    UIFactory.prepare_button(resume_button, Vector2(320, 58))
    UIFactory.prepare_button(menu_button, Vector2(320, 58))

func _on_return_menu() -> void:
    if _returning_to_menu:
        return
    _returning_to_menu = true
    get_tree().paused = false
    AudioDirector.stop_music()
    if NetworkManager.is_network_active():
        NetworkManager.notify_battle_leave()
    await NetworkManager.leave_game()
    get_tree().change_scene_to_file("res://game/scenes/menus/main_menu.tscn")
