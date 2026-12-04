extends Node2D

const INK_GLOW_SHADER := preload("res://game/scripts/vfx/ink_glow.gdshader")
const INK_BLOOM_SHADER := preload("res://game/scripts/vfx/ink_bloom.gdshader")

@export var lifetime: float = 0.30
@export var slash_height: float = 190.0
## 0 = rising cut, 1 = horizontal sweep, 2 = overhead chop. The three-step
## chain reads as a real combo instead of the same arc stamped three times.
@export_range(0, 2) var variant: int = 1

func _ready() -> void:
    var ink := get_node_or_null("Ink") as AnimatedSprite2D
    if ink != null:
        ink.sprite_frames = InkFrames.build("res://assets/vfx/slash_", 8, 55.0)
        InkFrames.fit_height(ink, slash_height)
        # fit_height anchors the sprite by its top edge; centre it so the arc
        # sweeps across the hero's chest instead of floating overhead.
        ink.offset = Vector2.ZERO
        ink.rotation = _variant_rotation()
        ink.scale = ink.scale * _variant_scale()
        ink.material = _make_glow_material()
        ink.modulate = Color(1.0, 1.0, 1.0, 1.0)
        _add_bloom(ink)
        ink.play("default")
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(self, "scale", scale * 1.18, lifetime).set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "modulate:a", 0.0, lifetime * 0.55).set_delay(lifetime * 0.45)
    tween.chain().tween_callback(queue_free)

func _variant_rotation() -> float:
    match variant:
        0:
            return randf_range(0.55, 0.85)
        2:
            return randf_range(-0.75, -0.5)
        _:
            return randf_range(-0.12, 0.12)

func _variant_scale() -> Vector2:
    match variant:
        0:
            return Vector2(0.92, 1.0)
        2:
            return Vector2(1.0, 1.08)
        _:
            return Vector2(1.0, 1.0)

func _make_glow_material() -> ShaderMaterial:
    var material := ShaderMaterial.new()
    material.shader = INK_GLOW_SHADER
    return material

## Soft coloured halo behind the core stroke: the ink alone is too thin to
## carry the swing on a busy battlefield.
func _add_bloom(ink: AnimatedSprite2D) -> void:
    var bloom := AnimatedSprite2D.new()
    bloom.name = "Bloom"
    bloom.sprite_frames = ink.sprite_frames
    bloom.centered = ink.centered
    bloom.offset = ink.offset
    bloom.scale = ink.scale
    bloom.rotation = ink.rotation
    bloom.z_index = -1
    var material := ShaderMaterial.new()
    material.shader = INK_BLOOM_SHADER
    bloom.material = material
    add_child(bloom)
    move_child(bloom, ink.get_index())
    bloom.play("default")
