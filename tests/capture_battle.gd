extends Node

## Boots a battle level, lets it settle, and writes a few PNG captures so the
## visuals can be reviewed without a human at the keyboard.

const CHAPTER_SELECT := preload("res://game/scenes/menus/chapter_select.tscn")

func _ready() -> void:
    await get_tree().process_frame
    Progression.unlocked_chapters = ["chapter1", "chapter2", "chapter3", "chapter4", "chapter5", "hidden_nazhong", "hidden_beimang"]
    Progression.chapter_layer_progress.clear()
    GameState.selected_character = "guanyu"
    if GameState.run_seed == 0:
        GameState.begin_run()

    var chapter_screen := CHAPTER_SELECT.instantiate()
    get_tree().root.add_child(chapter_screen)
    get_tree().current_scene = chapter_screen
    await get_tree().process_frame
    await get_tree().process_frame
    await _shot("01_chapter_select")

    var buttons := _find_buttons(chapter_screen)
    if buttons.is_empty():
        get_tree().quit(1)
        return
    buttons[0].pressed.emit()
    await get_tree().create_timer(0.4).timeout
    await _shot("02_campaign_map")

    var map := get_tree().current_scene
    var map_buttons := _find_buttons(map)
    if map_buttons.is_empty():
        get_tree().quit(1)
        return
    map_buttons[0].pressed.emit()
    await get_tree().create_timer(1.2).timeout
    _dismiss_dialogue()
    await _shot("03_battle_idle")

    var player := get_tree().get_first_node_in_group("players")
    if player != null:
        for step in 8:
            Input.action_press("move_right")
            await get_tree().create_timer(0.12).timeout
        Input.action_release("move_right")
        await get_tree().create_timer(0.1).timeout
        await _shot("04_battle_walk")
        Input.action_press("attack")
        await get_tree().create_timer(0.05).timeout
        Input.action_release("attack")
        await get_tree().create_timer(0.08).timeout
        await _shot("05_battle_attack")
        await get_tree().create_timer(0.6).timeout
        await _shot("06_battle_after")

    print("CAPTURE_DONE")
    get_tree().quit(0)

func _shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        return
    var path := "res://tests/artifacts/%s.png" % label
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(ProjectSettings.globalize_path(path))
    print("SHOT %s" % label)

func _dismiss_dialogue() -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var hud := scene.get_node_or_null("HUD")
    if hud == null:
        return
    var dialogue_layer = hud.get("dialogue_layer")
    if dialogue_layer != null and is_instance_valid(dialogue_layer):
        dialogue_layer.call("skip")

func _find_buttons(node: Node) -> Array[Button]:
    var found: Array[Button] = []
    for child in node.get_children():
        if child is Button:
            found.append(child)
        found.append_array(_find_buttons(child))
    return found
