extends Area2D

## Lobbed boulder. Flies toward a ground target, then detonates for splash
## damage around the impact point. Authority resolves damage, remote instances
## are visual-only like the arrow.

@export var speed: float = 260.0
@export var damage: int = 20
@export var splash_radius: float = 90.0
@export var arc_height: float = 160.0

const DAMAGE_NUMBER_SCENE := preload("res://game/scenes/vfx/damage_number.tscn")

var target_point: Vector2 = Vector2.ZERO
var is_visual_only: bool = false
var _start_point: Vector2
var _flight_time: float = 0.0
var _total_time: float = 1.0
var _detonated: bool = false

func _ready() -> void:
    _start_point = global_position
    _total_time = maxf(_start_point.distance_to(target_point) / maxf(speed, 1.0), 0.2)
    var visual := get_node_or_null("Visual") as Sprite2D
    if visual != null and ResourceLoader.exists("res://assets/vfx/bigburst_01.png"):
        visual.texture = load("res://assets/vfx/bigburst_01.png")
        visual.scale = Vector2(0.5, 0.5)

func _physics_process(delta: float) -> void:
    if _detonated:
        return
    _flight_time += delta
    var t := clampf(_flight_time / _total_time, 0.0, 1.0)
    global_position = _start_point.lerp(target_point, t)
    var arc := sin(t * PI) * arc_height
    var visual := get_node_or_null("Visual") as Sprite2D
    if visual != null:
        visual.position = Vector2(0.0, -arc)
    if t >= 1.0:
        _detonate()

func _detonate() -> void:
    _detonated = true
    if not is_visual_only:
        for body in get_tree().get_nodes_in_group("players"):
            if not is_instance_valid(body) or not body.is_in_group("players"):
                continue
            if body.has_method("take_damage") and _in_radius(body.global_position):
                body.take_damage(damage, global_position)
                var damage_number := DAMAGE_NUMBER_SCENE.instantiate()
                get_parent().add_child(damage_number)
                damage_number.global_position = body.global_position + Vector2(0, -48)
                damage_number.set_amount(damage)
    var burst := preload("res://game/scenes/vfx/death_effect.tscn").instantiate()
    get_parent().add_child(burst)
    burst.global_position = global_position
    AudioDirector.play_varied("hit_clang", -4.0)
    queue_free()

func _in_radius(point: Vector2) -> bool:
    return global_position.distance_squared_to(point) <= splash_radius * splash_radius
