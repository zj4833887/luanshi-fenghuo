extends Area2D

const ItemDatabase := preload("res://game/scripts/item_database.gd")

@export var required_items: int = 3
@export var gold_cost: int = 30

var _used: bool = false
var _requested: bool = false

@onready var visual: Sprite2D = $Visual
@onready var label: Label = $Label

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    label.text = "丹炉 · 3道具+%d金换稀有" % gold_cost

func _on_body_entered(body: Node2D) -> void:
    if _used or _requested or not body.is_in_group("players") or not body.is_local_player:
        return
    if body.items.size() < required_items:
        label.text = "丹炉：需要 %d 件道具" % required_items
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
    if _used or player_node.items.size() < required_items or player_node.gold < gold_cost:
        _requested = false
        return
    _used = true
    for _index in required_items:
        player_node.items.pop_back()
    BattleAuthority.request_gold(player_node.network_owner_id, -gold_cost)
    var reward := _pick_rare_item()
    BattleAuthority.request_item(player_node.network_owner_id, reward)
    visual.modulate = Color(0.45, 0.45, 0.45)
    label.text = "丹炉：已炼成 %s" % reward["name"]
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_used", [player_node.network_owner_id, reward])

@rpc("authority", "call_remote", "reliable")
func _client_used(owner_id: int, reward: Dictionary) -> void:
    _used = true
    visual.modulate = Color(0.45, 0.45, 0.45)
    label.text = "丹炉：已炼成 %s" % reward.get("name", "道具")

func _pick_rare_item() -> Dictionary:
    var pool: Array = []
    for item in ItemDatabase.ITEMS:
        if item.get("id", "").begins_with("R") or item.get("id", "").begins_with("T"):
            pool.append(item)
    if pool.is_empty():
        return ItemDatabase.get_random_normal_item()
    return pool[randi() % pool.size()]
