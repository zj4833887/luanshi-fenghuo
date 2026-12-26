extends Node2D

## Visible player-side projectile used by ranged basic attacks and skills.
## It never applies damage. The owner resolves hits through BattleAuthority
## and this node only carries the read on screen.

const SHOCKWAVE := preload("res://game/scenes/vfx/crit_shockwave.tscn")

@export var speed: float = 1600.0
@export var lifetime: float = 1.2
@export var texture_path: String = "res://assets/vfx/arrow_04.png"
@export var size_scale: float = 0.16
@export var tint: Color = Color(1.0, 0.93, 0.78, 1.0)
@export var spin_speed: float = 0.0
@export var arc_height: float = 0.0
@export var arrival_ring: bool = true
@export var arrival_color: Color = Color(1.0, 0.76, 0.42, 1.0)
@export var arrival_arc_color: Color = Color(1.0, 0.92, 0.78, 1.0)
@export var arrival_scale: float = 0.16
@export var arrival_intensity: float = 0.8

## Optional damage callback. The owner captures its attack id/proc at launch
## and resolves damage through BattleAuthority when the bolt reaches the target.
var on_arrival: Callable = Callable()
var arrival_target: Node = null
var callable_owner: Node = null
var callable_method: String = ""
var callable_args: Array = []

var _sprite: Sprite2D = null
var _start: Vector2 = Vector2.ZERO
var _target: Vector2 = Vector2.ZERO
var _duration: float = 0.1
var _travel: float = 0.0
var _finished: bool = false

func _ready() -> void:
    add_to_group("hero_bolt")
    add_to_group("skill_vfx")
    set_process(false)
    z_index = 6
    _sprite = Sprite2D.new()
    if ResourceLoader.exists(texture_path):
        _sprite.texture = load(texture_path)
    _sprite.scale = Vector2(size_scale, size_scale)
    _sprite.modulate = tint
    add_child(_sprite)

func launch(from_position: Vector2, target_position: Vector2) -> void:
    global_position = from_position
    _start = from_position
    _target = target_position
    var distance := from_position.distance_to(target_position)
    _duration = clampf(distance / maxf(speed, 1.0), 0.035, lifetime)
    _travel = 0.0
    set_process(true)
    if _sprite != null and distance > 0.01:
        _sprite.rotation = (target_position - from_position).angle()

func _process(delta: float) -> void:
    if _finished:
        return
    if not is_inside_tree():
        queue_free()
        return
    _travel = minf(_travel + delta, _duration)
    var ratio := _travel / maxf(_duration, 0.001)
    var flat_position := _start.lerp(_target, ratio)
    global_position = flat_position + Vector2(0.0, -sin(ratio * PI) * arc_height)
    if _sprite != null and not is_zero_approx(spin_speed):
        _sprite.rotation += spin_speed * delta
    if ratio >= 1.0:
        _finish()

func _finish() -> void:
    if _finished:
        return
    _finished = true
    set_process(false)
    queue_free()
    remove_from_group("hero_bolt")
    remove_from_group("skill_vfx")
    if arrival_ring:
        var host := get_parent()
        if host != null and is_instance_valid(host):
            var ring := SHOCKWAVE.instantiate()
            ring.set("ring_color", arrival_color)
            ring.set("arc_color", arrival_arc_color)
            ring.set("ring_scale", arrival_scale)
            ring.set("arc_scale", maxf(arrival_scale * 0.62, 0.04))
            ring.set("intensity", arrival_intensity)
            ring.add_to_group("skill_vfx")
            host.add_child(ring)
            ring.global_position = global_position
    if callable_owner != null and is_instance_valid(callable_owner) \
            and callable_owner.has_method(callable_method):
        callable_owner.call(callable_method, callable_args)
