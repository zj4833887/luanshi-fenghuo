extends StaticBody2D
const Localization := preload("res://game/scripts/meta/localization.gd")

signal granary_completed
signal granary_failed

@export var max_durability: float = 1000.0
@export var time_limit: float = 75.0
@export var burn_per_damage: float = 1.0
@export var burn_dps: float = 12.0
@export var burn_after_hit_duration: float = 3.0

var burn_progress: float = 0.0
var time_left: float = 75.0
var completed: bool = false
var failed: bool = false

var _burn_time: float = 0.0
var _label: Label

func _ready() -> void:
    time_left = time_limit
    add_to_group("burn_objectives")
    _create_label()
    _refresh_label()
    queue_redraw()

func setup(duration: float = 75.0, durability: float = 1000.0) -> void:
    time_limit = duration
    time_left = duration
    max_durability = durability
    burn_progress = 0.0
    completed = false
    failed = false
    _burn_time = 0.0
    _refresh_label()
    queue_redraw()

func _physics_process(delta: float) -> void:
    if completed or failed:
        return
    if not BattleAuthority.is_authority:
        return

    time_left = maxf(time_left - delta, 0.0)
    if _burn_time > 0.0:
        _burn_time = maxf(_burn_time - delta, 0.0)
        burn_progress = minf(burn_progress + burn_dps * delta, max_durability)

    _refresh_label()
    queue_redraw()

    if burn_progress >= max_durability:
        _complete()
    elif time_left <= 0.0:
        _fail()

func take_damage(amount: int, source_position: Vector2 = global_position) -> void:
    if completed or failed or amount <= 0:
        return
    if BattleAuthority.is_authority:
        _apply_burn(float(amount))
    elif NetworkManager.is_network_active() and multiplayer.has_multiplayer_peer():
        _request_damage.rpc_id(NetworkManager.host_peer_id(), amount, source_position)

func apply_fire(amount: float) -> void:
    if completed or failed or amount <= 0.0:
        return
    if not BattleAuthority.is_authority:
        return
    _apply_burn(amount)

@rpc("any_peer", "call_remote", "reliable")
func _request_damage(amount: int, _source_position: Vector2) -> void:
    if not multiplayer.is_server():
        return
    if multiplayer.get_remote_sender_id() == 0:
        return
    _apply_burn(float(clampi(amount, 0, 200)))

func _apply_burn(amount: float) -> void:
    if completed or failed:
        return
    burn_progress = minf(burn_progress + amount * burn_per_damage, max_durability)
    _burn_time = burn_after_hit_duration
    _refresh_label()
    queue_redraw()
    if burn_progress >= max_durability:
        _complete()

func _complete() -> void:
    if completed or failed:
        return
    completed = true
    burn_progress = max_durability
    _burn_time = 0.0
    _refresh_label()
    queue_redraw()
    granary_completed.emit()

func _fail() -> void:
    if completed or failed:
        return
    failed = true
    time_left = 0.0
    _refresh_label()
    queue_redraw()
    granary_failed.emit()

func get_durability() -> int:
    return int(round(maxf(max_durability - burn_progress, 0.0)))

func get_progress_text() -> String:
    if completed:
        return Localization.t("obj.burn_done")
    if failed:
        return Localization.t("obj.burn_failed")
    var percent := 0
    if max_durability > 0.0:
        percent = int(round(burn_progress / max_durability * 100.0))
    return Localization.format("obj.burn_progress", {
        "percent": percent,
        "hp": get_durability(),
        "max": int(round(max_durability)),
        "seconds": int(ceil(time_left)),
    })

func get_sync_state() -> Dictionary:
    return {
        "progress": burn_progress,
        "max": max_durability,
        "time_left": time_left,
        "completed": completed,
        "failed": failed,
    }

func apply_remote_state(state: Dictionary) -> void:
    if completed or failed:
        return
    max_durability = maxf(float(state.get("max", max_durability)), 1.0)
    burn_progress = clampf(float(state.get("progress", burn_progress)), 0.0, max_durability)
    time_left = maxf(float(state.get("time_left", time_left)), 0.0)
    _refresh_label()
    queue_redraw()

func apply_remote_complete() -> void:
    if completed or failed:
        return
    completed = true
    burn_progress = max_durability
    time_left = 0.0
    _refresh_label()
    queue_redraw()

func apply_remote_fail() -> void:
    if completed or failed:
        return
    failed = true
    time_left = 0.0
    _refresh_label()
    queue_redraw()

func _create_label() -> void:
    _label = Label.new()
    _label.position = Vector2(-150, -132)
    _label.size = Vector2(300, 28)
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
    draw_circle(Vector2(0, 8), 72.0, Color(0.0, 0.0, 0.0, 0.28))
    draw_rect(Rect2(-58, -72, 116, 72), Color(0.28, 0.20, 0.12, 1.0))
    draw_rect(Rect2(-58, -72, 116, 8), Color(0.46, 0.32, 0.17, 1.0))
    draw_colored_polygon(
        PackedVector2Array([
            Vector2(-70, -72), Vector2(0, -112), Vector2(70, -72),
        ]),
        Color(0.20, 0.14, 0.10, 1.0)
    )
    draw_rect(Rect2(-18, -50, 36, 50), Color(0.12, 0.09, 0.07, 1.0))
    draw_circle(Vector2(-34, -24), 17.0, Color(0.52, 0.38, 0.20, 1.0))
    draw_circle(Vector2(34, -24), 17.0, Color(0.52, 0.38, 0.20, 1.0))
    draw_circle(Vector2(-34, -54), 14.0, Color(0.58, 0.43, 0.23, 1.0))
    draw_circle(Vector2(34, -54), 14.0, Color(0.58, 0.43, 0.23, 1.0))

    if burn_progress > 0.0:
        var ratio := clampf(burn_progress / max_durability, 0.0, 1.0)
        var flame_alpha := 0.25 + ratio * 0.55
        draw_circle(Vector2(-26, -84), 16.0 + ratio * 10.0, Color(0.95, 0.42, 0.10, flame_alpha))
        draw_circle(Vector2(20, -90), 13.0 + ratio * 8.0, Color(0.95, 0.62, 0.12, flame_alpha))

    if max_durability > 0.0:
        var bar_ratio := clampf(burn_progress / max_durability, 0.0, 1.0)
        draw_rect(Rect2(-58, -124, 116, 6), Color(0.0, 0.0, 0.0, 0.55))
        draw_rect(Rect2(-58, -124, 116.0 * bar_ratio, 6), Color(0.90, 0.40, 0.12, 1.0))
