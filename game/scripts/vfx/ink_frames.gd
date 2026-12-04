extends RefCounted
class_name InkFrames

## Build a one-shot SpriteFrames from the sliced ink sequence in res://assets/vfx.
static func build(prefix: String, count: int, speed: float = 24.0) -> SpriteFrames:
    var frames := SpriteFrames.new()
    frames.set_animation_loop("default", false)
    frames.set_animation_speed("default", speed)
    for index in range(1, count + 1):
        var path := "%s%02d.png" % [prefix, index]
        if ResourceLoader.exists(path):
            frames.add_frame("default", load(path))
    return frames

static func fit_height(sprite: AnimatedSprite2D, target_height: float) -> void:
    var texture := sprite.sprite_frames.get_frame_texture("default", 0)
    if texture == null:
        return
    var factor := target_height / maxf(float(texture.get_height()), 1.0)
    sprite.scale = Vector2(factor, factor)
    sprite.offset = Vector2(0.0, -target_height * 0.5)
