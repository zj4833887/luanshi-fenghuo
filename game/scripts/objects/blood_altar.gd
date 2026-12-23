extends Area2D

@export var health_cost: int = 120
@export var item_count: int = 2

const CHEST_SCENE := preload("res://game/scenes/objects/chest.tscn")

var _used: bool = false
var _requested: bool = false

@onready var visual: Sprite2D = $Visual
@onready var label: Label = $Label

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    label.text = "血祭坛：献祭 %d 生命换 2 件道具" % health_cost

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
    BattleAuthority.request_player_damage(
        player_node.network_owner_id, health_cost, player_node.global_position
    )
    var chest := CHEST_SCENE.instantiate()
    chest.item_count = item_count
    get_parent().add_child(chest)
    chest.global_position = global_position + Vector2(80, 0)
    visual.modulate = Color(0.45, 0.45, 0.45)
    label.text = "血祭已完成"
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(
            self, "_client_used", [player_node.network_owner_id, health_cost, global_position]
        )

@rpc("authority", "call_remote", "reliable")
func _client_used(owner_id: int, cost: int, altar_position: Vector2) -> void:
    _used = true
    visual.modulate = Color(0.45, 0.45, 0.45)
    label.text = "血祭已完成"
    var chest := CHEST_SCENE.instantiate()
    chest.item_count = item_count
    get_parent().add_child(chest)
    chest.global_position = altar_position + Vector2(80, 0)
