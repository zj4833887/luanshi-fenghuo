extends Node2D

@export var lifetime: float = 0.6

func _ready() -> void:
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "position", position + Vector2(0, -36.0), lifetime).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, lifetime).set_ease(Tween.EASE_IN)
    tween.chain().tween_callback(queue_free)

func set_amount(amount: int) -> void:
    $Label.text = str(amount)

func set_amount_text(text: String) -> void:
    $Label.text = text
