extends Node

## Windowed capture of the 0.9s room change: fade out, full black swap,
## fade back in on the next room.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

var scene: Node
var rooms: Node
var director: Node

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
    await get_tree().create_timer(1.4).timeout
    rooms = scene.get("room_manager")
    director = scene.get("wave_director")
    if rooms == null or director == null:
        push_error("transition capture setup failed")
        get_tree().quit(1)
        return
    var total: int = rooms.get("total_rooms")
    print("TRANSITION total=%d start_room=%d" % [total, rooms.get("current_room")])
    await _shot("room_transition_01_before")
    director.wave_cleared.emit(0, total)
    print("TRANSITION started=%s" % rooms.get("is_transitioning"))
    await get_tree().create_timer(0.18).timeout
    await _shot("room_transition_02_fade_out")
    await get_tree().create_timer(0.27).timeout
    await _shot("room_transition_03_black_swap")
    await get_tree().create_timer(0.25).timeout
    await _shot("room_transition_04_fade_in")
    await get_tree().create_timer(0.4).timeout
    await _shot("room_transition_05_next_room")
    print("TRANSITION end_room=%d transitioning=%s" % [
        rooms.get("current_room"), rooms.get("is_transitioning")
    ])
    print("ROOM_TRANSITION_CAPTURE_DONE")
    get_tree().quit(0)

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
