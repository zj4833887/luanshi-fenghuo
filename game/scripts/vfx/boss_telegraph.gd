extends Node2D

## Ground warning used by boss skills. The node draws a filled shape whose
## progress tracks the wind-up, then emits `telegraph_finished` exactly once so
## the boss can apply authority damage at the moment the warning completes.
##
## Readability rules:
## * Every danger type owns a colour family, pulse rate and ring treatment.
## * The outer ring closes onto the real hit area instead of only blinking.
## * The countdown arc drains clockwise, so "time left" is spatial, not colour.
## * The centre stays mostly transparent; the player's feet must remain visible.

signal telegraph_finished

enum Shape { CIRCLE, LINE }

const DANGER_AUTO := "auto"
const DANGER_HEAVY := "heavy"
const DANGER_CHARGE := "charge"
const DANGER_SPELL := "spell"
const DANGER_SAFE := "safe"
const FADE_TIME := 0.18

const DANGER_STYLES := {
    DANGER_HEAVY: {
        "color": Color(1.0, 0.16, 0.10, 1.0),
        "pulse": 3.1,
        "edge_width": 6.0,
        "tick_count": 6,
    },
    DANGER_CHARGE: {
        "color": Color(1.0, 0.56, 0.10, 1.0),
        "pulse": 5.0,
        "edge_width": 5.0,
        "tick_count": 10,
    },
    DANGER_SPELL: {
        "color": Color(0.72, 0.38, 1.0, 1.0),
        "pulse": 2.2,
        "edge_width": 5.5,
        "tick_count": 8,
    },
    DANGER_SAFE: {
        "color": Color(0.24, 0.94, 0.90, 1.0),
        "pulse": 1.2,
        "edge_width": 4.0,
        "tick_count": 8,
    },
}

var shape_type: int = Shape.CIRCLE
var radius: float = 100.0
var length: float = 320.0
var thickness: float = 48.0
var direction: Vector2 = Vector2.RIGHT
var duration: float = 1.0
var color: Color = Color(1.0, 0.2, 0.12, 0.55)
var flash_color: Color = Color(1.0, 0.82, 0.36, 0.95)
## "auto" derives the danger family from the tint. Boss code can set
## heavy / charge / spell / safe explicitly when colour alone is ambiguous.
var danger: String = DANGER_AUTO

var _elapsed: float = 0.0
var _fired: bool = false
var _fade_left: float = FADE_TIME
var _resolved_danger: String = DANGER_HEAVY

func _process(delta: float) -> void:
    _elapsed += delta
    if not _fired and _elapsed >= duration:
        _fired = true
        telegraph_finished.emit()
    if _fired:
        _fade_left -= delta
        if _fade_left <= 0.0:
            queue_free()
            return
    queue_redraw()

func _draw() -> void:
    var progress := get_progress()
    var danger_id := get_danger()
    var style: Dictionary = DANGER_STYLES[danger_id]
    var tint: Color = color.lerp(style["color"], 0.45)
    tint.a = color.a
    var pulse_hz: float = style["pulse"]
    var pulse := 0.76 + 0.24 * absf(sin(_elapsed * TAU * pulse_hz))
    var fill := tint
    fill.a = color.a * (0.10 + 0.16 * progress) * pulse
    var edge := tint
    edge.a = minf((color.a + 0.30) * pulse, 1.0)
    var hot := flash_color
    hot.a = minf(0.95, flash_color.a * pulse)
    if _fired:
        fill = flash_color
        fill.a = 0.52
        edge = flash_color
    match shape_type:
        Shape.LINE:
            _draw_line_shape(progress, fill, edge, hot, float(style["edge_width"]))
        _:
            _draw_circle_shape(
                progress, fill, edge, hot, float(style["edge_width"]), int(style["tick_count"])
            )

## Public, side-effect free helpers used by the smoke test and by HUD code that
## wants to echo the same danger language.
func get_danger() -> String:
    _resolved_danger = _resolve_danger()
    return _resolved_danger

func get_progress() -> float:
    return clampf(_elapsed / maxf(duration, 0.01), 0.0, 1.0)

func get_remaining_ratio() -> float:
    return 1.0 - get_progress()

func get_pulse_hz() -> float:
    return float(DANGER_STYLES[get_danger()]["pulse"])

func get_outer_ring_radius() -> float:
    return radius * lerpf(1.34, 1.0, ease(get_progress(), 0.38))

func set_danger(value: String) -> void:
    var normalized := value.strip_edges().to_lower()
    danger = normalized if DANGER_STYLES.has(normalized) else DANGER_AUTO
    queue_redraw()

