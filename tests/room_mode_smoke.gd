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

    # Simulate clearing every wave: each clear should advance exactly one room.
    var director: Node = scene.get("wave_director")
    _check("director_present", director != null)
    var expected_room := 0
    for index in total - 1:
        director.wave_cleared.emit(index, total)
        _check("transition_started_%d" % index, bool(rooms.get("is_transitioning")))
        await get_tree().create_timer(1.0).timeout
        await get_tree().physics_frame
        expected_room += 1
        _check("room_advanced_%d" % index, int(rooms.get("current_room")) == expected_room)
        var new_bounds: Vector2 = rooms.call("current_bounds")
        _check("player_in_new_room_%d" % index,
            player.global_position.x >= new_bounds.x
            and player.global_position.x <= new_bounds.y)

    _check("last_room_reached", bool(rooms.call("is_last_room")))
    _finish()

func _check(name: String, condition: bool) -> void:
    checks.append("%s:%s" % [name, "PASS" if condition else "FAIL"])
    if not condition:
        failed += 1
        push_error("CHECK FAILED: " + name)

func _finish() -> void:
    print("RESULT ", " ".join(checks))
    print("RESULT failed=%d" % failed)
    get_tree().quit(0 if failed == 0 else 1)
