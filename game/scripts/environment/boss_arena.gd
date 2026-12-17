extends Node2D

## Boss-specific arena pressure. Every boss owns one readable hazard pattern so
## the finale is no longer just the regular lane with a larger health bar.
## Damage is resolved only on the host through BattleAuthority; clients receive
## spawn/resolve events and play the same telegraphs without simulating hits.

signal hazard_resolved(index: int, position: Vector2)

const CIRCLE_Y_SCALE := 0.58
const ARENA_MIN := Vector2(360.0, 500.0)
const ARENA_MAX := Vector2(2600.0, 660.0)

const BOSS_PROFILES := {
    "zhangjiao": {
        "name": "天公符雷阵",
        "kind": "talisman_pillars",
        "interval": 5.4,
        "telegraph": 1.05,
        "damage": 16,
        "radius": 96.0,
        "color": Color(0.95, 0.78, 0.28, 0.9),
    },
    "lvbu": {
        "name": "飞将冲锋道",
        "kind": "charge_lane",
        "interval": 4.8,
        "telegraph": 0.95,
        "damage": 22,
        "half_width": 64.0,
        "color": Color(0.92, 0.32, 0.24, 0.9),
    },
    "yanliang_wenchou": {
        "name": "河北交叉火",
        "kind": "crossfire",
        "interval": 4.9,
        "telegraph": 1.0,
        "damage": 18,
        "half_width": 56.0,
        "color": Color(0.42, 0.72, 0.92, 0.9),
    },
    "yanliang": {
        "name": "河北交叉火",
        "kind": "crossfire",
        "interval": 5.0,
        "telegraph": 1.0,
        "damage": 16,
        "half_width": 54.0,
        "color": Color(0.42, 0.72, 0.92, 0.9),
    },
    "wenchou": {
        "name": "河北交叉火",
        "kind": "crossfire",
        "interval": 5.0,
        "telegraph": 1.0,
        "damage": 16,
        "half_width": 54.0,
        "color": Color(0.48, 0.62, 0.95, 0.9),
    },
    "zhouyu": {
        "name": "赤壁火海",
        "kind": "fire_tide",
        "interval": 5.2,
        "telegraph": 1.15,
        "damage": 19,
        "radius": 108.0,
        "color": Color(1.0, 0.44, 0.16, 0.92),
    },
    "simayi": {
        "name": "冢虎八门阵",
        "kind": "formation",
        "interval": 5.5,
        "telegraph": 1.05,
        "damage": 20,
        "radius": 94.0,
        "color": Color(0.62, 0.46, 0.95, 0.9),
    },
    "menghuo": {
        "name": "南蛮兽火",
        "kind": "beast_fire",
        "interval": 5.0,
        "telegraph": 1.0,
        "damage": 18,
        "radius": 96.0,
        "color": Color(0.95, 0.55, 0.18, 0.9),
    },
    "zhurong": {
        "name": "南蛮兽火",
        "kind": "beast_fire",
        "interval": 5.1,
        "telegraph": 1.0,
        "damage": 17,
        "radius": 92.0,
        "color": Color(0.98, 0.38, 0.24, 0.9),
    },
    "zuoci": {
        "name": "左慈镜花阵",
        "kind": "mirror_ring",
        "interval": 5.0,
        "telegraph": 1.0,
        "damage": 19,
        "radius": 106.0,
        "color": Color(0.72, 0.56, 1.0, 0.92),
    },
}

const CHAPTER_BOSS_PROFILES := {
    "chapter1": "zhangjiao",
    "chapter2": "lvbu",
    "chapter3": "yanliang_wenchou",
    "chapter4": "zhouyu",
    "chapter5": "simayi",
    "hidden_nazhong": "menghuo",
    "hidden_beimang": "zuoci",
}

var boss_id: String = ""
var chapter_id: String = ""
var profile: Dictionary = {}
var interval_scale: float = 1.0
var telegraph_scale: float = 1.0

var _spawn_timer: float = 0.0
var _pending: Array[Dictionary] = []
var _serial: int = 0
var _spawned_count: int = 0
var _rng := RandomNumberGenerator.new()
var _visual_root: Node2D

func setup(
    boss_id_value: String,
    chapter_id_value: String = "",
    seed_value: int = 0
) -> void:
    boss_id = boss_id_value
    chapter_id = chapter_id_value
    profile = _resolve_profile()
    _rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec())
    _pending.clear()
    _spawn_timer = maxf(float(profile.get("interval", 5.0)) * 0.45, 0.2)
    if is_inside_tree():
        _rebuild_floor_sigil()

