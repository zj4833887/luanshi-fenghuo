extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

func _ready() -> void:
    await get_tree().process_frame
    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_boss")
    scene.set("level_type", "boss")
    scene.set("objective_type", "boss")
    scene.set("is_boss_level", true)
    scene.set("difficulty", 3)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().physics_frame
    await get_tree().physics_frame
    scene.call("_spawn_boss")
    var player: Node = scene.get("player")
    if player != null:
        player.global_position = Vector2(1150, 520)
    for i in range(24):
        await get_tree().process_frame
    var hud := scene.get_node_or_null("HUD")
    if hud != null:
        var dialogue_layer = hud.get("dialogue_layer")
        if dialogue_layer != null and is_instance_valid(dialogue_layer):
            dialogue_layer.call("skip")
    await get_tree().process_frame
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(ProjectSettings.globalize_path("res://tests/artifacts/boss_single.png"))
    print("SHOT boss_single")
    get_tree().quit(0)

