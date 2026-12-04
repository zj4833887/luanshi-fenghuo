extends CanvasLayer

signal restart_requested
signal map_requested

@onready var title_label: Label = $CenterContainer/ResultBox/TitleLabel
@onready var detail_label: Label = $CenterContainer/ResultBox/DetailLabel
@onready var restart_button: Button = $CenterContainer/ResultBox/RestartButton
@onready var map_button: Button = $CenterContainer/ResultBox/MapButton

func show_result(victory: bool, detail: String = "") -> void:
    title_label.text = "胜利！" if victory else "战斗失败"
    if detail.strip_edges() == "":
        detail_label.text = "敌军已破，烽火暂息" if victory else "主公力竭，重整旗鼓"
    else:
        detail_label.text = detail
    restart_button.visible = true
    map_button.visible = true
    restart_button.text = "再战一次"
    map_button.text = "返回章节地图"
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
    _build_backdrop()
    restart_button.pressed.connect(func(): restart_requested.emit())
    map_button.pressed.connect(func(): map_requested.emit())

func _build_backdrop() -> void:
    if get_node_or_null("Backdrop") != null:
        return
    var backdrop := ColorRect.new()
    backdrop.name = "Backdrop"
    backdrop.color = Color(0.012, 0.015, 0.020, 0.86)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(backdrop)
    move_child(backdrop, 0)
