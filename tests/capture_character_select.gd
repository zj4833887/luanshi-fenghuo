extends Node

func _ready() -> void:
    await get_tree().process_frame
    var packed: PackedScene = load("res://game/scenes/menus/character_select.tscn")
    var scene := packed.instantiate()
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    for index in range(4):
        await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    var path := ProjectSettings.globalize_path("res://tests/artifacts/character_select.png")
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(path)
    print("SHOT character_select")
    get_tree().quit(0)
