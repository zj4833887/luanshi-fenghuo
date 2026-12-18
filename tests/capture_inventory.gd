extends Node

## Diagnostic capture: opens the real inventory panel over an in-game battle
## scene with a mixed-rarity item loadout and gold for the loot/store screenshot.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const ItemDatabase := preload("res://game/scripts/item_database.gd")
const SHOWCASE_ITEMS := ["G05", "W05", "H04", "F03", "E04", "R06", "T03", "C02"]

func _ready() -> void:
    await get_tree().process_frame
    Progression.unlocked_chapters = [
        "chapter1", "chapter2", "chapter3", "chapter4", "chapter5",
        "hidden_nazhong", "hidden_beimang",
    ]
    GameState.selected_character = "guanyu"
    GameState.run_seed = 20261218
    GameState.cycle_count = 1
    GameState.begin_run(GameState.run_seed)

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
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().process_frame

    var spawner := scene.get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.set_physics_process(false)
        spawner.set_process(false)
    for property_name in ["wave_director", "objective_manager"]:
        var node = scene.get(property_name) if property_name in scene else null
        if node != null and is_instance_valid(node):
            node.set_process(false)
            node.set_physics_process(false)
    for group_name in ["enemies"]:
        for node in get_tree().get_nodes_in_group(group_name):
            if is_instance_valid(node):
                node.queue_free()
    var hud := scene.get_node_or_null("HUD")
    if hud != null:
        var dialogue = hud.get("dialogue_layer")
        if dialogue != null and is_instance_valid(dialogue):
            dialogue.call("skip")
    await get_tree().create_timer(0.8).timeout

    var player = scene.get("player")
    if player == null:
        player = get_tree().get_first_node_in_group("players")
    if player == null:
        print("CAPTURE_INVENTORY_NO_PLAYER")
        get_tree().quit(1)
        return
    for raw_id in SHOWCASE_ITEMS:
        var item := ItemDatabase.get_item(str(raw_id))
        if item.is_empty():
            continue
        if player.has_method("receive_authority_item"):
            player.call("receive_authority_item", item)
    player.set("gold", 320)
    if player.has_signal("gold_changed"):
        player.emit_signal("gold_changed", 320)
    var panel := scene.get_node_or_null("HUD/InventoryPanel")
    if panel == null:
        print("CAPTURE_INVENTORY_NO_PANEL")
        get_tree().quit(1)
        return
    panel.call("set_player", player)
    panel.call("open")
    await get_tree().create_timer(0.4).timeout
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        print("CAPTURE_INVENTORY_NO_IMAGE")
        get_tree().quit(1)
        return
    DirAccess.make_dir_recursive_absolute(
        ProjectSettings.globalize_path("res://tests/artifacts")
    )
    image.save_png(ProjectSettings.globalize_path("res://tests/artifacts/inventory.png"))
    print("SHOT inventory items=%d" % int(player.get("items").size()))
    get_tree().quit(0)
