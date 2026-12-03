extends CharacterBody2D

@export var sync_interval: float = 0.05

var network_owner_id: int = 1
var _sync_timer: float = 0.0
var _leaving_tree: bool = false

func setup(peer_id: int, is_local: bool) -> void:
    network_owner_id = peer_id
    set_multiplayer_authority(peer_id)
    set_process_input(is_local)
    set_physics_process(is_local)

func _exit_tree() -> void:
    _leaving_tree = true

func _physics_process(delta: float) -> void:
    if _leaving_tree:
        return
    _sync_timer -= delta
    if (
        _sync_timer <= 0.0
        and NetworkManager.is_network_active()
        and NetworkManager.is_connection_ready()
        and multiplayer.get_unique_id() == network_owner_id
        and is_inside_tree()
    ):
        _sync_timer = sync_interval
        _sync_position.rpc(global_position)
    move_and_slide()

@rpc("any_peer", "call_local", "unreliable")
func _sync_position(position_value: Vector2) -> void:
    global_position = position_value
