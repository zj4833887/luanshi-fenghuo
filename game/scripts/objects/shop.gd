extends Area2D

const SHOP_PANEL_SCENE := preload("res://game/scenes/ui/shop_panel.tscn")

signal shop_requested(player_node: Node)

var _panel: Control = null
var _inside: bool = false

@onready var visual: Sprite2D = $Visual
@onready var label: Label = $Label

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    body_exited.connect(_on_body_exited)
    if label != null:
        label.text = "军需铺"

func _on_body_entered(body: Node2D) -> void:
    if _inside or not body.is_in_group("players") or not body.is_local_player:
        return
    _inside = true
    AudioDirector.play("ui_open", -6.0)
    shop_requested.emit(body)
    _open_panel(body)

func _on_body_exited(body: Node2D) -> void:
    if body.is_in_group("players") and body.is_local_player:
        _inside = false
        if label != null:
            label.text = "军需铺"

func _open_panel(player_node: Node) -> void:
    var host := get_tree().current_scene
    if host == null:
        return
    if _panel == null or not is_instance_valid(_panel):
        _panel = SHOP_PANEL_SCENE.instantiate()
        host.add_child(_panel)
    if _panel.has_method("set_player"):
        _panel.set_player(player_node)
    if _panel.has_method("open"):
        _panel.open(player_node)
    get_tree().paused = true
    _panel.process_mode = Node.PROCESS_MODE_ALWAYS
    if label != null:
        label.text = "军需铺 · 已开"
