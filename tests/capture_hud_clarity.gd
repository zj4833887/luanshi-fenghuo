extends Node

## Windowed capture for the HUD clarity pass: room progress chip, live
## skill/rage dock, solo downed countdown, and the classic result panel.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const RESULT_SCREEN := preload("res://game/scenes/ui/result_screen.tscn")

func _ready() -> void:
    await get_tree().process_frame
    GameState.selected_character = "guanyu"
    if GameState.run_seed == 0:
        GameState.begin_run()

    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(1.2).timeout

    var spawner := scene.get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.set_physics_process(false)
    for enemy in get_tree().get_nodes_in_group("enemies"):
        enemy.queue_free()
    await get_tree().create_timer(0.2).timeout

    var player: Node = scene.get("player")
    if player != null:
        player.set("rage", 68)
    await get_tree().process_frame
    await _shot("hud_01_room_progress")

    if player != null:
        player.set("current_health", 0)
        player.call("begin_downed_authority", 3.0)
        await get_tree().process_frame
        await get_tree().process_frame
        await _shot("hud_02_downed_solo")

    var hud := scene.get_node_or_null("HUD") as CanvasLayer
    if hud != null:
        hud.visible = false
    var result := RESULT_SCREEN.instantiate()
    get_tree().root.add_child(result)
    result.call("show_result", true, "击杀 12 | 金币 340 | 道具 3")
    await get_tree().process_frame
    await get_tree().process_frame
    await _shot("hud_03_result_victory")

    print("CAPTURE_HUD_DONE")
    get_tree().quit(0)

func _shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        return
    var path := "res://tests/artifacts/%s.png" % label
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(ProjectSettings.globalize_path(path))
    print("SHOT %s" % label)
