extends Node

const DashAfterimage := preload("res://game/scripts/vfx/dash_afterimage.gd")

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
    await _run()
    print("RESULT total=%d failed=%d" % [_passed + _failed, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, condition: bool) -> void:
    if condition:
        _passed += 1
        print("PASS %s" % label)
    else:
        _failed += 1
        print("FAIL %s" % label)

func _run() -> void:
    await _test_sprite_host()
    await _test_placeholder_host()

func _test_sprite_host() -> void:
    var host := Node2D.new()
    host.name = "FakePlayer"
    var sprite := Sprite2D.new()
    sprite.name = "Sprite2D"
    sprite.position = Vector2(0.0, -72.0)
    var image := Image.create(16, 24, false, Image.FORMAT_RGBA8)
    image.fill(Color(0.8, 0.2, 0.2, 1.0))
    sprite.texture = ImageTexture.create_from_image(image)
    host.add_child(sprite)
    add_child(host)
    host.global_position = Vector2(120.0, 80.0)

    var spawn_position := Vector2(200.0, 100.0)
    var effect := DashAfterimage.spawn(host, Vector2.ZERO, 1)
    _check("spawn_returns_node", effect != null)
    _check("effect_added_to_tree", effect != null and effect.is_inside_tree())
    _check("effect_parent_is_world", effect != null and effect.get_parent() == self)
    if effect != null:
        # Mirrors a spawner that adds the effect first and assigns the world
        # position on the next line. The deferred build must use this value.
        effect.global_position = spawn_position
    _check(
        "effect_keeps_spawn_position",
        effect != null and effect.global_position.is_equal_approx(spawn_position)
    )

    await get_tree().process_frame

    var sprite_count := _count_children_of_type(effect, "Sprite2D")
    _check("ghost_count_at_least_three", sprite_count >= 3)
    _check("ghost_count_at_most_five", sprite_count <= 5)
    var first := _first_child_of_type(effect, "Sprite2D") as Sprite2D
    _check("ghost_uses_host_texture", first != null and first.texture == sprite.texture)
    _check("ghost_is_offset", first != null and absf(first.position.x) > 0.0)
    _check(
        "ghost_uses_deferred_position",
        first != null and first.global_position.distance_to(spawn_position) < 120.0
    )
    _check("effect_still_alive_before_fade", is_instance_valid(effect))

    await get_tree().create_timer(0.6).timeout
    _check("effect_auto_freed", not is_instance_valid(effect))

    host.queue_free()
    await get_tree().process_frame

func _test_placeholder_host() -> void:
    var host := Node2D.new()
    host.name = "BareHost"
    add_child(host)
    host.global_position = Vector2(40.0, 50.0)

    var effect := DashAfterimage.spawn(host, Vector2(60.0, 70.0), -1)
    _check("placeholder_spawn_returns_node", effect != null)

    await get_tree().process_frame

    var polygon_count := _count_children_of_type(effect, "Polygon2D")
    _check("placeholder_ghost_count_at_least_three", polygon_count >= 3)

    await get_tree().create_timer(0.6).timeout
    _check("placeholder_effect_auto_freed", not is_instance_valid(effect))

    host.queue_free()
    await get_tree().process_frame

func _count_children_of_type(node: Node, type_name: String) -> int:
    if node == null or not is_instance_valid(node):
        return 0
    var count := 0
    for child in node.get_children():
        if child.get_class() == type_name:
            count += 1
    return count

func _first_child_of_type(node: Node, type_name: String) -> Node:
    if node == null or not is_instance_valid(node):
        return null
    for child in node.get_children():
        if child.get_class() == type_name:
            return child
    return null
