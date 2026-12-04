extends Node2D

@export var lifetime: float = 0.62
@export var effect_height: float = 150.0

func _ready() -> void:
    var ink := get_node_or_null("Ink") as AnimatedSprite2D
    if ink != null:
        ink.sprite_frames = InkFrames.build("res://assets/vfx/dissolve_", 10, 17.0)
        InkFrames.fit_height(ink, effect_height)
        ink.modulate = Color(0.20, 0.19, 0.18, 1.0)
        ink.play("default")
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "position:y", position.y - 16.0, lifetime).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, lifetime * 0.4).set_delay(lifetime * 0.6)
    tween.chain().tween_callback(queue_free)
