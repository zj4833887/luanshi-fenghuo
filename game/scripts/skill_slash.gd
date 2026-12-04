extends Node2D

@export var lifetime: float = 0.30
@export var slash_height: float = 190.0

func _ready() -> void:
    var ink := get_node_or_null("Ink") as AnimatedSprite2D
    if ink != null:
        ink.sprite_frames = InkFrames.build("res://assets/vfx/slash_", 8, 55.0)
        InkFrames.fit_height(ink, slash_height)
        ink.rotation = randf_range(-0.18, 0.18)
        ink.modulate = Color(1.0, 0.97, 0.88, 1.0)
        ink.play("default")
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "scale", scale * 1.18, lifetime).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, lifetime * 0.55).set_delay(lifetime * 0.45)
    tween.chain().tween_callback(queue_free)
