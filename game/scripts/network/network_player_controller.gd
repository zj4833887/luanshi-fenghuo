extends CharacterBody2D

@export var sync_interval: float = 0.05

var network_owner_id: int = 1
var _sync_timer: float = 0.0

func setup(peer_id: int, is_local: bool) -> void:
    network_owner_id = peer_id
    set_multiplayer_authority(peer_id)
    set_process_input(is_local)
    set_physics_process(is_local)

func _physics_process(delta: float) -> void:
    _sync_timer -= delta
    if (
        _sync_timer <= 0.0
        and NetworkManager.is_network_active()
        and multiplayer.get_unique_id() == network_owner_id
    ):
        _sync_timer = sync_interval
        _sync_position.rpc(global_position)
    move_and_slide()

@rpc("any_peer", "call_local", "unreliable")
func _sync_position(position_value: Vector2) -> void:
    global_position = position_value
