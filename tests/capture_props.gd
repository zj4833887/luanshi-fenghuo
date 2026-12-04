extends Node

const PropDirector := preload("res://game/scripts/combat/prop_director.gd")

func _ready() -> void:
    await get_tree().process_frame
    var packed: PackedScene = load("res://game/scenes/environment/test_plain.tscn")
    var scene: Node = packed.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(0.5).timeout
    var types := ["chest", "shrine", "war_drum", "gambling", "furnace", "blood_altar", "shop"]
    for index in range(types.size()):
        var prop: Node = PropDirector.instantiate_prop(types[index])
        scene.add_child(prop)
        prop.global_position = Vector2(360.0 + index * 165.0, 628.0)
    await get_tree().create_timer(0.4).timeout
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    var path := ProjectSettings.globalize_path("res://tests/artifacts/props_in_game.png")
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(path)
    print("SHOT props_in_game")
    get_tree().quit(0)
