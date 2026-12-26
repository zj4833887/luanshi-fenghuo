extends Area2D

const SHOP_PANEL_SCENE := preload("res://game/scenes/ui/shop_panel.tscn")
const PropKitScript := preload("res://game/scripts/environment/prop_kit.gd")

signal shop_requested(player_node: Node)

var _panel: CanvasLayer = null
var _inside: bool = false
## 走进去就开面板会把正在进行的战斗直接暂停，这是最刺眼的一处「打断」。
## 现在只登记玩家在范围内，等玩家主动按交互键才开；离开范围自动收起。
var _armed_player: Node2D = null

@onready var visual: Sprite2D = $Visual
@onready var label: Label = $Label

func _ready() -> void:
    _build_stall()
    body_entered.connect(_on_body_entered)
    body_exited.connect(_on_body_exited)
    if label != null:
        label.text = "军需铺"

## `assets/ui/icon/icon_tent.png` 只是一张米色三角占位图，放在关卡里像个白三角。
## 这里换成场景同一套程序化营帐 + 火盆，军需铺才和周围的帐篷、木栅是同一个世界。
func _build_stall() -> void:
    if visual != null:
        visual.visible = false
        visual.texture = null
    # "stall" 是 PropKit 里专门给战斗层调的暖色商摊，不用远景帐篷的雾化配色。
    var stall: Node2D = PropKitScript.build("stall", Vector2(0.0, 2.0), 7311)
    stall.name = "Stall"
    add_child(stall)
    var brazier: Node2D = PropKitScript.build("brazier", Vector2(122.0, 2.0), 7312)
    brazier.name = "StallBrazier"
    brazier.scale = Vector2(0.75, 0.75)
    add_child(brazier)

func _on_body_entered(body: Node2D) -> void:
    if _inside or not body.is_in_group("players") or not body.is_local_player:
        return
    _inside = true
    _armed_player = body
    if label != null:
        label.text = "军需铺 · 按 %s 交易" % _interact_hint()

func _unhandled_input(event: InputEvent) -> void:
    if _armed_player == null or not is_instance_valid(_armed_player):
        return
    if _panel != null and is_instance_valid(_panel) and _panel.visible:
        return
    if not _is_interact_event(event):
        return
    AudioDirector.play("ui_open", -6.0)
    shop_requested.emit(_armed_player)
    _open_panel(_armed_player)
    get_viewport().set_input_as_handled()

func _is_interact_event(event: InputEvent) -> bool:
    # interact 同时绑了键盘 F 和手柄十字键上（见 input_setup.gd）。
    return event.is_action_pressed("interact")

func _interact_hint() -> String:
    return "↑" if Input.get_connected_joypads().size() > 0 else "F"

func _on_body_exited(body: Node2D) -> void:
    if body.is_in_group("players") and body.is_local_player:
        _inside = false
        if _armed_player == body:
            _armed_player = null
        if label != null:
            label.text = "军需铺"
        if _panel != null and is_instance_valid(_panel) and _panel.visible:
            if _panel.has_method("close"):
                _panel.call("close")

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
