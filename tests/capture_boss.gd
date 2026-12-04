extends Node

func _ready() -> void:
    await get_tree().process_frame
    var packed: PackedScene = load("res://game/scenes/environment/test_plain.tscn")
    var scene: Node = packed.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_boss")
    scene.set("level_type", "boss")
    scene.set("is_boss_level", true)
    scene.set("difficulty", 3)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(0.8).timeout
    scene.call("_spawn_boss")
    await get_tree().create_timer(0.8).timeout
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    var path := ProjectSettings.globalize_path("res://tests/artifacts/boss_battle.png")
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(path)
    print("SHOT boss_battle")
    get_tree().quit(0)
