extends Node2D
class_name DashAfterimage

## Dash / roll afterimage trail.
##
## player.gd can call:
##     DashAfterimage.spawn(self, global_position, facing)
##
## The effect is added to the host's parent so it stays in the world instead of
## following the player. If the host has a Sprite2D with a texture, its current
## frame is copied into four offset ghosts. Otherwise a plain Polygon2D
## placeholder is used, so the effect still works with no art installed.

const GHOST_COUNT := 4
const FADE_DURATION := 0.34
const GHOST_SPACING := 13.0
const GHOST_RISE := 2.0
const PLACEHOLDER_SIZE := Vector2(20.0, 44.0)
const SELF_PATH := "res://game/scripts/vfx/dash_afterimage.gd"

var _host: Node
var _facing: int = 1
var _tint: Color = Color(0.75, 0.85, 1.0, 0.55)
var _built: bool = false

static func spawn(
    host: Node,
    world_position: Vector2,
    facing: int,
    tint: Color = Color(0.75, 0.85, 1.0, 0.55)
) -> Node2D:
    if host == null or not is_instance_valid(host):
        return null
    var parent := _resolve_parent(host)
    if parent == null:
        return null
    # Load self instead of using the global class name so the effect also
    # works on a fresh checkout before the editor builds its class cache.
    var script := load(SELF_PATH) as GDScript
    if script == null:
        return null
    var effect := script.new() as Node2D
    if effect == null:
        return null
    effect._host = host
    effect._facing = 1 if facing >= 0 else -1
    effect._tint = tint
    parent.add_child(effect)
    if effect.is_inside_tree():
        effect.global_position = world_position
    else:
        effect.position = world_position
    return effect

## Prefer the host's parent so the trail is not carried along by the player.
static func _resolve_parent(host: Node) -> Node:
    var parent := host.get_parent()
    if parent != null:
        return parent
    var tree := host.get_tree()
    if tree != null:
        if tree.current_scene != null and tree.current_scene != host:
            return tree.current_scene
        return tree.root
    return null

func _ready() -> void:
    # The spawner may add_child first and assign global_position immediately
    # afterwards. Reading the position here would build the trail at (0, 0),
    # so wait until the deferred call runs.
    _build.call_deferred()

func _build() -> void:
    if _built:
        return
    _built = true
    if not is_inside_tree():
        queue_free()
        return

    var origin := global_position
    var source := _find_source_sprite(_host)
    var texture: Texture2D = null
    var base_position := to_local(origin)
    if source != null:
        texture = source.texture
        # Keep the caller's world position but add the visible sprite's offset
        # from the body origin (the player sprite sits above the feet).
        if _host is Node2D:
            var host_origin := (_host as Node2D).global_position
            base_position = to_local(origin + (source.global_position - host_origin))

    var ghosts: Array[CanvasItem] = []
    for index in GHOST_COUNT:
        var ghost := _make_ghost(index, texture, source)
        var trail := Vector2(
            -float(_facing) * GHOST_SPACING * float(index + 1),
            -GHOST_RISE * float(index + 1)
        )
        ghost.position = base_position + trail
        add_child(ghost)
        ghosts.append(ghost)

    if ghosts.is_empty():
        queue_free()
        return

    var tween := create_tween()
    tween.set_parallel(true)
    for ghost in ghosts:
        tween.tween_property(ghost, "modulate:a", 0.0, FADE_DURATION)
    tween.chain().tween_callback(queue_free)

func _find_source_sprite(node: Node) -> Sprite2D:
    if node == null or not is_instance_valid(node):
        return null
    if node is Sprite2D:
        var sprite := node as Sprite2D
        if sprite.texture != null:
            return sprite
    for child in node.get_children():
        var found := _find_source_sprite(child)
        if found != null:
            return found
    return null

func _make_ghost(index: int, texture: Texture2D, source: Sprite2D) -> CanvasItem:
    var alpha := maxf(_tint.a * (1.0 - float(index) * 0.18), 0.08)
    var ghost_tint := Color(_tint.r, _tint.g, _tint.b, alpha)

    if texture != null:
        var ghost := Sprite2D.new()
        ghost.name = "Afterimage%d" % index
        ghost.texture = texture
        ghost.centered = source.centered
        ghost.offset = source.offset
        ghost.flip_h = source.flip_h
        ghost.flip_v = source.flip_v
        ghost.hframes = source.hframes
        ghost.vframes = source.vframes
        ghost.frame = source.frame
        ghost.region_enabled = source.region_enabled
        ghost.region_rect = source.region_rect
        ghost.scale = source.scale
        ghost.rotation = source.rotation
        ghost.skew = source.skew
        ghost.modulate = ghost_tint
        return ghost

    var placeholder := Polygon2D.new()
    placeholder.name = "Afterimage%d" % index
    var half_size := PLACEHOLDER_SIZE * 0.5
    placeholder.polygon = PackedVector2Array([
        Vector2(-half_size.x, -half_size.y),
        Vector2(half_size.x, -half_size.y),
        Vector2(half_size.x, half_size.y),
        Vector2(-half_size.x, half_size.y),
    ])
    if source != null:
        placeholder.scale = source.scale
        placeholder.rotation = source.rotation
        placeholder.skew = source.skew
    placeholder.color = Color(1.0, 1.0, 1.0, 1.0)
    placeholder.modulate = ghost_tint
    return placeholder
