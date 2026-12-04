extends Node

## Diagnostic only: one idle frame per chapter so the lighting/grade changes can
## be compared across all nine background sets without playing each level.

const LEVELS := [
    {"chapter": "chapter1", "level": "c1_camp"},
    {"chapter": "chapter2", "level": "c2_hulao"},
    {"chapter": "chapter3", "level": "c3_wuchao"},
    {"chapter": "chapter4", "level": "c4_water"},
    {"chapter": "chapter5", "level": "c5_jiange"},
    {"chapter": "hidden_nazhong", "level": "n1_poison"},
    {"chapter": "hidden_beimang", "level": "b1_mix"},
]

func _ready() -> void:
    await get_tree().process_frame
    for entry in LEVELS:
        var scene: Node = load("res://game/scenes/environment/test_plain.tscn").instantiate()
        scene.set("chapter_id", str(entry["chapter"]))
        scene.set("level_id", str(entry["level"]))
        get_tree().root.add_child(scene)
        get_tree().current_scene = scene
        await get_tree().create_timer(0.9).timeout
        await RenderingServer.frame_post_draw
        var image := get_viewport().get_texture().get_image()
        var path := ProjectSettings.globalize_path(
            "res://tests/artifacts/ch_%s.png" % str(entry["chapter"])
        )
        image.save_png(path)
        print("SHOT %s" % str(entry["chapter"]))
        scene.queue_free()
        await get_tree().process_frame
    get_tree().quit(0)
