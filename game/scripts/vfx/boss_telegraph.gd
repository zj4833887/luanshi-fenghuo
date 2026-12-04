extends Node2D

## Ground warning used by boss skills. The node draws a filled shape whose
## progress tracks the wind-up, then emits `telegraph_finished` exactly once so
## the boss can apply authority damage at the moment the warning completes.

signal telegraph_finished

enum Shape { CIRCLE, LINE }

var shape_type: int = Shape.CIRCLE
var radius: float = 100.0
var length: float = 320.0
var thickness: float = 48.0
var direction: Vector2 = Vector2.RIGHT
var duration: float = 1.0
var color: Color = Color(1.0, 0.2, 0.12, 0.55)
var flash_color: Color = Color(1.0, 0.82, 0.36, 0.95)

var _elapsed: float = 0.0
var _fired: bool = false
var _fade_left: float = 0.16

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
    var progress := clampf(_elapsed / maxf(duration, 0.01), 0.0, 1.0)
    var pulse := 0.7 + 0.3 * absf(sin(_elapsed * TAU * 2.6))
    var fill := color
    fill.a = color.a * (0.16 + 0.34 * progress) * pulse
    var edge := color
    edge.a = minf((color.a + 0.25) * pulse, 1.0)
    if _fired:
        fill = flash_color
        fill.a = 0.7
        edge = flash_color
    match shape_type:
        Shape.LINE:
            _draw_line_shape(progress, fill, edge)
        _:
            _draw_circle_shape(progress, fill, edge)

func _draw_circle_shape(progress: float, fill: Color, edge: Color) -> void:
    draw_circle(Vector2.ZERO, radius, fill)
    draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, edge, 4.0, true)
    if _fired:
        var flash_radius := radius * (1.0 + 0.12 * (1.0 - _fade_left / 0.16))
        draw_arc(Vector2.ZERO, flash_radius, 0.0, TAU, 48, flash_color, 7.0, true)
    else:
        draw_arc(
            Vector2.ZERO,
            radius * 0.72,
            -PI * 0.5,
            -PI * 0.5 + TAU * progress,
            40,
            flash_color,
            5.0,
            true
        )
    draw_circle(Vector2.ZERO, radius * 0.14, Color(edge.r, edge.g, edge.b, 0.55))

func _draw_line_shape(progress: float, fill: Color, edge: Color) -> void:
    var forward := direction.normalized()
    if forward == Vector2.ZERO:
        forward = Vector2.RIGHT
    var normal := Vector2(-forward.y, forward.x)
    var half_width := thickness * 0.5
    var reach := length * progress
    var corners := PackedVector2Array([
        forward * reach + normal * half_width,
        forward * reach - normal * half_width,
        normal * -half_width,
        normal * half_width,
    ])
    draw_colored_polygon(corners, fill)
    draw_line(Vector2.ZERO, forward * length, edge, 3.0, true)
    draw_line(normal * half_width, forward * length + normal * half_width, edge, 2.0, true)
    draw_line(normal * -half_width, forward * length + normal * -half_width, edge, 2.0, true)
    if _fired:
        draw_line(Vector2.ZERO, forward * length, flash_color, 8.0, true)
    else:
        var tip := forward * reach
        draw_circle(tip, 10.0, flash_color)
