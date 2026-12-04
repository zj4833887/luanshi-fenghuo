extends Node2D

signal wind_changed(direction: Vector2, strength: float)

@export var initial_angle_degrees: float = -18.0
@export var strength: float = 110.0
@export var change_interval: float = 8.0
@export var angle_variance_degrees: float = 28.0
@export var max_strength: float = 180.0

var wind_angle_degrees: float = -18.0
var wind_strength: float = 110.0

var _change_timer: float = 0.0
var _target_angle_degrees: float = -18.0
var _target_strength: float = 110.0
var _rng := RandomNumberGenerator.new()
var _broadcast_timer: float = 0.0
var _tag_timer: float = 0.0

func setup(seed_value: int = 0) -> void:
    wind_angle_degrees = initial_angle_degrees
    wind_strength = strength
    _target_angle_degrees = wind_angle_degrees
    _target_strength = wind_strength
    _rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec())
    _change_timer = change_interval

func get_wind_direction() -> Vector2:
    return Vector2.from_angle(deg_to_rad(wind_angle_degrees))

func get_wind_offset(delta: float) -> Vector2:
    return get_wind_direction() * wind_strength * maxf(delta, 0.0)

func get_wind_state() -> Dictionary:
    return {
        "angle": wind_angle_degrees,
        "strength": wind_strength,
        "direction": get_wind_direction(),
    }

func apply_wind_state(state: Dictionary) -> void:
    wind_angle_degrees = float(state.get("angle", wind_angle_degrees))
    wind_strength = float(state.get("strength", wind_strength))

func _ready() -> void:
    add_to_group("chapter_wind_zone")
    setup()

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    _tag_timer -= delta
    if _tag_timer <= 0.0:
        _tag_timer = 0.5
        _tag_arrow_like_nodes()
    _change_timer -= delta
    if _change_timer <= 0.0:
        _change_timer = change_interval
        _roll_next_wind()
    var blend := 1.0 - exp(-0.7 * delta)
    wind_angle_degrees = lerpf(wind_angle_degrees, _target_angle_degrees, blend)
    wind_strength = lerpf(wind_strength, _target_strength, blend)
    _apply_to_projectiles(delta)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        _broadcast_timer -= delta
        if _broadcast_timer <= 0.0:
            _broadcast_timer = 0.2
            NetworkManager.broadcast_to_ready(self, "_client_wind_state", [get_wind_state()])

func _roll_next_wind() -> void:
    _target_angle_degrees = initial_angle_degrees + _rng.randf_range(
        -angle_variance_degrees, angle_variance_degrees
    )
    _target_strength = _rng.randf_range(strength * 0.65, minf(strength * 1.25, max_strength))
    wind_changed.emit(get_wind_direction(), wind_strength)

func _apply_to_projectiles(delta: float) -> void:
    var offset := get_wind_offset(delta)
    for projectile in get_tree().get_nodes_in_group("projectiles"):
        if projectile == null or not is_instance_valid(projectile):
            continue
        if "is_visual_only" in projectile and bool(projectile.get("is_visual_only")):
            continue
        projectile.global_position += offset
        if "rotation" in projectile:
            projectile.rotation = projectile.rotation + deg_to_rad(wind_angle_degrees) * 0.004

func _tag_arrow_like_nodes() -> void:
    for node in get_tree().root.find_children("*", "Area2D", true, false):
        if not is_instance_valid(node) or node.is_in_group("projectiles"):
            continue
        if "direction" in node and "speed" in node:
            node.add_to_group("projectiles")

@rpc("authority", "call_remote", "unreliable")
func _client_wind_state(state: Dictionary) -> void:
    if BattleAuthority.is_authority:
        return
    apply_wind_state(state)
