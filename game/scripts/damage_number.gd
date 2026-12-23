extends Node2D

@export var lifetime: float = 0.6
@export var crit: bool = false

const NORMAL_COLOR := Color(1.0, 1.0, 1.0)
const CRIT_COLOR := Color(1.0, 0.86, 0.35)
const NORMAL_FONT := 24
const CRIT_FONT := 34

func _ready() -> void:
    var label := $Label as Label
    if label != null:
        if crit:
            label.modulate = CRIT_COLOR
            label.add_theme_font_size_override("font_size", CRIT_FONT)
        else:
            label.add_theme_font_size_override("font_size", NORMAL_FONT)
    # Spawners assign global_position after add_child; defer so the float starts
    # from the hit point instead of the scene origin.
    _start_tween.call_deferred()

func _start_tween() -> void:
    var origin := position
    var rise := 48.0 if crit else 36.0
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "position", origin + Vector2(0, -rise), lifetime).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, lifetime).set_ease(Tween.EASE_IN)
    tween.chain().tween_callback(queue_free)

func set_amount(amount: int) -> void:
    $Label.text = str(amount)

func set_amount_text(text: String) -> void:
    $Label.text = text

## Applies the crit treatment before the node enters the tree.
func set_hit_style(is_crit: bool) -> void:
    crit = is_crit
