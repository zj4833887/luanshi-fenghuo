extends Node

## Windowed capture for the hex augment UI: the in-battle three-card offer,
## the persistent HUD strip after a pick, and a silver/gold/prismatic rarity
## showcase card row.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const HexDatabase := preload("res://game/scripts/combat/hex_database.gd")

func _ready() -> void:
    await get_tree().process_frame
    GameSettings.set_language("zh")
    Progression.unlocked_chapters.assign(["chapter1", "chapter2", "chapter3"])
    Progression.chapter_layer_progress.clear()
    GameState.selected_character = "guanyu"
    GameState.selected_difficulty = 2
    RunState.begin_run()

    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    scene.set("run_seed", 4242)
    scene.set("map_layer", 0)
    scene.set("force_hex_choice_for_test", true)
    scene.set("force_pacing_for_test", true)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    for _i in 16:
        await get_tree().physics_frame
    await _capture("hex_01_stage_offer")

    var panel: Node = scene.get("_hex_panel")
    if panel != null:
        panel.call("choose_index", 0)
    for _i in 40:
        await get_tree().physics_frame
    await _capture("hex_02_hud_bar")

    if panel != null:
        var showcase: Array = [
            HexDatabase.hexes_by_rarity("silver")[0],
            HexDatabase.hexes_by_rarity("gold")[0],
            HexDatabase.hexes_by_rarity("prismatic")[0],
        ]
        panel.call("open", showcase, "银 / 金 / 棱彩 · 稀有度预览")
        await _capture("hex_03_rarity_showcase")
    RunState.end_run()
    print("CAPTURE_HEX_DONE")
    get_tree().quit(0)

func _capture(label: String) -> void:
    for _i in 5:
        await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        return
    DirAccess.make_dir_recursive_absolute(
        ProjectSettings.globalize_path("res://tests/artifacts")
    )
    image.save_png(ProjectSettings.globalize_path("res://tests/artifacts/%s.png" % label))
    print("SHOT %s" % label)
