extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)
    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter3")
    scene.set("level_id", "c3_boss")
    scene.set("level_type", "boss")
    scene.set("objective_type", "boss")
    scene.set("is_boss_level", true)
    scene.set("difficulty", 5)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().physics_frame
    await get_tree().physics_frame
    scene.call("_spawn_boss")
    var player: Node = scene.get("player")
    if player != null:
        player.global_position = Vector2(1180, 520)
    for i in range(30):
        await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(ProjectSettings.globalize_path("res://tests/artifacts/duo_boss.png"))
    print("SHOT duo_boss bosses=", (scene.get("_boss_nodes") as Array).size())
    get_tree().quit(0)