func get_profile() -> Dictionary:
    return profile.duplicate()

func get_hazard_kind() -> String:
    return str(profile.get("kind", ""))

func get_active_hazard_count() -> int:
    return _pending.size()

func get_spawned_count() -> int:
    return _spawned_count

func get_active_hazards() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for entry in _pending:
        result.append({
            "id": int(entry.get("id", 0)),
            "kind": str(entry.get("kind", "")),
            "shape": str(entry.get("shape", "circle")),
            "position": entry.get("position", Vector2.ZERO),
            "radius": float(entry.get("radius", 0.0)),
            "half_width": float(entry.get("half_width", 0.0)),
            "length": float(entry.get("length", 0.0)),
            "timer": float(entry.get("timer", 0.0)),
        })
    return result

func force_spawn() -> int:
    if not BattleAuthority.is_authority:
        return 0
    return _spawn_cycle()

func stop_arena() -> void:
    set_physics_process(false)
    for entry in _pending:
        var marker: Node = entry.get("marker", null)
        if marker != null and is_instance_valid(marker):
            marker.queue_free()
    _pending.clear()

func _ready() -> void:
    add_to_group("boss_arena")
    _visual_root = Node2D.new()
    _visual_root.name = "ArenaVisuals"
    _visual_root.z_index = 36
    add_child(_visual_root)
    if profile.is_empty():
        profile = _resolve_profile()
    _rebuild_floor_sigil()

func _physics_process(delta: float) -> void:
    if profile.is_empty():
        return
    _advance_pending(delta)
    if not BattleAuthority.is_authority:
        return
    _spawn_timer -= delta
    if _spawn_timer > 0.0:
        return
    var base_interval := float(profile.get("interval", 5.0))
    _spawn_timer = maxf(base_interval * interval_scale * _rng.randf_range(0.9, 1.1), 0.35)
    _spawn_cycle()

func _resolve_profile() -> Dictionary:
    var resolved_id := boss_id
    if not BOSS_PROFILES.has(resolved_id):
        resolved_id = str(CHAPTER_BOSS_PROFILES.get(chapter_id, "zhangjiao"))
    if not BOSS_PROFILES.has(resolved_id):
        resolved_id = "zhangjiao"
    var copy: Dictionary = BOSS_PROFILES[resolved_id].duplicate()
    copy["boss_id"] = resolved_id
    return copy

func _spawn_cycle() -> int:
    if profile.is_empty():
        return 0
    var kind := get_hazard_kind()
    var color: Color = profile.get("color", Color(0.95, 0.5, 0.25, 0.9))
    var radius := float(profile.get("radius", 96.0))
    var half_width := float(profile.get("half_width", 56.0))
    var focus := _clamp_point(_focus_position())
    var spawned := 0
    match kind:
        "talisman_pillars":
            var offsets: Array[Vector2] = [
                Vector2.ZERO,
                Vector2(-150.0, -26.0),
                Vector2(150.0, 34.0),
            ]
            for offset in offsets:
                spawned += _spawn_entry(
                    "circle", _clamp_point(focus + offset), Vector2.ZERO,
                    0.0, 0.0, radius, Vector2.ZERO, color
                )
        "charge_lane":
            var direction := Vector2.RIGHT if _serial % 2 == 0 else Vector2.LEFT
            spawned += _spawn_entry(
                "lane", focus, direction, 2400.0, half_width, 0.0, Vector2.ZERO, color
            )
        "crossfire":
            spawned += _spawn_entry(
                "lane", focus, Vector2.RIGHT, 2400.0, half_width, 0.0, Vector2.ZERO, color
            )
            spawned += _spawn_entry(
                "lane", focus, Vector2.DOWN, 360.0, half_width * 0.86, 0.0,
                Vector2.ZERO, color.lightened(0.14)
            )
        "fire_tide":
            spawned += _spawn_entry(
                "circle", focus, Vector2.ZERO, 0.0, 0.0, radius, Vector2.ZERO, color
            )
            spawned += _spawn_entry(
                "circle", _clamp_point(focus + Vector2(-150.0, 0.0)), Vector2.ZERO,
                0.0, 0.0, radius * 0.86, Vector2(-55.0, 0.0), color
            )
            spawned += _spawn_entry(
                "circle", _clamp_point(focus + Vector2(150.0, 0.0)), Vector2.ZERO,
                0.0, 0.0, radius * 0.86, Vector2(55.0, 0.0), color
            )
        "formation":
            var sigils: Array[Vector2] = [
                Vector2.ZERO,
                Vector2(-140.0, -52.0),
                Vector2(140.0, -52.0),
                Vector2(-140.0, 52.0),
                Vector2(140.0, 52.0),
            ]
            for sigil in sigils:
                spawned += _spawn_entry(
                    "circle", _clamp_point(focus + sigil), Vector2.ZERO,
                    0.0, 0.0, radius, Vector2.ZERO, color
                )
        "mirror_ring":
            var mirrored_x := ARENA_MIN.x + ARENA_MAX.x - focus.x
            spawned += _spawn_entry(
                "circle", focus, Vector2.ZERO, 0.0, 0.0, radius, Vector2.ZERO, color
            )
            spawned += _spawn_entry(
                "circle", _clamp_point(Vector2(mirrored_x, focus.y)), Vector2.ZERO,
                0.0, 0.0, radius, Vector2.ZERO, color.darkened(0.12)
            )
        "beast_fire":
            var trail: Array[Vector2] = [
                Vector2.ZERO,
                Vector2(-150.0, 24.0),
                Vector2(-300.0, 42.0),
            ]
            for index in trail.size():
                var drift := Vector2(72.0, 0.0) if index > 0 else Vector2.ZERO
                spawned += _spawn_entry(
                    "circle", _clamp_point(focus + trail[index]), Vector2.ZERO,
                    0.0, 0.0, radius, drift, color
                )
        _:
            spawned += _spawn_entry(
                "circle", focus, Vector2.ZERO, 0.0, 0.0, radius, Vector2.ZERO, color
            )
    return spawned

