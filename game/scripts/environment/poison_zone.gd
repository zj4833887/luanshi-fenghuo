extends Node2D

signal zone_entered(zone_index: int)
signal zone_exited(zone_index: int)
signal local_zone_entered(zone_index: int)
signal local_zone_exited(zone_index: int)
signal local_zone_changed(zone_index: int)

@export var zone_radius: float = 220.0
@export var damage_interval: float = 1.0
@export var damage_per_tick: int = 14
@export var slow_ratio: float = 0.35
@export var slow_duration: float = 1.4

var _zones: Array[Vector2] = []
var _damage_timer: float = 0.0
var _inside: Dictionary = {}
var _visual_root: Node2D
var _local_inside_zone: int = -1

func setup(zone_positions: Array) -> void:
    _zones.clear()
    for zone_position in zone_positions:
        if zone_position is Vector2:
            _zones.append(zone_position)
    _rebuild_visuals()

func get_zones() -> Array[Vector2]:
    return _zones.duplicate()

func _ready() -> void:
    add_to_group("chapter_poison_zone")
    _visual_root = Node2D.new()
    _visual_root.name = "PoisonVisuals"
    add_child(_visual_root)
    _damage_timer = damage_interval
    _rebuild_visuals()

func _physics_process(delta: float) -> void:
    if _zones.is_empty():
        return
    _update_occupancy()
    if not BattleAuthority.is_authority:
        return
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
            int(player_node.network_owner_id), damage_per_tick, player_node.global_position
        )
        _apply_slow_to_player(player_node)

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
                zone_exited.emit(previous)
            if zone_index >= 0:
                zone_entered.emit(zone_index)
    for owner_id in _inside.keys():
        if not seen.has(owner_id):
            zone_exited.emit(int(_inside[owner_id]))
    _inside = seen
    if local_zone != _local_inside_zone:
        if _local_inside_zone >= 0:
            local_zone_exited.emit(_local_inside_zone)
        if local_zone >= 0:
            local_zone_entered.emit(local_zone)
        _local_inside_zone = local_zone
        local_zone_changed.emit(local_zone)
    if local_zone < 0:
        _restore_slow_if_expired()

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
    var base_speed := float(player_node.get_meta("poison_base_speed", player_node.move_speed))
    if not player_node.has_meta("poison_base_speed"):
        player_node.set_meta("poison_base_speed", base_speed)
    var until_ms := Time.get_ticks_msec() + int(maxf(slow_duration, 0.0) * 1000.0)
    player_node.set_meta("poison_slow_until", until_ms)
    player_node.move_speed = base_speed * (1.0 - clampf(slow_ratio, 0.0, 0.8))
    await get_tree().create_timer(slow_duration).timeout
    if not is_instance_valid(player_node):
        return
    if int(player_node.get_meta("poison_slow_until", 0)) > Time.get_ticks_msec():
        return
    player_node.move_speed = base_speed
    player_node.remove_meta("poison_base_speed")
    player_node.remove_meta("poison_slow_until")

func _restore_slow_if_expired() -> void:
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node) or not player_node.has_meta("poison_base_speed"):
            continue
        if int(player_node.get_meta("poison_slow_until", 0)) > Time.get_ticks_msec():
            continue
        player_node.move_speed = float(player_node.get_meta("poison_base_speed"))
        player_node.remove_meta("poison_base_speed")
        player_node.remove_meta("poison_slow_until")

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
    for zone_position in _zones:
        var zone_visual := Node2D.new()
        zone_visual.position = zone_position
        _visual_root.add_child(zone_visual)
        var haze := Polygon2D.new()
        haze.color = Color(0.33, 0.62, 0.22, 0.18)
        var points := PackedVector2Array()
        for index in 24:
            var angle := TAU * float(index) / 24.0
            points.append(Vector2(cos(angle), sin(angle)) * zone_radius)
        haze.polygon = points
        zone_visual.add_child(haze)
        var inner := Polygon2D.new()
        inner.color = Color(0.48, 0.76, 0.28, 0.12)
        var inner_points := PackedVector2Array()
        for index in 18:
            var angle := TAU * float(index) / 18.0
            inner_points.append(Vector2(cos(angle), sin(angle)) * zone_radius * 0.62)
        inner.polygon = inner_points
        zone_visual.add_child(inner)
        var tween := zone_visual.create_tween().set_loops()
        tween.tween_property(haze, "modulate:a", 0.55, 1.4)
        tween.tween_property(haze, "modulate:a", 1.0, 1.8)
