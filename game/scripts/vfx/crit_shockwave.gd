extends Node2D

## Extra impact ring layered on critical hits. Two counter-rotating ink rings
## expand past the target to sell the heavier blow.

const EXPAND_DURATION := 0.26
const FADE_DURATION := 0.18

@export var lifetime: float = EXPAND_DURATION + FADE_DURATION
@export var ring_scale: float = 0.2
@export var arc_scale: float = 0.12
@export var ring_color: Color = Color(1.0, 0.76, 0.42, 1.0)
@export var arc_color: Color = Color(1.0, 0.92, 0.78, 1.0)
@export var intensity: float = 1.0

func _ready() -> void:
    var strength := clampf(intensity, 0.4, 1.8)
    var size_boost := lerpf(0.82, 1.35, (strength - 0.4) / 1.4)
    var ink := get_node_or_null("Ink") as AnimatedSprite2D
    if ink != null:
        ink.sprite_frames = InkFrames.build("res://assets/vfx/burst_", 6, 34.0)
        ink.scale = Vector2(ring_scale * size_boost, ring_scale * size_boost)
        ink.modulate = ring_color
        ink.play("default")
    var arc := get_node_or_null("Arc") as AnimatedSprite2D
    if arc != null:
        arc.sprite_frames = InkFrames.build("res://assets/vfx/bigburst_", 8, 26.0)
        arc.scale = Vector2(arc_scale * size_boost, arc_scale * size_boost)
        arc.rotation = randf_range(-0.3, 0.3)
        arc.modulate = arc_color
        arc.play("default")
    var start_scale := lerpf(0.42, 0.58, (strength - 0.4) / 1.4)
    var end_scale := lerpf(1.3, 1.72, (strength - 0.4) / 1.4)
    var expand_time := lerpf(0.21, 0.32, (strength - 0.4) / 1.4)
    scale = Vector2(start_scale, start_scale)
    rotation = randf_range(-0.25, 0.25)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "scale", Vector2(end_scale, end_scale), expand_time).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "rotation", rotation + 0.5, expand_time).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, FADE_DURATION).set_delay(expand_time)
    tween.chain().tween_callback(queue_free)
