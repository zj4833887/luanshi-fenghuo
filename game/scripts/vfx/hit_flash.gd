extends Node2D

## Short white-hot flash layered on the target of a hit.
## The sprite is pushed to pure white for 60ms, then fades out.

const FLASH_DURATION := 0.06
const FADE_DURATION := 0.14

@export var lifetime: float = FLASH_DURATION + FADE_DURATION
@export var effect_scale: float = 0.14
@export var flash_color: Color = Color(1.0, 1.0, 1.0, 1.0)
## 0.4 = grazing hit, 1.0 = normal, 1.8 = heavy finisher.
@export var intensity: float = 1.0

func _ready() -> void:
    var strength := clampf(intensity, 0.4, 1.8)
    var ink := get_node_or_null("Ink") as AnimatedSprite2D
    if ink != null:
        ink.sprite_frames = InkFrames.build("res://assets/vfx/impact_", 6, 34.0)
        ink.scale = Vector2(effect_scale, effect_scale)
        ink.rotation = randf_range(-0.5, 0.5)
        ink.modulate = flash_color
        ink.play("default")
        _apply_flat_tint(ink, flash_color)
    modulate = flash_color
    var start_scale := lerpf(0.78, 1.0, (strength - 0.4) / 1.4)
    var end_scale := lerpf(1.08, 1.42, (strength - 0.4) / 1.4)
    scale = Vector2(start_scale, start_scale)
    var flash_time := lerpf(0.045, 0.085, (strength - 0.4) / 1.4)
    var fade_time := lerpf(0.10, 0.19, (strength - 0.4) / 1.4)
    var tween := create_tween()
    tween.set_parallel(true)
    # Heavier hits hold the white-hot silhouette a few frames longer.
    tween.tween_property(self, "scale", Vector2(end_scale, end_scale), flash_time).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, fade_time).set_delay(flash_time)
    tween.chain().tween_callback(queue_free)

## Blow the sprite out to a flat silhouette so the flash reads as a real
## white-hot hit instead of a tinted overlay.
func _apply_flat_tint(sprite: CanvasItem, color: Color) -> void:
    var shader := load("res://game/scripts/vfx/flat_tint.gdshader") as Shader
    if shader == null:
        return
    var material := ShaderMaterial.new()
    material.shader = shader
    material.set_shader_parameter("flat_color", color)
    sprite.material = material
