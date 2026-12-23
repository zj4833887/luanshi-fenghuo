extends Node2D

## Hidden Bei Mang's cold front. Drifting frost patches slow anyone standing in
## them and chip health slowly; unlike poison they also freeze projectiles in
## place for a moment, which makes the ranged classes feel the weather.

signal frost_entered(zone_index: int)
signal frost_exited(zone_index: int)
signal local_frost_changed(zone_index: int)

@export var zone_radius: float = 190.0
@export var damage_interval: float = 1.2
@export var damage_per_tick: int = 8
@export var slow_ratio: float = 0.42
@export var slow_duration: float = 1.2
@export var drift_speed: float = 26.0
@export var drift_interval: float = 3.5
@export var projectile_drag: float = 0.45
@export var zone_count: int = 3
@export var zone_min: Vector2 = Vector2(520.0, 470.0)
@export var zone_max: Vector2 = Vector2(2620.0, 690.0)

var _zones: Array[Vector2] = []
var _zone_drift: Array[Vector2] = []
var _damage_timer: float = 0.0
var _drift_timer: float = 0.0
var _inside: Dictionary = {}
var _local_inside_zone: int = -1
var _visual_root: Node2D
var _rng := RandomNumberGenerator.new()

func setup(seed_value: int = 0) -> void:
    _rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec())
    _zones.clear()
    _zone_drift.clear()
    for index in zone_count:
        var base := Vector2(
            lerpf(zone_min.x, zone_max.x, float(index + 1) / float(zone_count + 1)),
            _rng.randf_range(zone_min.y, zone_max.y)
        )
        _zones.append(base)
        _zone_drift.append(Vector2.from_angle(_rng.randf_range(0.0, TAU)) * drift_speed)
    _rebuild_visuals()

func get_zones() -> Array[Vector2]:
    return _zones.duplicate()

func get_zone_count() -> int:
    return _zones.size()

func _ready() -> void:
    add_to_group("chapter_frost_field")
    _visual_root = Node2D.new()
    _visual_root.name = "FrostVisuals"
    add_child(_visual_root)
    _damage_timer = damage_interval
    _drift_timer = drift_interval
    _rebuild_visuals()

func _physics_process(delta: float) -> void:
    if _zones.is_empty():
        return
    _update_occupancy()
    _apply_to_projectiles()
    if not BattleAuthority.is_authority:
        return
    _drift_timer -= delta
    if _drift_timer <= 0.0:
        _drift_timer = drift_interval
        _drift_zones(delta)
    _damage_timer -= delta
    if _damage_timer > 0.0:
        return
    _damage_timer = damage_interval
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node) or int(player_node.get("current_health")) <= 0:
            continue
        if _zone_index_at(player_node.global_position) < 0:
            continue
        BattleAuthority.request_player_damage(
            int(player_node.get("network_owner_id")), damage_per_tick, player_node.global_position
        )
        _apply_slow_to_player(player_node)

func _drift_zones(delta: float) -> void:
    for index in _zones.size():
        var direction: Vector2 = _zone_drift[index]
        if direction.length_squared() <= 0.001:
            direction = Vector2.from_angle(_rng.randf_range(0.0, TAU)) * drift_speed
        var next_position: Vector2 = _zones[index] + direction * delta
        if next_position.x < zone_min.x or next_position.x > zone_max.x:
            direction.x = -direction.x
            next_position.x = clampf(next_position.x, zone_min.x, zone_max.x)
        if next_position.y < zone_min.y or next_position.y > zone_max.y:
            direction.y = -direction.y
            next_position.y = clampf(next_position.y, zone_min.y, zone_max.y)
        _zones[index] = next_position
        _zone_drift[index] = direction
    _sync_visual_positions()
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_zone_state", [get_zones()])

func _apply_to_projectiles() -> void:
    if projectile_drag <= 0.0:
        return
    for projectile in get_tree().get_nodes_in_group("projectiles"):
        if projectile == null or not is_instance_valid(projectile):
            continue
        if _zone_index_at(projectile.global_position) < 0:
            continue
        if not ("speed" in projectile):
            continue
        var speed_value := float(projectile.get("speed"))
        if speed_value <= 0.0:
            continue
        projectile.set("speed", maxf(speed_value * (1.0 - projectile_drag * 0.25), 20.0))