func _spawn_entry(
    shape: String,
    position_value: Vector2,
    direction: Vector2,
    length_value: float,
    half_width_value: float,
    radius_value: float,
    drift: Vector2,
    color: Color
) -> int:
    _serial += 1
    _spawned_count += 1
    var telegraph := maxf(float(profile.get("telegraph", 1.0)) * telegraph_scale, 0.05)
    var entry := {
        "id": _serial,
        "kind": get_hazard_kind(),
        "shape": shape,
        "position": position_value,
        "direction": direction.normalized() if direction.length_squared() > 0.001 else Vector2.RIGHT,
        "length": length_value,
        "half_width": half_width_value,
        "radius": radius_value,
        "drift": drift,
        "telegraph": telegraph,
        "timer": telegraph,
        "damage": int(profile.get("damage", 18)),
        "color": color,
        "marker": null,
        "visual_only": false,
    }
    entry["marker"] = _create_marker(entry)
    _pending.append(entry)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_spawn_hazard", [_serialize_entry(entry)])
    return 1

func _serialize_entry(entry: Dictionary) -> Dictionary:
    return {
        "id": int(entry.get("id", 0)),
        "kind": str(entry.get("kind", "")),
        "shape": str(entry.get("shape", "circle")),
        "position": entry.get("position", Vector2.ZERO),
        "direction": entry.get("direction", Vector2.RIGHT),
        "length": float(entry.get("length", 0.0)),
        "half_width": float(entry.get("half_width", 0.0)),
        "radius": float(entry.get("radius", 0.0)),
        "drift": entry.get("drift", Vector2.ZERO),
        "telegraph": float(entry.get("telegraph", 1.0)),
        "timer": float(entry.get("timer", 1.0)),
        "damage": int(entry.get("damage", 0)),
        "color": entry.get("color", Color(0.95, 0.5, 0.25, 0.9)),
    }

func _advance_pending(delta: float) -> void:
    if _pending.is_empty():
        return
    var landed: Array[Dictionary] = []
    for entry in _pending:
        var drift: Vector2 = entry.get("drift", Vector2.ZERO)
        if drift.length_squared() > 0.001:
            var moved := _clamp_point(entry.get("position", Vector2.ZERO) + drift * delta)
            entry["position"] = moved
            var marker: Node = entry.get("marker", null)
            if marker != null and is_instance_valid(marker) and marker is Node2D:
                (marker as Node2D).position = moved
        entry["timer"] = float(entry.get("timer", 0.0)) - delta
        if float(entry["timer"]) <= 0.0:
            landed.append(entry)
    for entry in landed:
        _pending.erase(entry)
        _resolve_entry(entry)

