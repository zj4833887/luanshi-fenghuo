extends Node2D

## Chapter 5 siege pressure: the attacking army walks its arrow volleys across
## the lane. Each volley is telegraphed on the ground first, so the counter-play
## is readable positioning instead of unavoidable chip damage.

signal volley_telegraphed(index: int, position: Vector2)
signal volley_landed(index: int, position: Vector2)

const ARROW_TEXTURE_PATH := "res://assets/vfx/arrow_01.png"
const BURST_TEXTURE_PATH := "res://assets/vfx/burst_01.png"

@export var volley_interval: float = 4.6
@export var telegraph_time: float = 1.15
@export var volley_radius: float = 118.0
@export var arrows_per_volley: int = 7
@export var player_damage: int = 22
@export var enemy_damage: int = 14
@export var zone_min: Vector2 = Vector2(520.0, 470.0)
@export var zone_max: Vector2 = Vector2(2620.0, 690.0)
@export var max_pending: int = 5
@export var lead_target: bool = true

var _spawn_timer: float = 0.0
var _pending: Array[Dictionary] = []
var _volley_index: int = 0
var _rng := RandomNumberGenerator.new()
var _visual_root: Node2D
var _arrow_texture: Texture2D
var _burst_texture: Texture2D
var _hint_sent: bool = false

func setup(seed_value: int = 0) -> void:
    _rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec())
    _spawn_timer = volley_interval * 0.6

func get_pending_count() -> int:
    return _pending.size()

func get_volley_count() -> int:
    return _volley_index

func get_telegraph_positions() -> Array[Vector2]:
    var positions: Array[Vector2] = []
    for entry in _pending:
        positions.append(entry.get("position", Vector2.ZERO))
    return positions

func _ready() -> void:
    add_to_group("chapter_siege_barrage")
    _visual_root = Node2D.new()
    _visual_root.name = "SiegeVisuals"
    _visual_root.z_index = 40
    add_child(_visual_root)
    if ResourceLoader.exists(ARROW_TEXTURE_PATH):
        _arrow_texture = load(ARROW_TEXTURE_PATH)
    if ResourceLoader.exists(BURST_TEXTURE_PATH):
        _burst_texture = load(BURST_TEXTURE_PATH)

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    _advance_pending(delta)
    if _pending.size() >= max_pending:
        return
    _spawn_timer -= delta
    if _spawn_timer > 0.0:
        return
    _spawn_timer = volley_interval * _rng.randf_range(0.85, 1.15)
    _launch_volley(_pick_target())

func _pick_target() -> Vector2:
    var focus := _player_focus()
    if lead_target:
        focus += _average_player_velocity() * telegraph_time * 0.6
    var jitter := Vector2(
        _rng.randf_range(-volley_radius, volley_radius),
        _rng.randf_range(-volley_radius * 0.45, volley_radius * 0.45)
    )
    return _clamp_to_zone(focus + jitter)

func _clamp_to_zone(point: Vector2) -> Vector2:
    return Vector2(
        clampf(point.x, zone_min.x, zone_max.x),
        clampf(point.y, zone_min.y, zone_max.y)
    )

func _player_focus() -> Vector2:
    var local_player := BattleAuthority.find_local_player()
    if local_player != null and is_instance_valid(local_player):
        return local_player.global_position
    return (zone_min + zone_max) * 0.5

func _average_player_velocity() -> Vector2:
    var total := Vector2.ZERO
    var count := 0
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node) or not ("velocity" in player_node):
            continue
        total += player_node.velocity
        count += 1
    if count <= 0:
        return Vector2.ZERO
    return total / float(count)

func _launch_volley(target: Vector2) -> void:
    var index := _volley_index
    _volley_index += 1
    var marker := _create_telegraph(target)
    _pending.append({
        "index": index,
        "position": target,
        "timer": telegraph_time,
        "marker": marker,
    })
    volley_telegraphed.emit(index, target)
    if not _hint_sent:
        _hint_sent = true
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_volley", [index, target])

func _advance_pending(delta: float) -> void:
    if _pending.is_empty():
        return
    var landed: Array[Dictionary] = []
    for entry in _pending:
        entry["timer"] = float(entry.get("timer", 0.0)) - delta
        if float(entry["timer"]) <= 0.0:
            landed.append(entry)
    for entry in landed:
        _pending.erase(entry)
        _resolve_volley(entry)

func _resolve_volley(entry: Dictionary) -> void:
    var position_value: Vector2 = entry.get("position", Vector2.ZERO)
    var marker: Node = entry.get("marker", null)
    if marker != null and is_instance_valid(marker):
        marker.queue_free()
    _apply_volley_damage(position_value)
    _spawn_impact(position_value)
    volley_landed.emit(int(entry.get("index", 0)), position_value)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_impact", [position_value])

