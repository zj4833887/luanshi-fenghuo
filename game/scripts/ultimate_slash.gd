extends Node2D

@export var lifetime: float = 1.0

func _ready() -> void:
    var ink := get_node_or_null("Ink") as AnimatedSprite2D
    if ink != null:
        ink.sprite_frames = InkFrames.build("res://assets/vfx/bigburst_", 8, 18.0)
        ink.scale = Vector2(0.52, 0.52)
        ink.modulate = Color(1.0, 0.82, 0.58, 1.0)
        ink.play("default")
    var arc := get_node_or_null("Arc") as AnimatedSprite2D
    if arc != null:
        arc.sprite_frames = InkFrames.build("res://assets/vfx/slash_", 8, 22.0)
        InkFrames.fit_height(arc, 300.0)
        arc.rotation = -1.2
        arc.modulate = Color(1.0, 0.72, 0.45, 1.0)
        arc.play("default")
    scale = Vector2(0.4, 0.4)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "scale", Vector2(1.35, 1.35), 0.5).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "rotation", rotation + 0.6, 0.55).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, lifetime * 0.45).set_delay(lifetime * 0.55)
    tween.chain().tween_callback(queue_free)