func _resolve_entry(entry: Dictionary) -> void:
    var marker: Node = entry.get("marker", null)
    if marker != null and is_instance_valid(marker):
        marker.queue_free()
    _spawn_impact(entry)
    var position_value: Vector2 = entry.get("position", Vector2.ZERO)
    var hazard_id := int(entry.get("id", 0))
    if not bool(entry.get("visual_only", false)) and BattleAuthority.is_authority:
        _apply_hazard_damage(entry)
        if NetworkManager.is_network_active() and multiplayer.is_server():
            NetworkManager.broadcast_to_ready(self, "_client_resolve_hazard", [hazard_id])
    hazard_resolved.emit(hazard_id, position_value)

func _apply_hazard_damage(entry: Dictionary) -> void:
    var damage := int(entry.get("damage", 0))
    if damage <= 0:
        return
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node) or not (player_node is Node2D):
            continue
        if int(player_node.get("current_health")) <= 0:
            continue
        var player_position: Vector2 = (player_node as Node2D).global_position
        if not _contains(entry, player_position):
            continue
        BattleAuthority.request_player_damage(
            int(player_node.get("network_owner_id")), damage, player_position
        )

func _contains(entry: Dictionary, world_position: Vector2) -> bool:
    var shape := str(entry.get("shape", "circle"))
    if shape == "lane":
        var origin: Vector2 = entry.get("position", Vector2.ZERO)
        var direction: Vector2 = entry.get("direction", Vector2.RIGHT)
        var relative := world_position - origin
        var along := relative.dot(direction)
        var side := absf(relative.cross(direction))
        return absf(along) <= float(entry.get("length", 0.0)) * 0.5 \
            and side <= float(entry.get("half_width", 0.0))
    var center: Vector2 = entry.get("position", Vector2.ZERO)
    var delta := world_position - center
    var scaled := Vector2(delta.x, delta.y / CIRCLE_Y_SCALE)
    return scaled.length() <= float(entry.get("radius", 0.0))

func _focus_position() -> Vector2:
    var local_player := BattleAuthority.find_local_player()
    if local_player != null and is_instance_valid(local_player) and local_player is Node2D:
        return (local_player as Node2D).global_position
    for player_node in get_tree().get_nodes_in_group("players"):
        if is_instance_valid(player_node) and player_node is Node2D:
            return (player_node as Node2D).global_position
    return (ARENA_MIN + ARENA_MAX) * 0.5

func _clamp_point(point: Vector2) -> Vector2:
    return Vector2(
        clampf(point.x, ARENA_MIN.x, ARENA_MAX.x),
        clampf(point.y, ARENA_MIN.y, ARENA_MAX.y)
    )

func _create_marker(entry: Dictionary) -> Node2D:
    if _visual_root == null:
        return null
    var marker := Node2D.new()
    marker.position = entry.get("position", Vector2.ZERO)
    marker.z_index = 5
    _visual_root.add_child(marker)
    var color: Color = entry.get("color", Color(0.95, 0.5, 0.25, 0.9))
    var shape := str(entry.get("shape", "circle"))
    var telegraph := float(entry.get("telegraph", 1.0))
    if shape == "lane":
        var direction: Vector2 = entry.get("direction", Vector2.RIGHT)
        marker.rotation = direction.angle()
        var half_length := float(entry.get("length", 0.0)) * 0.5
        var half_width := float(entry.get("half_width", 0.0))
        var corners := PackedVector2Array([
            Vector2(-half_length, -half_width),
            Vector2(half_length, -half_width),
            Vector2(half_length, half_width),
            Vector2(-half_length, half_width),
        ])
        var fill := Polygon2D.new()
        fill.color = Color(color.r, color.g, color.b, 0.16)
        fill.polygon = corners
        marker.add_child(fill)
        var outline := Line2D.new()
        outline.width = 3.5
        outline.default_color = Color(color.r, color.g, color.b, 0.88)
        var outline_points := PackedVector2Array(corners)
        outline_points.append(corners[0])
        outline.points = outline_points
        marker.add_child(outline)
        var tween := marker.create_tween().set_loops()
        tween.tween_property(fill, "color:a", 0.34, maxf(telegraph * 0.5, 0.05))
        tween.tween_property(fill, "color:a", 0.12, maxf(telegraph * 0.5, 0.05))
        return marker

    var radius := float(entry.get("radius", 96.0))
    var fill_points := _ellipse_points(radius, 32)
    var fill := Polygon2D.new()
    fill.color = Color(color.r, color.g, color.b, 0.17)
    fill.polygon = fill_points
    marker.add_child(fill)
    var ring := Line2D.new()
    ring.width = 3.0
    ring.default_color = Color(color.r, color.g, color.b, 0.9)
    var ring_points := PackedVector2Array(fill_points)
    ring_points.append(fill_points[0])
    ring.points = ring_points
    marker.add_child(ring)
    var tween := marker.create_tween().set_loops()
    tween.tween_property(fill, "color:a", 0.36, maxf(telegraph * 0.5, 0.05))
    tween.tween_property(fill, "color:a", 0.12, maxf(telegraph * 0.5, 0.05))
    return marker

