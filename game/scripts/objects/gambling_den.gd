extends Area2D

const ItemDatabase := preload("res://game/scripts/item_database.gd")

@export var gold_cost: int = 40

var _used: bool = false
var _requested: bool = false

@onready var visual: Sprite2D = $Visual
@onready var label: Label = $Label

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    label.text = "赌坊 · %d金一赌" % gold_cost

func _on_body_entered(body: Node2D) -> void:
    if _used or _requested or not body.is_in_group("players") or not body.is_local_player:
        return
    if body.gold < gold_cost:
        label.text = "赌坊：金币不足"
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
    if _used or player_node.gold < gold_cost:
        _requested = false
        return
    _used = true
    BattleAuthority.request_gold(player_node.network_owner_id, -gold_cost)
    var roll := randi() % 100
    var message := ""
    if roll < 55:
        var reward := ItemDatabase.get_random_normal_item()
        BattleAuthority.request_item(player_node.network_owner_id, reward)
        message = "赢得 %s" % reward["name"]
    elif roll < 80:
        BattleAuthority.request_gold(player_node.network_owner_id, gold_cost * 2)
        message = "赢得 %d 金币" % (gold_cost * 2)
    else:
        message = "血本无归"
    label.text = "赌坊：%s" % message
    visual.modulate = Color(0.45, 0.45, 0.45)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_result", [message])

@rpc("authority", "call_remote", "reliable")
func _client_result(message: String) -> void:
    _used = true
    label.text = "赌坊：%s" % message
    visual.modulate = Color(0.45, 0.45, 0.45)