func _resolve_danger() -> String:
    if DANGER_STYLES.has(danger):
        return danger
    var hue := fposmod(color.h, 1.0)
    # Cyan / teal is reserved for safe ground. Everything else follows the
    # painted tint the boss already uses, so one boss can mix red and gold
    # attacks without extra data.
    if hue >= 0.43 and hue <= 0.53 and color.g > color.r:
        return DANGER_SAFE
    if hue < 0.045 or hue > 0.94:
        return DANGER_HEAVY
    if hue < 0.17:
        return DANGER_CHARGE
    if hue >= 0.58 and hue <= 0.88:
        return DANGER_SPELL
    if hue >= 0.17 and hue < 0.43:
        return DANGER_SAFE
    return DANGER_HEAVY

func _draw_circle_shape(
    progress: float,
    fill: Color,
    edge: Color,
    hot: Color,
    edge_width: float,
    tick_count: int
) -> void:
    # The core never becomes opaque: the warning reads as a rim under the feet.
    draw_circle(Vector2.ZERO, radius, fill)
    var outer := get_outer_ring_radius()
    draw_arc(Vector2.ZERO, outer, 0.0, TAU, 64, edge, edge_width, true)
    draw_arc(
        Vector2.ZERO,
        radius * 0.62,
        0.0,
        TAU,
        56,
        Color(edge.r, edge.g, edge.b, 0.34),
        2.0,
        true
    )

    if not _fired:
        var remaining := get_remaining_ratio()
        # Clockwise countdown arc. At 0.15s it still covers most of the ring.
        draw_arc(
            Vector2.ZERO,
            radius * 0.76,
            -PI * 0.5,
            -PI * 0.5 + TAU * remaining,
            56,
            hot,
            4.5,
            true
        )
        _draw_ticks(radius, tick_count, hot)
    else:
        var flash_t := clampf(1.0 - _fade_left / FADE_TIME, 0.0, 1.0)
        var flash_radius := radius * (1.0 + 0.14 * flash_t)
        draw_arc(Vector2.ZERO, flash_radius, 0.0, TAU, 64, flash_color, 8.0, true)
        draw_arc(
            Vector2.ZERO, radius * (0.55 + 0.45 * flash_t), 0.0, TAU, 48, hot, 3.0, true
        )

func _draw_ticks(ring_radius: float, count: int, tick_color: Color) -> void:
    if count <= 0:
        return
    for index in range(count):
        var angle := TAU * float(index) / float(count) - PI * 0.5
        var unit := Vector2(cos(angle), sin(angle))
        draw_line(
            unit * ring_radius * 0.88, unit * ring_radius * 0.98, tick_color, 3.0, true
        )

func _draw_line_shape(
    progress: float,
    fill: Color,
    edge: Color,
    hot: Color,
    edge_width: float
) -> void:
    var forward := direction.normalized()
    if forward == Vector2.ZERO:
        forward = Vector2.RIGHT
    var normal := Vector2(-forward.y, forward.x)
    var half_width := thickness * 0.5
    var reach := length * progress

    # Full lane is outlined from frame one; the filled part catches up. That
    # makes the danger zone legible during the first 0.15 s of the wind-up.
    var outline := PackedVector2Array([
        normal * half_width,
        forward * length + normal * half_width,
        forward * length + normal * -half_width,
        normal * -half_width,
    ])
    draw_polyline(outline, Color(edge.r, edge.g, edge.b, 0.38), 2.0, true)

    var corners := PackedVector2Array([
        forward * reach + normal * half_width,
        forward * reach + normal * -half_width,
        normal * -half_width,
        normal * half_width,
    ])
    draw_colored_polygon(corners, fill)
    draw_line(Vector2.ZERO, forward * reach, edge, edge_width, true)
    draw_line(
        normal * half_width,
        forward * reach + normal * half_width,
        edge,
        edge_width * 0.65,
        true
    )
    draw_line(
        normal * -half_width,
        forward * reach + normal * -half_width,
        edge,
        edge_width * 0.65,
        true
    )

    for index in range(1, 5):
        var at := length * float(index) / 5.0
        draw_line(
            forward * at + normal * half_width * 0.72,
            forward * at + normal * -half_width * 0.72,
            Color(hot.r, hot.g, hot.b, 0.32),
            2.0,
            true
        )

    if _fired:
        draw_line(Vector2.ZERO, forward * length, flash_color, 9.0, true)
    else:
        var tip := forward * reach
        draw_circle(tip, 9.0, hot)
        draw_line(tip + normal * half_width, tip + forward * 18.0, hot, 3.0, true)
        draw_line(tip + normal * -half_width, tip + forward * 18.0, hot, 3.0, true)