func _ellipse_points(radius: float, steps: int) -> PackedVector2Array:
    var points := PackedVector2Array()
    for step in steps:
        var angle := TAU * float(step) / float(steps)
        points.append(Vector2(cos(angle) * radius, sin(angle) * radius * CIRCLE_Y_SCALE))
    return points

func _spawn_impact(entry: Dictionary) -> void:
    if _visual_root == null:
        return
    var impact := Node2D.new()
    impact.position = entry.get("position", Vector2.ZERO)
    impact.z_index = 8
    _visual_root.add_child(impact)
    var color: Color = entry.get("color", Color(0.95, 0.5, 0.25, 0.9))
    var shape := str(entry.get("shape", "circle"))
    if shape == "lane":
        var direction: Vector2 = entry.get("direction", Vector2.RIGHT)
        impact.rotation = direction.angle()
        var half_length := float(entry.get("length", 0.0)) * 0.5
        var half_width := float(entry.get("half_width", 0.0))
        var flash := Polygon2D.new()
        flash.color = Color(color.r, color.g, color.b, 0.42)
        flash.polygon = PackedVector2Array([
            Vector2(-half_length, -half_width),
            Vector2(half_length, -half_width),
            Vector2(half_length, half_width),
            Vector2(-half_length, half_width),
        ])
        impact.add_child(flash)
        var tween := flash.create_tween()
        tween.tween_property(flash, "color:a", 0.0, 0.28)
        tween.tween_callback(impact.queue_free)
        return
    var radius := float(entry.get("radius", 96.0))
    var flash := Polygon2D.new()
    flash.color = Color(color.r, color.g, color.b, 0.42)
    flash.polygon = _ellipse_points(radius, 24)
    impact.add_child(flash)
    var tween := flash.create_tween()
    tween.tween_property(flash, "scale", Vector2(1.16, 1.16), 0.22)
    tween.parallel().tween_property(flash, "color:a", 0.0, 0.28)
    tween.tween_callback(impact.queue_free)

func _rebuild_floor_sigil() -> void:
    if _visual_root == null:
        return
    var existing := _visual_root.get_node_or_null("FloorSigil")
    if existing != null:
        existing.queue_free()
    var sigil := Node2D.new()
    sigil.name = "FloorSigil"
    sigil.position = (ARENA_MIN + ARENA_MAX) * 0.5
    sigil.z_index = -30
    _visual_root.add_child(sigil)
    var color: Color = profile.get("color", Color(0.95, 0.5, 0.25, 0.9))
    for ring_index in 2:
        var radius := 430.0 - float(ring_index) * 110.0
        var ring := Line2D.new()
        ring.width = 2.0
        ring.default_color = Color(color.r, color.g, color.b, 0.12)
        var points := PackedVector2Array()
        for step in 49:
            var angle := TAU * float(step) / 48.0
            points.append(Vector2(cos(angle) * radius, sin(angle) * radius * 0.36))
        ring.points = points
        sigil.add_child(ring)
    var pulse := sigil.create_tween().set_loops()
    pulse.tween_property(sigil, "modulate:a", 0.55, 1.8)
    pulse.tween_property(sigil, "modulate:a", 1.0, 2.1)

@rpc("authority", "call_remote", "reliable")
func _client_spawn_hazard(payload: Dictionary) -> void:
    if BattleAuthority.is_authority:
        return
    var entry := payload.duplicate()
    entry["marker"] = null
    entry["visual_only"] = true
    entry["marker"] = _create_marker(entry)
    _pending.append(entry)

@rpc("authority", "call_remote", "reliable")
func _client_resolve_hazard(hazard_id: int) -> void:
    if BattleAuthority.is_authority:
        return
    for entry in _pending:
        if int(entry.get("id", 0)) != hazard_id:
            continue
        _pending.erase(entry)
        var marker: Node = entry.get("marker", null)
        if marker != null and is_instance_valid(marker):
            marker.queue_free()
        _spawn_impact(entry)
        hazard_resolved.emit(hazard_id, entry.get("position", Vector2.ZERO))
        return
