extends Node2D

@export var lifetime: float = 0.9

func _ready() -> void:
    scale = Vector2(0.3, 0.3)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "scale", Vector2(1.2, 1.2), 0.55).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "rotation", rotation + 0.6, 0.55).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, lifetime)
    tween.chain().tween_callback(queue_free)
