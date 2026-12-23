extends Node

## Diagnostic: hold W then S in a real campaign room and capture the frame after
## each, so we can see whether depth movement is visible to the player rather
## than only changing a variable.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

func _ready() -> void:
    await get_tree().process_frame
    if DisplayServer.get_name() == "headless":
        print("RESULT skipped_headless=1")
        get_tree().quit(0)
        return
    GameState.selected_character = "guanyu"
    if GameState.run_seed == 0:
        GameState.begin_run()
    var scene: Node = BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_village")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(1.2).timeout
    var player: Node = scene.get("player")
    print("LANE start depth=%.1f pos=%s" % [float(player.get("depth_offset")), str(player.global_position)])
    await _shot("lane_0_start")

    await _hold(KEY_W, 0.55)
    print("LANE after W depth=%.1f sprite_y=%.1f" % [
        float(player.get("depth_offset")), float(player.get_node("Sprite2D").position.y)])
    await _shot("lane_1_back")

    await _hold(KEY_S, 1.1)
    print("LANE after S depth=%.1f sprite_y=%.1f" % [
        float(player.get("depth_offset")), float(player.get_node("Sprite2D").position.y)])
    await _shot("lane_2_front")

    await _hold(KEY_D, 0.4)
    await _hold(KEY_S, 0.5)
    print("LANE end depth=%.1f pos=%s" % [float(player.get("depth_offset")), str(player.global_position)])
    await _shot("lane_3_mixed")
    get_tree().quit(0)

func _hold(key: int, seconds: float) -> void:
    var down := InputEventKey.new()
    down.physical_keycode = key
    down.keycode = key
    down.pressed = true
    Input.parse_input_event(down)
    await get_tree().create_timer(seconds).timeout
    var up := InputEventKey.new()
    up.physical_keycode = key
    up.keycode = key
    up.pressed = false
    Input.parse_input_event(up)
    await get_tree().create_timer(0.25).timeout

func _shot(label: String) -> void:
    await get_tree().create_timer(0.2).timeout
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(ProjectSettings.globalize_path("res://tests/artifacts/%s.png" % label))
    print("SHOT %s" % label)
