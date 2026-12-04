extends Node2D

signal fire_ignited(index: int, position: Vector2)
signal fire_damage_tick(index: int)

const FIRE_TEXTURE_PATH := "res://assets/vfx/bigburst_01.png"

@export var spread_radius: float = 210.0
@export var spread_interval: float = 2.8
@export var max_fires: int = 9
@export var ignite_radius: float = 120.0
@export var fire_radius: float = 96.0
@export var damage_interval: float = 1.0
@export var player_damage: int = 18
@export var enemy_damage: int = 14
@export var min_ignite_distance: float = 150.0

var _sources: Array[Vector2] = []
var _active: Array[Vector2] = []
var _visuals: Array[Node2D] = []
var _spread_timer: float = 0.0
var _damage_timer: float = 0.0
var _rng := RandomNumberGenerator.new()
var _visual_root: Node2D
var _fire_texture: Texture2D

func setup(sources: Array, seed_value: int = 0) -> void:
    _sources.clear()
    for source in sources:
        if source is Vector2:
            _sources.append(source)
    _rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec())
    _spread_timer = spread_interval

func start_fire(position_value: Vector2) -> int:
    if _active.size() >= max_fires:
        return -1
    _active.append(position_value)
    _create_fire_visual(position_value)
    var index := _active.size() - 1
    fire_ignited.emit(index, position_value)
    if BattleAuthority.is_authority and NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_ignite_fire", [index, position_value])
    return index

func ignite_at(position_value: Vector2) -> int:
    if not BattleAuthority.is_authority:
        return -1
    if _active.size() >= max_fires:
        return -1
    for existing in _active:
        if existing.distance_to(position_value) < min_ignite_distance:
            return -1
    return start_fire(position_value)

func get_active_fires() -> Array[Vector2]:
    return _active.duplicate()

func get_spread_count() -> int:
    return _active.size()

func _ready() -> void:
    add_to_group("chapter_fire_spread")
    _visual_root = Node2D.new()
    _visual_root.name = "FireVisuals"
    add_child(_visual_root)
    if ResourceLoader.exists(FIRE_TEXTURE_PATH):
        _fire_texture = load(FIRE_TEXTURE_PATH)

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    if _active.is_empty():
        _try_ignite_from_source()
        return
    _spread_timer -= delta
    if _spread_timer <= 0.0:
        _spread_timer = spread_interval
        _spread_to_nearby()
    _damage_timer -= delta
    if _damage_timer <= 0.0:
        _damage_timer = damage_interval
        _apply_area_damage()

func _try_ignite_from_source() -> void:
    if _sources.is_empty():
        return
    var index := _rng.randi_range(0, _sources.size() - 1)
    start_fire(_sources[index])

func _spread_to_nearby() -> void:
    if _active.size() >= max_fires:
        return
    var origin := _active[_rng.randi_range(0, _active.size() - 1)]
    for attempt in 6:
        var angle := _rng.randf_range(0.0, TAU)
        var distance := _rng.randf_range(min_ignite_distance, spread_radius)
        var candidate := origin + Vector2(cos(angle), sin(angle)) * distance
        candidate.y = clampf(candidate.y, 470.0, 660.0)
        var too_close := false
        for existing in _active:
            if existing.distance_to(candidate) < min_ignite_distance:
                too_close = true
                break
        if too_close:
            continue
        start_fire(candidate)
        return

func _apply_area_damage() -> void:
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node) or int(player_node.get("current_health")) <= 0:
            continue
        if _is_in_any_fire(player_node.global_position):
            BattleAuthority.request_player_damage(
                int(player_node.network_owner_id), player_damage, player_node.global_position
            )
            fire_damage_tick.emit(-1)
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(enemy):
            continue
        if _is_in_any_fire(enemy.global_position):
            BattleAuthority.request_enemy_damage(enemy, enemy_damage, enemy.global_position)
            fire_damage_tick.emit(-1)

func _is_in_any_fire(world_position: Vector2) -> bool:
    for fire_position in _active:
        if fire_position.distance_to(world_position) <= fire_radius:
            return true
    return false

func _create_fire_visual(world_position: Vector2) -> void:
    if _visual_root == null:
        return
    var visual := Node2D.new()
    visual.position = world_position
    _visual_root.add_child(visual)
    if _fire_texture != null:
        var sprite := Sprite2D.new()
        sprite.texture = _fire_texture
        sprite.modulate = Color(1.0, 0.55, 0.2, 0.86)
        var target_height := 150.0
        var factor := target_height / maxf(float(_fire_texture.get_height()), 1.0)
        sprite.scale = Vector2(factor, factor)
        sprite.offset = Vector2(0.0, -target_height * 0.5)
        visual.add_child(sprite)
    var glow := Polygon2D.new()
    glow.color = Color(0.95, 0.36, 0.08, 0.22)
    var points := PackedVector2Array()
    for index in 12:
        var angle := TAU * float(index) / 12.0
        points.append(Vector2(cos(angle), sin(angle)) * fire_radius)
    glow.polygon = points
    visual.add_child(glow)
    _visuals.append(visual)
    _animate_fire_visual(visual)

func _animate_fire_visual(visual: Node2D) -> void:
    var tween := visual.create_tween().set_loops()
    tween.tween_property(visual, "modulate:a", 0.62, 0.45)
    tween.tween_property(visual, "modulate:a", 1.0, 0.55)
    var wobble := visual.create_tween().set_loops()
    wobble.tween_property(visual, "scale", Vector2(1.06, 0.96), 0.32)
    wobble.tween_property(visual, "scale", Vector2(0.97, 1.04), 0.38)

@rpc("authority", "call_remote", "reliable")
func _client_ignite_fire(_index: int, position_value: Vector2) -> void:
    if BattleAuthority.is_authority:
        return
    start_fire(position_value)
