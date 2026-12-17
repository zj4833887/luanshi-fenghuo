extends Node

## Diagnostic capture: shows a single 军需铺 next to the player so its silhouette
## can be reviewed in isolation from the random prop scatter.

const PropDirector := preload("res://game/scripts/combat/prop_director.gd")

func _ready() -> void:
    await get_tree().process_frame
    var packed: PackedScene = load("res://game/scenes/environment/test_plain.tscn")
    var scene: Node = packed.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(0.6).timeout

    for prop in get_tree().get_nodes_in_group("world_props"):
        prop.queue_free()
    await get_tree().process_frame

    var player := get_tree().get_first_node_in_group("players") as Node2D
    var anchor := player.global_position if player != null else Vector2(900.0, 628.0)
    var shop: Node = PropDirector.instantiate_prop("shop")
    scene.add_child(shop)
    shop.global_position = anchor + Vector2(170.0, 0.0)
    await get_tree().create_timer(0.5).timeout
    var hud := scene.get_node_or_null("HUD")
    if hud != null:
        var dialogue_layer = hud.get("dialogue_layer")
        if dialogue_layer != null and is_instance_valid(dialogue_layer):
            dialogue_layer.call("skip")
    await get_tree().process_frame
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    var path := ProjectSettings.globalize_path("res://tests/artifacts/shop_in_game.png")
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(path)
    print("SHOT shop_in_game")
    get_tree().quit(0)
