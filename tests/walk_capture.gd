extends Node

func _ready() -> void:
    await get_tree().process_frame
    Progression.unlocked_chapters = ["chapter1", "chapter2", "chapter3", "chapter4", "chapter5", "hidden_nazhong", "hidden_beimang"]
    Progression.chapter_layer_progress.clear()
    GameState.selected_character = "guanyu"
    if GameState.run_seed == 0:
        GameState.begin_run()
    var packed: PackedScene = load("res://game/scenes/menus/chapter_select.tscn")
    var scene := packed.instantiate()
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    for i in range(6):
        await get_tree().process_frame
    await RenderingServer.frame_post_draw
    _shot("walk_01_chapter")
    var buttons := _find_buttons(scene)
    print("CHAPTER_BUTTONS ", buttons.size())
    for b in buttons:
        print("  BTN ", b.text)
    if buttons.size() > 0:
        buttons[0].pressed.emit()
    for i in range(12):
        await get_tree().process_frame
    await get_tree().create_timer(0.4).timeout
    await RenderingServer.frame_post_draw
    _shot("walk_02_map")
    var map := get_tree().current_scene
    print("CURRENT ", map.name if map else "null")
    if map != null:
        var mb := _find_buttons(map)
        print("MAP_BUTTONS ", mb.size())
        for b in mb:
            print("  MAPBTN ", b.text.replace("\n", " | "))
        if mb.size() > 0:
            mb[0].pressed.emit()
        for i in range(20):
            await get_tree().process_frame
        await get_tree().create_timer(1.0).timeout
        await RenderingServer.frame_post_draw
        _shot("walk_03_battle")
        var battle := get_tree().current_scene
        print("BATTLE ", battle.name if battle else "null")
        if battle != null:
            print("  player=", battle.get("player"))
            print("  enemies=", get_tree().get_nodes_in_group("enemies").size())
            print("  hud=", battle.get_node_or_null("HUD"))
            await get_tree().create_timer(2.0).timeout
            await RenderingServer.frame_post_draw
            _shot("walk_04_battle_later")
            print("  enemies_later=", get_tree().get_nodes_in_group("enemies").size())
    get_tree().quit(0)

func _shot(name: String) -> void:
    var image := get_viewport().get_texture().get_image()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(ProjectSettings.globalize_path("res://tests/artifacts/%s.png" % name))
    print("SHOT ", name)

func _find_buttons(root: Node) -> Array:
    var result := []
    if root == null:
        return result
    for child in root.get_children():
        if child is Button and not child.disabled:
            result.append(child)
        result.append_array(_find_buttons(child))
    return result
