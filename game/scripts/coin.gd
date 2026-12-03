extends Area2D

@export var value: int = 1
@export var magnet_radius: float = 96.0
@export var attract_speed: float = 520.0
@export var lifetime: float = 30.0

var coin_id: int = 0
var _remaining_lifetime: float
var _target: Node2D
var _collected: bool = false

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    _remaining_lifetime = lifetime
    if coin_id == 0:
        coin_id = get_instance_id()

func _physics_process(delta: float) -> void:
    if _collected:
        return
    _remaining_lifetime -= delta
    if _remaining_lifetime <= 0.0:
        queue_free()
        return

    if _target == null or not is_instance_valid(_target):
        _find_target()

    if _target != null and is_instance_valid(_target):
        var direction := _target.global_position - global_position
        if direction.length() <= magnet_radius:
            position += direction.normalized() * attract_speed * delta

func _find_target() -> void:
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.is_local_player:
            _target = player_node
            return

func _on_body_entered(body: Node2D) -> void:
    if _collected or not body.is_in_group("players") or not body.is_local_player:
        return
    _collected = true
    visible = false
    AudioDirector.play_varied("coin", -8.0)
    set_deferred("monitoring", false)
    BattleAuthority.request_coin_collect(coin_id, body.network_owner_id, value)
