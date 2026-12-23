extends Area2D

@export var value: int = 1
@export var magnet_radius: float = 96.0
@export var attract_speed: float = 520.0
@export var lifetime: float = 30.0

var coin_id: int = 0
var _remaining_lifetime: float
var _target: Node2D
var _collected: bool = false
var _airborne: bool = true
var _pop_velocity: Vector2 = Vector2.ZERO
var _ground_y: float = 0.0
var _ground_locked: bool = false
var _spin: float = 0.0

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    _remaining_lifetime = lifetime
    if coin_id == 0:
        coin_id = get_instance_id()
    # Coins burst out of the corpse instead of blinking into place, which is
    # what makes a kill read as a reward rather than a despawn.
    _pop_velocity = Vector2(randf_range(-70.0, 70.0), randf_range(-260.0, -180.0))
    _spin = randf_range(-6.0, 6.0)

func _physics_process(delta: float) -> void:
    if _collected:
        return
    _remaining_lifetime -= delta
    if _remaining_lifetime <= 0.0:
        queue_free()
        return

    if _airborne:
        if not _ground_locked:
            # global_position is assigned by the spawner after add_child, so the
            # launch height can only be read once the node is in the tree.
            _ground_y = global_position.y
            _ground_locked = true
        _pop_velocity.y += 1100.0 * delta
        position += _pop_velocity * delta
        rotation += _spin * delta
        if position.y >= _ground_y and _pop_velocity.y > 0.0:
            position.y = _ground_y
            _airborne = false
            rotation = 0.0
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
