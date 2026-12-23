extends Node

## Diagnostic: capture the lower third with the HUD hidden so the ground band
## (GroundFill / GroundTile / GroundShade / DepthFloor) can be judged on its own.

func _ready() -> void:
    await get_tree().process_frame
    var packed: PackedScene = load("res://game/scenes/environment/test_plain.tscn")
    var scene: Node = packed.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(0.8).timeout
    var hud := scene.get_node_or_null("GameHUD")
    if hud == null:
        for child in scene.get_children():
            if str(child.name).contains("HUD"):
                hud = child
                break
    if hud != null:
        hud.visible = false
    for variant in ["all", "no_shade", "no_fill", "no_depth"]:
        var root := scene.get_node_or_null("ParallaxRoot")
        if root == null:
            for child in scene.get_children():
                var found := child.get_node_or_null("ParallaxRoot")
                if found != null:
                    root = found
                    break
        if root != null:
            _show(root, "GroundFill", variant != "no_fill")
            _show(root, "GroundShade", variant != "no_shade")
            _show(root, "GroundTile", variant != "no_fill")
            _show(root, "GroundSeam", variant != "no_shade")
        _show(scene, "DepthFloor", variant != "no_depth")
        await get_tree().create_timer(0.3).timeout
        await RenderingServer.frame_post_draw
        var image := get_viewport().get_texture().get_image()
        var path := ProjectSettings.globalize_path("res://tests/artifacts/ground_%s.png" % variant)
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
        image.save_png(path)
        print("SHOT ground_%s" % variant)
    get_tree().quit(0)

func _show(parent: Node, node_name: String, want_visible: bool) -> void:
    var node := parent.get_node_or_null(node_name)
    if node is CanvasItem:
        (node as CanvasItem).visible = want_visible
