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

    var overlay: Node = null
    for attempt in 20:
        overlay = scene.get_node_or_null("HUD/CombatReadabilityOverlay")
        if overlay != null:
            break
        await get_tree().process_frame
    if player != null and overlay != null:
        var maximum := int(player.get("maximum_health"))
        var low_health := int(float(maximum) * 0.2)
        player.set("current_health", low_health)
        player.emit_signal("health_changed", low_health, maximum)
        var cooldowns: Array = player.get("_slot_cooldowns")
        if cooldowns.size() >= 4:
            cooldowns[0] = 6.4
            cooldowns[1] = 0.0
            cooldowns[2] = 0.0
            cooldowns[3] = 0.0
        await get_tree().create_timer(0.45).timeout
        await _shot("hud_04_low_health_cooldown")
        overlay.call("flash_damage_from_side", 1)
        await get_tree().process_frame
        await _shot("hud_05_damage_from_left")
        overlay.call("flash_damage_from_side", -1)
        await get_tree().process_frame
        await _shot("hud_06_damage_from_right")
        player.set("current_health", maximum)
        player.emit_signal("health_changed", maximum, maximum)
        await get_tree().process_frame

    await _capture_panels()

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
    result.call("show_result", true, "击杀 12 | 金币 340 | 道具 3", {
        "damage_taken": 860,
        "duration_seconds": 307.0,
    })
    await get_tree().process_frame
    await get_tree().process_frame
    await _shot("hud_03_result_victory")

    print("CAPTURE_HUD_DONE")
    get_tree().quit(0)

func _capture_panels() -> void:
    var pause := (load("res://game/scenes/ui/pause_menu.tscn") as PackedScene).instantiate()
    get_tree().root.add_child(pause)
    pause.visible = true
    await get_tree().process_frame
    await get_tree().process_frame
    await _shot("hud_07_pause_menu")
    pause.queue_free()
    await get_tree().process_frame

    var ui_layer := CanvasLayer.new()
    ui_layer.name = "CaptureUILayer"
    ui_layer.layer = 30
    get_tree().root.add_child(ui_layer)

    var settings := (load("res://game/scenes/ui/settings_panel.tscn") as PackedScene).instantiate()
    ui_layer.add_child(settings)
    settings.call("open")
    await get_tree().process_frame
    await get_tree().process_frame
    await _shot("hud_08_settings")
    settings.call("close")
    settings.queue_free()
    await get_tree().process_frame

    var inventory := (load("res://game/scenes/ui/inventory_panel.tscn") as PackedScene).instantiate()
    ui_layer.add_child(inventory)
    await get_tree().process_frame
    inventory.call("open")
    await get_tree().process_frame
    await get_tree().process_frame
    await _shot("hud_09_inventory")
    inventory.call("close")
    inventory.queue_free()
    await get_tree().process_frame

    var shop := (load("res://game/scenes/ui/shop_panel.tscn") as PackedScene).instantiate()
    ui_layer.add_child(shop)
    await get_tree().process_frame
    shop.call("open")
    await get_tree().process_frame
    await get_tree().process_frame
    await _shot("hud_10_shop")
    shop.call("close")
    shop.queue_free()
    await get_tree().process_frame
    ui_layer.queue_free()
    await get_tree().process_frame

func _shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        return
    var path := "res://tests/artifacts/%s.png" % label
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(ProjectSettings.globalize_path(path))
    print("SHOT %s" % label)
