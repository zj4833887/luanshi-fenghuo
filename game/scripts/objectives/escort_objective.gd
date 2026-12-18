extends Node2D
const Localization := preload("res://game/scripts/meta/localization.gd")

signal escort_completed
signal escort_failed

@export var path_start: Vector2 = Vector2(640, 620)
@export var path_end: Vector2 = Vector2(2640, 620)
@export var move_speed: float = 55.0
@export var advance_radius: float = 170.0
@export var max_health: int = 300
@export var enemy_pressure_radius: float = 150.0
@export var enemy_damage_per_second: float = 10.0

var health: int = 300
var path_progress: float = 0.0
var completed: bool = false
var failed: bool = false
var player_near: bool = false

var _damage_accumulator: float = 0.0
var _label: Label

func _ready() -> void:
    health = max_health
    add_to_group("escort_objectives")
    _create_label()
    _apply_position()
    queue_redraw()

func setup(start_position: Vector2, end_position: Vector2) -> void:
    path_start = start_position
    path_end = end_position
    path_progress = 0.0
    health = max_health
    completed = false
    failed = false
    _damage_accumulator = 0.0
    _apply_position()
    _refresh_label()
    queue_redraw()

func _physics_process(delta: float) -> void:
    if completed or failed:
        return
    if not BattleAuthority.is_authority:
        return

    player_near = _has_nearby_player()
    if player_near:
        var path_length := maxf(path_start.distance_to(path_end), 1.0)
        path_progress = minf(path_progress + (move_speed / path_length) * delta, 1.0)

    _apply_enemy_pressure(delta)
    _apply_position()
    _refresh_label()
    queue_redraw()

    if health <= 0:
        _fail()
        return
    if path_progress >= 1.0:
        _complete()

func _has_nearby_player() -> bool:
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node):
            continue
        var health_value = player_node.get("current_health")
        if health_value != null and int(health_value) <= 0:
            continue
        if player_node.global_position.distance_to(global_position) <= advance_radius:
            return true
    return false

func _apply_enemy_pressure(delta: float) -> void:
    var pressure := 0.0
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(enemy):
            continue
        if enemy.global_position.distance_to(global_position) <= enemy_pressure_radius:
            pressure += enemy_damage_per_second * delta
    if pressure <= 0.0:
        return
    _damage_accumulator += pressure
    if _damage_accumulator < 1.0:
        return
    var damage := int(_damage_accumulator)
    _damage_accumulator -= float(damage)
    health = maxi(health - damage, 0)

func _apply_position() -> void:
    global_position = path_start.lerp(path_end, path_progress)

func _complete() -> void:
    if completed or failed:
        return
    completed = true
    path_progress = 1.0
    _apply_position()
    _refresh_label()
    queue_redraw()
    escort_completed.emit()

func _fail() -> void:
    if completed or failed:
        return
    failed = true
    health = 0
    _refresh_label()
    queue_redraw()
    escort_failed.emit()

func take_damage(amount: int, source_position: Vector2 = global_position) -> void:
    if completed or failed or amount <= 0:
        return
    if BattleAuthority.is_authority:
        _apply_damage(amount)
    elif NetworkManager.is_network_active() and multiplayer.has_multiplayer_peer():
        _request_damage.rpc_id(NetworkManager.host_peer_id(), amount, source_position)

@rpc("any_peer", "call_remote", "reliable")
func _request_damage(amount: int, _source_position: Vector2) -> void:
    if not multiplayer.is_server():
        return
    if multiplayer.get_remote_sender_id() == 0:
        return
    _apply_damage(clampi(amount, 0, 200))

func _apply_damage(amount: int) -> void:
    health = maxi(health - amount, 0)
    _refresh_label()
    queue_redraw()
    if health <= 0:
        _fail()

func get_progress_text() -> String:
    if completed:
        return Localization.t("obj.escort_done")
    if failed:
        return Localization.t("obj.escort_failed")
    var percent := int(round(path_progress * 100.0))
    var state := Localization.t("obj.escort_move") if player_near else Localization.t("obj.escort_wait")
    return Localization.format("obj.escort_progress", {
        "percent": percent, "hp": health, "max": max_health, "state": state
    })

func get_sync_state() -> Dictionary:
    return {
        "progress": path_progress,
        "health": health,
        "player_near": player_near,
        "completed": completed,
        "failed": failed,
    }

func apply_remote_state(state: Dictionary) -> void:
    if completed or failed:
        return
    path_progress = clampf(float(state.get("progress", path_progress)), 0.0, 1.0)
    health = clampi(int(state.get("health", health)), 0, max_health)
    player_near = bool(state.get("player_near", player_near))
    _apply_position()
    _refresh_label()
    queue_redraw()

func apply_remote_complete() -> void:
    if completed or failed:
        return
    completed = true
    path_progress = 1.0
    _apply_position()
    _refresh_label()
    queue_redraw()

func apply_remote_fail() -> void:
    if completed or failed:
        return
    failed = true
    health = 0
    _refresh_label()
    queue_redraw()

func _create_label() -> void:
    _label = Label.new()
    _label.position = Vector2(-130, -118)
    _label.size = Vector2(260, 28)
    _label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _label.add_theme_font_size_override("font_size", 16)
    _label.add_theme_constant_override("outline_size", 4)
    _label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04))
    add_child(_label)
    _refresh_label()

func _refresh_label() -> void:
    if _label == null:
        return
    _label.text = get_progress_text()

func _draw() -> void:
    draw_circle(Vector2(0, 8), 48.0, Color(0.0, 0.0, 0.0, 0.28))
    draw_rect(Rect2(-44, -40, 88, 34), Color(0.31, 0.22, 0.13, 1.0))
    draw_rect(Rect2(-44, -40, 88, 6), Color(0.48, 0.34, 0.18, 1.0))
    draw_circle(Vector2(-28, 2), 13.0, Color(0.12, 0.10, 0.08, 1.0))
    draw_circle(Vector2(28, 2), 13.0, Color(0.12, 0.10, 0.08, 1.0))
    draw_circle(Vector2(-28, 2), 6.0, Color(0.55, 0.42, 0.22, 1.0))
    draw_circle(Vector2(28, 2), 6.0, Color(0.55, 0.42, 0.22, 1.0))
    draw_rect(Rect2(-6, -92, 4, 54), Color(0.20, 0.18, 0.15, 1.0))
    draw_colored_polygon(
        PackedVector2Array([
            Vector2(-2, -88), Vector2(42, -80), Vector2(22, -66),
            Vector2(42, -52), Vector2(-2, -58),
        ]),
        Color(0.75, 0.22, 0.22, 1.0)
    )
    if max_health > 0:
        var ratio := clampf(float(health) / float(max_health), 0.0, 1.0)
        draw_rect(Rect2(-44, -58, 88, 6), Color(0.0, 0.0, 0.0, 0.55))
        draw_rect(Rect2(-44, -58, 88.0 * ratio, 6), Color(0.75, 0.22, 0.22, 1.0))
