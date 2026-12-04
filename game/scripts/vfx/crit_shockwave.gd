extends Node2D

## Extra impact ring layered on critical hits. Two counter-rotating ink rings
## expand past the target to sell the heavier blow.

const EXPAND_DURATION := 0.26
const FADE_DURATION := 0.18

@export var lifetime: float = EXPAND_DURATION + FADE_DURATION
@export var ring_scale: float = 0.2
@export var arc_scale: float = 0.12
@export var ring_color: Color = Color(1.0, 0.76, 0.42, 1.0)

func _ready() -> void:
    var ink := get_node_or_null("Ink") as AnimatedSprite2D
    if ink != null:
        ink.sprite_frames = InkFrames.build("res://assets/vfx/burst_", 6, 34.0)
        ink.scale = Vector2(ring_scale, ring_scale)
        ink.modulate = ring_color
        ink.play("default")
    var arc := get_node_or_null("Arc") as AnimatedSprite2D
    if arc != null:
        arc.sprite_frames = InkFrames.build("res://assets/vfx/bigburst_", 8, 26.0)
        arc.scale = Vector2(arc_scale, arc_scale)
        arc.rotation = randf_range(-0.3, 0.3)
        arc.modulate = Color(1.0, 0.92, 0.78, 1.0)
        arc.play("default")
    scale = Vector2(0.5, 0.5)
    rotation = randf_range(-0.25, 0.25)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "scale", Vector2(1.5, 1.5), EXPAND_DURATION).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "rotation", rotation + 0.5, EXPAND_DURATION).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, FADE_DURATION).set_delay(EXPAND_DURATION)
    tween.chain().tween_callback(queue_free)