func _apply_volley_damage(position_value: Vector2) -> void:
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node) or int(player_node.get("current_health")) <= 0:
            continue
        if position_value.distance_to(player_node.global_position) > volley_radius:
            continue
        BattleAuthority.request_player_damage(
            int(player_node.get("network_owner_id")), player_damage, position_value
        )
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(enemy) or int(enemy.get("current_health")) <= 0:
            continue
        if position_value.distance_to(enemy.global_position) > volley_radius:
            continue
        BattleAuthority.request_enemy_damage(enemy, enemy_damage, position_value)

func _create_telegraph(position_value: Vector2) -> Node2D:
    if _visual_root == null:
        return null
    var marker := Node2D.new()
    marker.position = position_value
    marker.z_index = 41
    _visual_root.add_child(marker)

    var ring := Line2D.new()
    ring.width = 4.0
    ring.default_color = Color(1.0, 0.32, 0.24, 0.9)
    var points := PackedVector2Array()
    for step in 33:
        var angle := TAU * float(step) / 32.0
        points.append(Vector2(cos(angle), sin(angle) * 0.55) * volley_radius)
    ring.points = points
    marker.add_child(ring)

    var fill := Polygon2D.new()
    fill.color = Color(0.85, 0.16, 0.12, 0.16)
    var fill_points := PackedVector2Array()
    for step in 32:
        var angle := TAU * float(step) / 32.0
        fill_points.append(Vector2(cos(angle), sin(angle) * 0.55) * volley_radius)
    fill.polygon = fill_points
    marker.add_child(fill)

    var tween := marker.create_tween().set_loops()
    tween.tween_property(fill, "color:a", 0.34, telegraph_time * 0.5)
    tween.tween_property(fill, "color:a", 0.14, telegraph_time * 0.5)
    return marker

func _spawn_impact(position_value: Vector2) -> void:
    if _visual_root == null:
        return
    var impact := Node2D.new()
    impact.position = position_value
    impact.z_index = 42
    _visual_root.add_child(impact)
    if _arrow_texture != null:
        for arrow_index in arrows_per_volley:
            var arrow := Sprite2D.new()
            arrow.texture = _arrow_texture
            arrow.rotation = deg_to_rad(68.0)
            arrow.modulate = Color(1.0, 0.92, 0.82, 0.95)
            var spread := volley_radius * 0.8
            arrow.position = Vector2(
                _rng.randf_range(-spread, spread),
                _rng.randf_range(-spread * 0.4, spread * 0.4) - 220.0
            )
            var scale_factor := _rng.randf_range(0.5, 0.85)
            arrow.scale = Vector2(scale_factor, scale_factor)
            impact.add_child(arrow)
            var drop := arrow.create_tween()
            drop.tween_property(arrow, "position:y", arrow.position.y + 250.0, 0.16)
            drop.parallel().tween_property(arrow, "modulate:a", 0.0, 0.24)
    if _burst_texture != null:
        var burst := Sprite2D.new()
        burst.texture = _burst_texture
        burst.modulate = Color(1.0, 0.72, 0.42, 0.85)
        burst.scale = Vector2(0.6, 0.4)
        impact.add_child(burst)
        var burst_tween := burst.create_tween()
        burst_tween.tween_property(burst, "scale", Vector2(1.5, 0.9), 0.22)
        burst_tween.parallel().tween_property(burst, "modulate:a", 0.0, 0.26)
    var dust := Polygon2D.new()
    dust.color = Color(0.55, 0.44, 0.34, 0.35)
    var dust_points := PackedVector2Array()
    for step in 20:
        var angle := TAU * float(step) / 20.0
        dust_points.append(Vector2(cos(angle), sin(angle) * 0.4) * volley_radius * 0.9)
    dust.polygon = dust_points
    impact.add_child(dust)
    var dust_tween := dust.create_tween()
    dust_tween.tween_property(dust, "modulate:a", 0.0, 0.5)
    dust_tween.tween_callback(impact.queue_free)

@rpc("authority", "call_remote", "unreliable")
func _client_volley(index: int, position_value: Vector2) -> void:
    if BattleAuthority.is_authority:
        return
    var marker := _create_telegraph(position_value)
    _pending.append({
        "index": index,
        "position": position_value,
        "timer": telegraph_time,
        "marker": marker,
        "visual_only": true,
    })
    volley_telegraphed.emit(index, position_value)

@rpc("authority", "call_remote", "unreliable")
func _client_impact(position_value: Vector2) -> void:
    if BattleAuthority.is_authority:
        return
    _spawn_impact(position_value)
    volley_landed.emit(-1, position_value)
