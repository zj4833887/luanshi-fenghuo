extends Node2D

## Kill smoke: the defeated body smoulders into ash. Two offset ink plumes
## rise and fade so the silhouette visibly "烟化".

const RISE_DURATION := 0.30
const FADE_DURATION := 0.18

@export var lifetime: float = RISE_DURATION + FADE_DURATION
@export var effect_height: float = 120.0
@export var smoke_color: Color = Color(0.16, 0.15, 0.15, 1.0)

func _ready() -> void:
    var ink := get_node_or_null("Ink") as AnimatedSprite2D
    if ink != null:
        ink.sprite_frames = InkFrames.build("res://assets/vfx/dissolve_", 10, 22.0)
        InkFrames.fit_height(ink, effect_height)
        ink.modulate = smoke_color
        ink.play("default")
        # A second, smaller plume offset from the body breaks the single-sprite
        # stamp and makes the dissolve read as a volume rather than a decal.
        var wisp := ink.duplicate() as AnimatedSprite2D
        if wisp != null:
            wisp.position = Vector2(randf_range(-16.0, 16.0), randf_range(10.0, 24.0))
            wisp.scale = ink.scale * randf_range(0.55, 0.75)
            wisp.modulate = Color(smoke_color.r, smoke_color.g, smoke_color.b, 0.72)
            wisp.rotation = randf_range(-0.18, 0.18)
            add_child(wisp)
            wisp.play("default")
    scale = Vector2(1.0, 0.85)
    # The spawner sets global_position right after add_child, so defer the
    # tween: reading position.y in _ready would start the drift from 0.
    _start_tween.call_deferred()

func _start_tween() -> void:
    var origin_y := position.y
    var tween := create_tween()
    tween.set_parallel(true)
    # Slight upward drift plus a widening plume as the body burns away.
    tween.tween_property(self, "position:y", origin_y - 30.0, RISE_DURATION).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "position:x", position.x + randf_range(-9.0, 9.0), RISE_DURATION).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "scale", Vector2(1.25, 1.0), RISE_DURATION).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, FADE_DURATION).set_delay(RISE_DURATION)
    tween.chain().tween_callback(queue_free)
