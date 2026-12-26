extends Node2D
const Localization := preload("res://game/scripts/meta/localization.gd")

signal charge_completed

const INTERACT_RADIUS := 110.0
const CHARGE_DURATION := 18.0

var progress: float = 0.0
var is_active: bool = false
var is_completed: bool = false
var _sync_timer: float = 0.0

@onready var ring: Polygon2D = $Ring
@onready var ring_outline: Line2D = $RingOutline
@onready var banner: Polygon2D = $Banner
@onready var label: Label = $Label

func _ready() -> void:
    _refresh_visual()

func _physics_process(delta: float) -> void:
    if is_completed or not BattleAuthority.is_authority:
        return
    var occupied := false
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.global_position.distance_to(global_position) <= INTERACT_RADIUS:
            occupied = true
            break
    if not occupied:
        is_active = false
        _refresh_visual()
        return
    is_active = true
    progress = minf(progress + delta, CHARGE_DURATION)
    _refresh_visual()
    _sync_timer -= delta
    if _sync_timer <= 0.0:
        _sync_timer = 0.2
        _broadcast_progress()
    if progress >= CHARGE_DURATION:
        _finish_charge()

func _finish_charge() -> void:
    if is_completed:
        return
    is_completed = true
    progress = CHARGE_DURATION
    _refresh_visual()
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_completed")
    charge_completed.emit()

func _broadcast_progress() -> void:
    if not NetworkManager.is_network_active() or not multiplayer.is_server():
        return
    NetworkManager.broadcast_to_ready(self, "_client_progress", [progress, is_active])

@rpc("authority", "call_remote", "unreliable")
func _client_progress(value: float, active: bool) -> void:
    if is_completed:
        return
    progress = value
    is_active = active
    _refresh_visual()

@rpc("authority", "call_remote", "reliable")
func _client_completed() -> void:
    if is_completed:
        return
    is_completed = true
    progress = CHARGE_DURATION
    is_active = false
    _refresh_visual()
    charge_completed.emit()

func _refresh_visual() -> void:
    if ring == null or banner == null or label == null:
        return
    var ratio := clampf(progress / CHARGE_DURATION, 0.0, 1.0)
    if is_completed:
        ring.color = Color(0.83, 0.63, 0.09, 0.6)
        ring_outline.default_color = Color(0.98, 0.84, 0.36, 0.95)
        banner.color = Color(0.75, 0.22, 0.22, 1.0)
        label.text = Localization.t("obj.point_done")
    elif is_active:
        ring.color = Color(0.83, 0.63, 0.09, 0.24 + 0.35 * ratio)
        ring_outline.default_color = Color(0.98, 0.84, 0.36, 0.85 + 0.15 * ratio)
        banner.color = Color(0.75, 0.22, 0.22, 0.55 + 0.45 * ratio)
        label.text = Localization.format("obj.point_charge", {"percent": "%.0f" % (ratio * 100.0)})
    else:
        ring.color = Color(0.83, 0.63, 0.09, 0.32)
        ring_outline.default_color = Color(0.95, 0.76, 0.26, 0.85)
        banner.color = Color(0.55, 0.28, 0.22, 0.8)
        label.text = Localization.t("obj.point_approach")
