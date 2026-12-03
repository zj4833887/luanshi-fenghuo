extends Node2D

@export var lifetime: float = 0.18

func _ready() -> void:
    scale = Vector2(0.4, 0.4)
    var tween := create_tween()
    tween.tween_property(self, "scale", Vector2(1.2, 1.2), 0.08)
    tween.tween_property(self, "modulate:a", 0.0, maxf(lifetime - 0.08, 0.01))
    tween.tween_callback(queue_free)
