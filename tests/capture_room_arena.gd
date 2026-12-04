extends Node

## Windowed capture: room boundary palisades (left/right), floor surface edge
## and the starting room composition.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

var scene: Node
var rooms: Node
var player: Node

func _ready() -> void:
    await get_tree().process_frame
    scene = BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(1.6).timeout
    rooms = scene.get("room_manager")
    player = scene.get("player")
    if rooms == null or player == null:
        push_error("room capture setup failed")
        get_tree().quit(1)
        return
    var bounds: Vector2 = rooms.call("current_bounds")
    print("ROOM bounds=%s total=%s" % [bounds, rooms.get("total_rooms")])
    await _shot("room_arena_01_start")
    _place_player(Vector2(bounds.x + 150.0, 600.0))
    await get_tree().create_timer(1.3).timeout
    await _shot("room_arena_02_left_wall")
    _place_player(Vector2(bounds.y - 150.0, 600.0))
    await get_tree().create_timer(1.3).timeout
    await _shot("room_arena_03_right_wall")
    _place_player(Vector2((bounds.x + bounds.y) * 0.5, 600.0))
    await get_tree().create_timer(1.3).timeout
    await _shot("room_arena_04_floor_edge")
    print("ROOM_CAPTURE_DONE")
    get_tree().quit(0)

func _place_player(pos: Vector2) -> void:
    player.global_position = pos
    player.velocity = Vector2.ZERO

func _shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        push_error("no viewport image for " + label)
        return
    var dir := ProjectSettings.globalize_path("res://tests/artifacts")
    DirAccess.make_dir_recursive_absolute(dir)
    var path := dir.path_join("%s.png" % label)
    image.save_png(path)
    print("SHOT %s" % path)
