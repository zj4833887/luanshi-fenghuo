extends Control

## Short blood-red arc hugging one screen edge. Used by the combat readability
## overlay to tell the player which side a hit came from.

@export var from_left: bool = true

var strength: float = 0.0

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_process(true)

func _process(delta: float) -> void:
    if strength <= 0.0:
        return
    strength = maxf(strength - delta * 2.0, 0.0)
    queue_redraw()

func flash(amount: float = 1.0) -> void:
    strength = maxf(strength, clampf(amount, 0.0, 1.0))
    queue_redraw()

func _draw() -> void:
    if strength <= 0.01:
        return
    var height := size.y
    if height <= 0.0:
        return
    var radius := minf(height * 0.44, 460.0)
    var thickness := 14.0 + 10.0 * strength
    var color := Color(0.94, 0.20, 0.13, 0.72 * strength)
    var glow := Color(0.62, 0.04, 0.03, 0.30 * strength)
    var center_y := height * 0.5
    if from_left:
        var center := Vector2(-radius + 22.0, center_y)
        draw_arc(center, radius, deg_to_rad(-58.0), deg_to_rad(58.0), 40, glow, thickness * 2.1, true)
        draw_arc(center, radius, deg_to_rad(-54.0), deg_to_rad(54.0), 40, color, thickness, true)
    else:
        var center := Vector2(size.x + radius - 22.0, center_y)
        draw_arc(center, radius, deg_to_rad(122.0), deg_to_rad(238.0), 40, glow, thickness * 2.1, true)
        draw_arc(center, radius, deg_to_rad(126.0), deg_to_rad(234.0), 40, color, thickness, true)
