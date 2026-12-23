extends Node

## v10 P0/P1 acceptance captures: zhangfei/huaxiong in battle, elite_general
## with the four affix overlays, character-select portraits and dialogue
## portraits. Run windowed (not --headless):
##   godot_console.exe --path . res://tests/capture_v10_art.tscn

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const ENEMY_SCENE := preload("res://game/scenes/enemies/enemy.tscn")
const ENEMY_AFFIX := preload("res://game/scripts/enemies/enemy_affix.gd")
const CHARACTER_SELECT := preload("res://game/scenes/menus/character_select.tscn")

func _ready() -> void:
    await get_tree().process_frame
    Progression.unlocked_chapters = ["chapter1", "chapter2", "chapter3", "chapter4", "chapter5", "hidden_nazhong", "hidden_beimang"]
    GameState.selected_character = "zhangfei"
    if GameState.run_seed == 0:
        GameState.begin_run()
    var scene := await _open_battle("zhangfei")
    await _stage_affix_lineup(scene)
    await _shot("v10_01_zhangfei_elite_lineup")
    scene.queue_free()
    await get_tree().create_timer(0.2).timeout

    var huaxiong := await _open_battle("huaxiong")
    await _stage_plain_enemies(huaxiong)
    await _shot("v10_02_huaxiong_battle")
    huaxiong.queue_free()
    await get_tree().create_timer(0.2).timeout

    var select := CHARACTER_SELECT.instantiate()
    get_tree().root.add_child(select)
    get_tree().current_scene = select
    for i in 6:
        await get_tree().process_frame
    await _shot("v10_03_character_select")
    select.queue_free()
    await get_tree().create_timer(0.2).timeout

    var dialogue := BATTLE.instantiate()
    var hud_script := load("res://game/scripts/game_hud.gd") as GDScript
    if hud_script != null:
        hud_script._seen_dialogue_triggers.clear()
    dialogue.set("chapter_id", "chapter1")
    dialogue.set("level_id", "c1_boss")
    dialogue.set("level_type", "boss")
    dialogue.set("objective_type", "boss")
    dialogue.set("is_boss_level", true)
    dialogue.set("difficulty", 3)
    dialogue.set("selected_character", "guanyu")
    get_tree().root.add_child(dialogue)
    get_tree().current_scene = dialogue
    for attempt in 240:
        await get_tree().process_frame
        var hud := dialogue.get_node_or_null("HUD")
        if hud != null and bool(hud.call("is_dialogue_playing")):
            break
    await get_tree().create_timer(0.3).timeout
    await _shot("v10_04_dialogue_portrait")
    _dismiss_dialogue(dialogue)
    await get_tree().create_timer(0.3).timeout
    dialogue.call("_spawn_boss")
    await get_tree().create_timer(1.0).timeout
    await _shot("v10_05_boss_hud")
    print("CAPTURE_V10_DONE")
    get_tree().quit(0)

func _dismiss_dialogue(scene: Node) -> void:
    var hud := scene.get_node_or_null("HUD")
    if hud == null:
        return
    var dialogue_layer = hud.get("dialogue_layer")
    if dialogue_layer != null and is_instance_valid(dialogue_layer):
        dialogue_layer.call("skip")

func _open_battle(character_id: String) -> Node:
    GameState.selected_character = character_id
    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", character_id)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(1.2).timeout
    _dismiss_dialogue(scene)
    await get_tree().create_timer(0.15).timeout
    var spawner := scene.get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.set_physics_process(false)
    for enemy in get_tree().get_nodes_in_group("enemies"):
        enemy.queue_free()
    await get_tree().create_timer(0.2).timeout
    var player: Node2D = scene.get("player")
    if player != null:
        player.global_position = Vector2(760.0, player.global_position.y)
    await get_tree().process_frame
    return scene

func _stage_affix_lineup(scene: Node) -> void:
    var player: Node2D = scene.get("player")
    var ground_y := player.global_position.y if player != null else 520.0
    var affixes := [
        {"id": "shielded", "name": "护盾"},
        {"id": "frenzied", "name": "狂暴"},
        {"id": "summoner", "name": "召唤"},
        {"id": "fire_arrows", "name": "火矢"},
    ]
    var spawned: Array = []
    for index in affixes.size():
        var enemy: Node2D = ENEMY_SCENE.instantiate()
        scene.add_child(enemy)
        enemy.global_position = Vector2(900.0 + index * 140.0, ground_y)
        ENEMY_AFFIX.apply(enemy, affixes[index])
        spawned.append(enemy)
    await get_tree().create_timer(0.25).timeout
    for index in spawned.size():
        var enemy: Node2D = spawned[index]
        enemy.set_physics_process(false)
        enemy.set("velocity", Vector2.ZERO)
        enemy.global_position = Vector2(900.0 + index * 140.0, ground_y)
        var sprite := enemy.get_node_or_null("Sprite2D")
        if sprite is Sprite2D:
            (sprite as Sprite2D).flip_h = true
    await get_tree().create_timer(0.15).timeout

func _stage_plain_enemies(scene: Node) -> void:
    var player: Node2D = scene.get("player")
    var ground_y := player.global_position.y if player != null else 520.0
    for index in 3:
        var enemy: Node2D = ENEMY_SCENE.instantiate()
        scene.add_child(enemy)
        enemy.global_position = Vector2(980.0 + index * 150.0, ground_y)
    await get_tree().create_timer(0.5).timeout

func _shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        return
    var path := "res://tests/artifacts/%s.png" % label
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/artifacts"))
    image.save_png(ProjectSettings.globalize_path(path))
    print("SHOT %s" % label)
