extends RefCounted

## Light occluders for the 2D pipeline.
##
## PointLight2D only casts shadows where something blocks it, and nothing in the
## project had a LightOccluder2D. The visible result: the wall torch lit straight
## through the palisade, and the hero's key light bled across the fence instead
## of being cut by it.
##
## Occluders are authored as convex polygons in local space. Godot needs
## `occluder.polygon` to be simple (non-self-intersecting); a self-intersecting
## polygon silently produces garbage shadows, so every helper here builds convex
## shapes by construction rather than accepting arbitrary point lists.

## A solid rectangle, e.g. a palisade plank or a wall segment.
static func rect(size: Vector2, offset: Vector2 = Vector2.ZERO) -> OccluderPolygon2D:
    var half := size * 0.5
    var occluder := OccluderPolygon2D.new()
    occluder.polygon = PackedVector2Array([
        offset + Vector2(-half.x, -half.y),
        offset + Vector2(half.x, -half.y),
        offset + Vector2(half.x, half.y),
        offset + Vector2(-half.x, half.y),
    ])
    occluder.closed = true
    return occluder

## A pointed plank top, so palisade silhouettes read as spikes rather than a slab.
static func plank(width: float, height: float, tip: float) -> OccluderPolygon2D:
    var occluder := OccluderPolygon2D.new()
    var half := width * 0.5
    occluder.polygon = PackedVector2Array([
        Vector2(-half, 0.0),
        Vector2(-half, -height),
        Vector2(0.0, -height - tip),
        Vector2(half, -height),
        Vector2(half, 0.0),
    ])
    occluder.closed = true
    return occluder

## Ground slab: blocks light from below so the key light does not illuminate the
## dirt under the walk line.
static func ground(width: float, height: float) -> OccluderPolygon2D:
    var occluder := OccluderPolygon2D.new()
    var half_w := width * 0.5
    occluder.polygon = PackedVector2Array([
        Vector2(-half_w, 0.0),
        Vector2(half_w, 0.0),
        Vector2(half_w, height),
        Vector2(-half_w, height),
    ])
    occluder.closed = true
    return occluder

## Attaches an occluder to a node, reusing an existing one when present so a
## rebuild (room swap) does not stack duplicates.
static func attach(
    parent: Node2D,
    occluder: OccluderPolygon2D,
    occluder_name: String = "LightOccluder",
    position: Vector2 = Vector2.ZERO
) -> LightOccluder2D:
    if parent == null or not is_instance_valid(parent):
        return null
    var node := parent.get_node_or_null(occluder_name) as LightOccluder2D
    if node == null:
        node = LightOccluder2D.new()
        node.name = occluder_name
        parent.add_child(node)
    node.occluder = occluder
    node.position = position
    # Occluders live on the same light mask as the lights that must respect them.
    node.occluder_light_mask = 1
    return node

## Counts occluders under a subtree. Used by tests to prove geometry was built.
static func count_under(root: Node) -> int:
    if root == null or not is_instance_valid(root):
        return 0
    var total := 0
    for child in root.get_children():
        if child is LightOccluder2D:
            total += 1
        total += count_under(child)
    return total
