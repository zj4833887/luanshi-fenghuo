extends CanvasLayer

signal restart_requested
signal map_requested

@onready var title_label: Label = $CenterContainer/ResultBox/TitleLabel
@onready var detail_label: Label = $CenterContainer/ResultBox/DetailLabel
@onready var restart_button: Button = $CenterContainer/ResultBox/RestartButton
@onready var map_button: Button = $CenterContainer/ResultBox/MapButton

func show_result(victory: bool, detail: String = "") -> void:
    title_label.text = "胜利" if victory else "失败"
    detail_label.text = detail
    restart_button.visible = true
    map_button.visible = true
    visible = true
    AudioDirector.play("victory" if victory else "defeat")
    restart_button.grab_focus()

func show_connection_status(title: String, detail: String) -> void:
    title_label.text = title
    detail_label.text = detail
    restart_button.visible = false
    map_button.visible = false
    visible = true

func _ready() -> void:
    restart_button.pressed.connect(func(): restart_requested.emit())
    map_button.pressed.connect(func(): map_requested.emit())
