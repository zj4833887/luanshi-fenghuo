extends Area2D

signal blessing_chosen(blessing: Dictionary)

@export var blessing_id: String = "power"
var _used: bool = false
var _requested: bool = false

@onready var visual: Sprite2D = $Visual
@onready var label: Label = $Label

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    label.text = "神龛"
    setup_blessing(blessing_id)

func setup_blessing(id_value: String) -> void:
    blessing_id = id_value
    if blessing_id == "power":
        label.text = "战鼓神龛 · 攻击+8%"
    elif blessing_id == "guard":
        label.text = "石阵神龛 · 生命+60"
    else:
        label.text = "疾风神龛 · 移速+25"

func _on_body_entered(body: Node2D) -> void:
    if _used or _requested or not body.is_in_group("players") or not body.is_local_player:
        return
    _requested = true
    if NetworkManager.is_network_active() and not multiplayer.is_server():
        _request_use.rpc_id(NetworkManager.host_peer_id(), body.network_owner_id)
        return
    _apply_to(body)

@rpc("any_peer", "call_remote", "reliable")
func _request_use(owner_id: int) -> void:
    if not multiplayer.is_server() or _used:
        return
    var target := BattleAuthority.find_player_by_owner(owner_id)
    if target != null:
        _apply_to(target)

func _apply_to(player_node: Node) -> void:
    if _used:
        return
    _used = true
    if blessing_id == "power":
        player_node.attack_damage = int(player_node.attack_damage * 1.08) + 2
    elif blessing_id == "guard":
        player_node.maximum_health += 60
        player_node.current_health += 60
        player_node.health_changed.emit(player_node.current_health, player_node.maximum_health)
    else:
        player_node.move_speed += 25.0
    visual.modulate = Color(0.45, 0.45, 0.45)
    label.text = "已使用"
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_used", [player_node.network_owner_id, blessing_id])

@rpc("authority", "call_remote", "reliable")
func _client_used(owner_id: int, id_value: String) -> void:
    _used = true
    visual.modulate = Color(0.45, 0.45, 0.45)
    label.text = "已使用"
    var target := BattleAuthority.find_player_by_owner(owner_id)
    if target == null:
        return
    if id_value == "power":
        target.attack_damage = int(target.attack_damage * 1.08) + 2
    elif id_value == "guard":
        target.maximum_health += 60
        target.current_health += 60
        target.health_changed.emit(target.current_health, target.maximum_health)
    else:
        target.move_speed += 25.0
