extends Node2D

@export var lifetime: float = 0.4

func _ready() -> void:
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "scale", Vector2(1.4, 0.6), lifetime).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, lifetime)
    tween.chain().tween_callback(queue_free)
