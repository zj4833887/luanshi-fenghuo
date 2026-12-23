extends Node

## Diagnostic capture: real battle scene with a two-player host-authority
## downed/revive in progress, so the store screenshot shows the actual revive UI.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const PLAYER := preload("res://game/scenes/characters/player.tscn")

func _ready() -> void:
    await get_tree().process_frame
    print("CAPTURE_REVIVE step=start")
    Progression.unlocked_chapters = [
        "chapter1", "chapter2", "chapter3", "chapter4", "chapter5",
        "hidden_nazhong", "hidden_beimang",
    ]
    GameState.selected_character = "guanyu"
    GameState.run_seed = 20261218
    GameState.cycle_count = 1
    GameState.begin_run(GameState.run_seed)
    BattleAuthority.setup_host()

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
    print("CAPTURE_REVIVE step=scene_added")
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().process_frame
    print("CAPTURE_REVIVE step=frames_ready")

    var spawner := scene.get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.set_physics_process(false)
        spawner.set_process(false)
    for property_name in ["wave_director", "objective_manager"]:
        var node = scene.get(property_name) if property_name in scene else null
        if node != null and is_instance_valid(node):
            node.set_process(false)
            node.set_physics_process(false)
    for group_name in ["enemies", "item_pickups"]:
        for node in get_tree().get_nodes_in_group(group_name):
            if is_instance_valid(node):
                node.queue_free()
    var hud := scene.get_node_or_null("HUD")
    if hud != null:
        var dialogue = hud.get("dialogue_layer")
        if dialogue != null and is_instance_valid(dialogue):
            dialogue.call("skip")
    await get_tree().process_frame

    var local_player := scene.get("player") as Node2D
    if local_player == null:
        local_player = get_tree().get_first_node_in_group("players") as Node2D
    if local_player == null:
        print("CAPTURE_REVIVE_NO_PLAYER")
        get_tree().quit(1)
        return
    print("CAPTURE_REVIVE step=player_found")
    local_player.set("gravity", 0.0)
    local_player.global_position = Vector2(760.0, 610.0)

    var local_owner := int(local_player.get("network_owner_id"))
    var teammate_id := 2 if local_owner != 2 else 3
    var teammate := PLAYER.instantiate()
    get_tree().root.add_child(teammate)
    teammate.global_position = local_player.global_position + Vector2(72.0, 0.0)
    teammate.set("gravity", 0.0)
    teammate.call("setup_network_owner", teammate_id, false)
    await get_tree().process_frame
    await get_tree().process_frame

    BattleAuthority.request_player_damage(local_owner, 999999, local_player.global_position)
    await get_tree().create_timer(0.3).timeout
    print("CAPTURE_REVIVE step=downed=%s" % str(local_player.get("is_downed")))
    BattleAuthority.request_revive(teammate_id, local_owner, true)
    var waited := 0.0
    while waited < 4.0 and float(local_player.get("revive_progress")) < 0.52:
        await get_tree().create_timer(0.05).timeout
        waited += 0.05
    print("CAPTURE_REVIVE step=wait_done progress=%.2f" % float(local_player.get("revive_progress")))
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        print("CAPTURE_REVIVE_NO_IMAGE")
        get_tree().quit(1)
        return
    DirAccess.make_dir_recursive_absolute(
        ProjectSettings.globalize_path("res://tests/artifacts")
    )
    image.save_png(ProjectSettings.globalize_path("res://tests/artifacts/revive.png"))
    print("SHOT revive progress=%.2f" % float(local_player.get("revive_progress")))
    get_tree().quit(0)
