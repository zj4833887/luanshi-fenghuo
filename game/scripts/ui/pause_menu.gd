extends CanvasLayer

@onready var resume_button: Button = $CenterContainer/PauseBox/ResumeButton
@onready var menu_button: Button = $CenterContainer/PauseBox/MenuButton

var _paused: bool = false

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        _toggle_pause()

func _toggle_pause() -> void:
    _paused = not _paused
    get_tree().paused = _paused
    visible = _paused

func _ready() -> void:
    resume_button.pressed.connect(_toggle_pause)
    menu_button.pressed.connect(_on_return_menu)

func _on_return_menu() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file("res://game/scenes/menus/main_menu.tscn")
