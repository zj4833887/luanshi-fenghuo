extends Node2D

## Hit-stop black flash: a dark shockwave that punches in on the frame a
## heavy blow connects, giving the "顿帧" beat its visual weight.

const PUNCH_DURATION := 0.07
const HOLD_DURATION := 0.05
const FADE_DURATION := 0.16

@export var lifetime: float = PUNCH_DURATION + HOLD_DURATION + FADE_DURATION
@export var effect_scale: float = 0.12
@export var flash_color: Color = Color(0.05, 0.04, 0.06, 1.0)

func _ready() -> void:
    var ink := get_node_or_null("Ink") as AnimatedSprite2D
    if ink != null:
        ink.sprite_frames = InkFrames.build("res://assets/vfx/burst_", 6, 34.0)
        ink.scale = Vector2(effect_scale, effect_scale)
        ink.rotation = randf_range(-0.4, 0.4)
        ink.modulate = flash_color
        ink.play("default")
        _apply_flat_tint(ink, flash_color)
    modulate = flash_color
    scale = Vector2(0.55, 0.55)
    var tween := create_tween()
    tween.set_parallel(true)
    # Snap outward, hold black at peak, then bleed away.
    tween.tween_property(self, "scale", Vector2(1.35, 1.35), PUNCH_DURATION).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, FADE_DURATION).set_delay(PUNCH_DURATION + HOLD_DURATION)
    tween.chain().tween_callback(queue_free)

## Flatten the sprite into a black silhouette for the hit-stop punch.
func _apply_flat_tint(sprite: CanvasItem, color: Color) -> void:
    var shader := load("res://game/scripts/vfx/flat_tint.gdshader") as Shader
    if shader == null:
        return
    var material := ShaderMaterial.new()
    material.shader = shader
    material.set_shader_parameter("flat_color", color)
    sprite.material = material
