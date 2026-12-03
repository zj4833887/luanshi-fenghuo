extends Area2D

const ITEM_PICKUP_SCENE := preload("res://game/scenes/objects/item_pickup.tscn")
const ItemDatabase := preload("res://game/scripts/item_database.gd")

@export var item_count: int = 2

var _opened: bool = false

func _ready() -> void:
    body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
    if _opened or not body.is_in_group("players") or not body.is_local_player:
        return
    _opened = true
    if NetworkManager.is_network_active() and not multiplayer.is_server():
        _request_open.rpc_id(1)
        return
    _open()

func _open() -> void:
    if _opened:
        return
    _opened = true
    $Visual.color = Color(0.235, 0.235, 0.235)
    var items: Array = []
    var pickup_ids: Array = []
    var base_id: int = get_instance_id() * 100
    for item_index in item_count:
        items.append(ItemDatabase.get_random_normal_item())
        pickup_ids.append(base_id + item_index)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_spawn_pickups", [items, pickup_ids, global_position], true)
    else:
        _spawn_pickups(items, pickup_ids, global_position)

@rpc("any_peer", "call_remote", "reliable")
func _request_open() -> void:
    if not multiplayer.is_server() or _opened:
        return
    _open()

@rpc("authority", "call_local", "reliable")
func _spawn_pickups(items: Array, pickup_ids: Array, spawn_position: Vector2) -> void:
    _opened = true
    if is_instance_valid($Visual):
        $Visual.color = Color(0.235, 0.235, 0.235)
    for item_index in items.size():
        var pickup := ITEM_PICKUP_SCENE.instantiate()
        pickup.pickup_id = int(pickup_ids[item_index])
        pickup.item = items[item_index]
        get_parent().add_child(pickup)
        pickup.global_position = spawn_position + Vector2(
            randf_range(-24.0, 24.0), randf_range(-32.0, -12.0)
        )
    $Visual.visible = false
