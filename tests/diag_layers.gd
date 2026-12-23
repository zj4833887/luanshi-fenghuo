extends Node

## Diagnostic only: renders the battle scene with individual systems muted so a
## visual artifact can be attributed to one node. Not part of the smoke suite.

const VARIANTS := [
    {"name": "diag_all", "hide": []},
    {"name": "diag_no_torch", "hide": ["TorchLight"]},
    {"name": "diag_no_palisade", "hide": ["Palisade"]},
    {"name": "diag_no_dressing", "hide": ["DepthDressing"]},
    {"name": "diag_no_floor", "hide": ["DepthFloor"]},
    {"name": "diag_no_tile", "hide": ["GroundTile"]},
    {"name": "diag_no_fill", "hide": ["GroundFill"]},
    {"name": "diag_no_seam", "hide": ["GroundSeam"]},
    {"name": "diag_no_lip", "hide": ["SurfaceLip"]},
    {"name": "diag_no_near", "hide": ["Layer_Near"]},
    {"name": "diag_no_env", "hide": ["WorldEnvironment"]},
]

func _ready() -> void:
    await get_tree().process_frame
    var packed: PackedScene = load("res://game/scenes/environment/test_plain.tscn")
    for variant in VARIANTS:
        var scene: Node = packed.instantiate()
        scene.set("chapter_id", "chapter1")
        scene.set("level_id", "c1_camp")
        get_tree().root.add_child(scene)
        get_tree().current_scene = scene
        await get_tree().create_timer(0.45).timeout
        var hidden: Array = variant["hide"]
        for node_name in hidden:
            _hide_named(scene, str(node_name))
        await get_tree().create_timer(0.25).timeout
        await RenderingServer.frame_post_draw
        var image := get_viewport().get_texture().get_image()
        var path := ProjectSettings.globalize_path(
            "res://tests/artifacts/%s.png" % str(variant["name"])
        )
        DirAccess.make_dir_recursive_absolute(
            ProjectSettings.globalize_path("res://tests/artifacts")
        )
        image.save_png(path)
        print("SHOT %s" % str(variant["name"]))
        scene.queue_free()
        await get_tree().process_frame
    get_tree().quit(0)

func _hide_named(node: Node, target: String) -> void:
    if node.name == target:
        if node is CanvasItem:
            (node as CanvasItem).visible = false
        elif node is Light2D:
            (node as Light2D).enabled = false
        return
    for child in node.get_children():
        _hide_named(child, target)
