class_name PropLabel
extends Label

## World prop captions stay hidden until the local player is close enough to
## interact. Permanent labels turned a room full of props into unreadable
## overlapping text; proximity keeps the info without the clutter.

@export var reveal_radius: float = 190.0
@export var fade_time: float = 0.18
@export var float_height: float = 22.0

var _player: Node2D = null
var _alpha: float = 0.0
var _base_position: Vector2 = Vector2.ZERO
var _has_base: bool = false

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    if not _has_base:
        _base_position = position
        _has_base = true
    modulate.a = 0.0
    visible = false
    set_process(true)

func _process(delta: float) -> void:
    if _player == null or not is_instance_valid(_player):
        _player = BattleAuthority.find_local_player() as Node2D
        if _player == null:
            return
    var owner_node := get_parent() as Node2D
    if owner_node == null:
        return
    var distance := owner_node.global_position.distance_to(_player.global_position)
    var target := 1.0 if distance <= reveal_radius else 0.0
    _alpha = move_toward(_alpha, target, delta / maxf(fade_time, 0.01))
    modulate.a = _alpha
    visible = _alpha > 0.01
    if visible:
        position = _base_position - Vector2(0.0, float_height * (1.0 - _alpha) * 0.5)

func is_revealed() -> bool:
    return _alpha > 0.5
