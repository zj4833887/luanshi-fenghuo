extends Node2D

@export var lifetime: float = 0.24
@export var effect_scale: float = 0.14

func _ready() -> void:
    var ink := get_node_or_null("Ink") as AnimatedSprite2D
    if ink != null:
        ink.sprite_frames = InkFrames.build("res://assets/vfx/impact_", 6, 34.0)
        ink.scale = Vector2(effect_scale, effect_scale)
        ink.rotation = randf_range(-0.5, 0.5)
        ink.modulate = Color(1.0, 0.86, 0.70, 1.0)
        ink.play("default")
    scale = Vector2(0.7, 0.7)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "scale", Vector2(1.25, 1.25), 0.10).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, lifetime).set_delay(lifetime * 0.45)
    tween.chain().tween_callback(queue_free)
