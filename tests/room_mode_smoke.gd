extends Node

## Verifies room-by-room mode: walls fence the arena, clearing a room shifts
## the battlefield, and falling out of the world rescues the player.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

var checks: Array[String] = []
var failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().physics_frame

    var rooms: Node = scene.get("room_manager")
    _check("room_manager_created", rooms != null)
    if rooms == null:
        _finish()
        return
    var total: int = rooms.get("total_rooms")
    _check("multiple_rooms", total >= 2)
    _check("starts_room_zero", int(rooms.get("current_room")) == 0)
    _check("walls_exist", scene.get_node_or_null("RoomWall_left") != null
        and scene.get_node_or_null("RoomWall_right") != null)
    _check("transition_overlay", scene.get_node_or_null("RoomTransitionLayer/Fade") != null)

    var left_wall: Node = scene.get_node_or_null("RoomWall_left")
    var palisade: Node = left_wall.get_node_or_null("Palisade") if left_wall != null else null
    _check("palisade_has_banner", palisade != null
        and palisade.get_node_or_null("Banner") != null)
    _check("palisade_has_torch", palisade != null
        and palisade.get_node_or_null("TorchLight") != null)
    _check("palisade_at_least_300px", _palisade_height(palisade) >= 300.0)

    var ground: Node = scene.get_node_or_null("Ground")
    var surface: Node = ground.get_node_or_null("SurfaceHighlight") if ground != null else null
    _check("floor_surface_highlight", surface is Polygon2D
        and (surface as Polygon2D).polygon.size() == 4)

    var player: Node = scene.get("player")
    _check("player_spawned", player != null)

    # Fall rescue: drop the player far below the floor and expect a teleport back.
    player.global_position = Vector2(700, 1200)
    await get_tree().physics_frame
    await get_tree().physics_frame
    _check("fall_rescued", player.global_position.y < 700.0)

    # Room clamp: spawn positions must stay inside the current room.
    var bounds: Vector2 = rooms.call("current_bounds")
    var clamped: Vector2 = rooms.call("clamp_position", Vector2(bounds.y + 900.0, 500.0))
    _check("spawn_clamped_inside_room", clamped.x < bounds.y)
    _check_props_reachable(bounds)

    # Simulate clearing every wave: each clear should advance exactly one room.
    var director: Node = scene.get("wave_director")
    _check("director_present", director != null)
    var expected_room := 0
    for index in total - 1:
        director.wave_cleared.emit(index, total)
        _check("transition_started_%d" % index, bool(rooms.get("is_transitioning")))
        await get_tree().create_timer(0.4).timeout
        var fade := scene.get_node_or_null("RoomTransitionLayer/Fade") as ColorRect
        _check("fade_covers_screen_%d" % index,
            fade != null and fade.visible and fade.color.a > 0.5)
        await get_tree().create_timer(0.6).timeout
        await get_tree().physics_frame
        expected_room += 1
        _check("room_advanced_%d" % index, int(rooms.get("current_room")) == expected_room)
        var new_bounds: Vector2 = rooms.call("current_bounds")
        _check("player_in_new_room_%d" % index,
            player.global_position.x >= new_bounds.x
            and player.global_position.x <= new_bounds.y)

    _check("last_room_reached", bool(rooms.call("is_last_room")))
    var fade_end := scene.get_node_or_null("RoomTransitionLayer/Fade") as ColorRect
    _check("fade_cleared", fade_end != null and not fade_end.visible)
    var last_bounds: Vector2 = rooms.call("current_bounds")
    _check_props_reachable(last_bounds)
    _finish()

func _check_props_reachable(bounds: Vector2) -> void:
    var total_props := 0
    var reachable := 0
    for node in get_tree().get_nodes_in_group("world_props"):
        if not is_instance_valid(node) or not node is Node2D:
            continue
        total_props += 1
        var pos: Vector2 = (node as Node2D).global_position
        if pos.x > bounds.x + 40.0 and pos.x < bounds.y - 40.0:
            reachable += 1
    _check("props_present", total_props > 0)
    _check("props_inside_room", total_props == reachable)

func _palisade_height(palisade: Node) -> float:
    if palisade == null:
        return 0.0
    var tallest := 0.0
    for child in palisade.get_children():
        if not (child is Polygon2D):
            continue
        var points: PackedVector2Array = (child as Polygon2D).polygon
        if points.is_empty():
            continue
        var min_y := INF
        var max_y := -INF
        for point in points:
            min_y = minf(min_y, point.y)
            max_y = maxf(max_y, point.y)
        tallest = maxf(tallest, max_y - min_y)
    return tallest

func _check(name: String, condition: bool) -> void:
    checks.append("%s:%s" % [name, "PASS" if condition else "FAIL"])
    if not condition:
        failed += 1
        push_error("CHECK FAILED: " + name)

func _finish() -> void:
    print("RESULT ", " ".join(checks))
    print("RESULT failed=%d" % failed)
    get_tree().quit(0 if failed == 0 else 1)