func _update_occupancy() -> void:
    var seen: Dictionary = {}
    var local_player := BattleAuthority.find_local_player()
    var local_zone := -1
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node):
            continue
        var owner_id := int(player_node.get("network_owner_id"))
        var zone_index := _zone_index_at(player_node.global_position)
        if player_node == local_player:
            local_zone = zone_index
        if zone_index >= 0:
            seen[owner_id] = zone_index
        var previous := int(_inside.get(owner_id, -1))
        if zone_index != previous:
            if previous >= 0:
                frost_exited.emit(previous)
            if zone_index >= 0:
                frost_entered.emit(zone_index)
    for owner_id in _inside.keys():
        if not seen.has(owner_id):
            frost_exited.emit(int(_inside[owner_id]))
    _inside = seen
    if local_zone != _local_inside_zone:
        _local_inside_zone = local_zone
        local_frost_changed.emit(local_zone)

func _apply_slow_to_player(player_node: Node) -> void:
    if not is_instance_valid(player_node):
        return
    var owner_id := int(player_node.get("network_owner_id"))
    if NetworkManager.is_network_active() and multiplayer.is_server() \
            and owner_id != multiplayer.get_unique_id():
        _client_apply_slow.rpc_id(owner_id, slow_ratio, slow_duration)
        return
    _apply_slow_local(player_node)

func _apply_slow_local(player_node: Node) -> void:
    if not is_instance_valid(player_node) or not ("move_speed" in player_node):
        return
    var base_speed := float(player_node.get_meta("frost_base_speed", player_node.move_speed))
    if not player_node.has_meta("frost_base_speed"):
        player_node.set_meta("frost_base_speed", base_speed)
    var until_ms := Time.get_ticks_msec() + int(maxf(slow_duration, 0.0) * 1000.0)
    player_node.set_meta("frost_slow_until", until_ms)
    player_node.move_speed = base_speed * (1.0 - clampf(slow_ratio, 0.0, 0.8))
    await get_tree().create_timer(slow_duration).timeout
    if not is_instance_valid(player_node):
        return
    if int(player_node.get_meta("frost_slow_until", 0)) > Time.get_ticks_msec():
        return
    player_node.move_speed = float(player_node.get_meta("frost_base_speed"))
    player_node.remove_meta("frost_base_speed")
    player_node.remove_meta("frost_slow_until")

@rpc("authority", "call_remote", "reliable")
func _client_apply_slow(ratio: float, duration: float) -> void:
    var local_player := BattleAuthority.find_local_player()
    if local_player == null:
        return
    var previous_ratio := slow_ratio
    var previous_duration := slow_duration
    slow_ratio = ratio
    slow_duration = duration
    _apply_slow_local(local_player)
    slow_ratio = previous_ratio
    slow_duration = previous_duration

@rpc("authority", "call_remote", "unreliable")
func _client_zone_state(zones: Array) -> void:
    if BattleAuthority.is_authority:
        return
    _zones.clear()
    for zone_position in zones:
        if zone_position is Vector2:
            _zones.append(zone_position)
    _sync_visual_positions()

func _zone_index_at(world_position: Vector2) -> int:
    for index in _zones.size():
        if _zones[index].distance_to(world_position) <= zone_radius:
            return index
    return -1

func _rebuild_visuals() -> void:
    if _visual_root == null:
        return
    for child in _visual_root.get_children():
        child.queue_free()
    for index in _zones.size():
        var patch := Node2D.new()
        patch.name = "Frost%d" % index
        patch.position = _zones[index]
        _visual_root.add_child(patch)
        var disc := Polygon2D.new()
        disc.color = Color(0.62, 0.82, 1.0, 0.13)
        var points := PackedVector2Array()
        for step in 28:
            var angle := TAU * float(step) / 28.0
            points.append(Vector2(cos(angle), sin(angle) * 0.5) * zone_radius)
        disc.polygon = points
        patch.add_child(disc)
        var ring := Line2D.new()
        ring.width = 2.5
        ring.default_color = Color(0.78, 0.92, 1.0, 0.42)
        var ring_points := PackedVector2Array()
        for step in 29:
            var angle := TAU * float(step) / 28.0
            ring_points.append(Vector2(cos(angle), sin(angle) * 0.5) * zone_radius)
        ring.points = ring_points
        patch.add_child(ring)
        var tween := patch.create_tween().set_loops()
        tween.tween_property(disc, "color:a", 0.22, 1.4)
        tween.tween_property(disc, "color:a", 0.1, 1.6)

func _sync_visual_positions() -> void:
    if _visual_root == null:
        return
    var children := _visual_root.get_children()
    for index in mini(children.size(), _zones.size()):
        var child := children[index] as Node2D
        if child != null:
            child.position = _zones[index]
