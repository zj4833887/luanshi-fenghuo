extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")
const BossDatabase := preload("res://game/scripts/campaign/boss_database.gd")
const CAMPAIGN_MAP := preload("res://game/scenes/menus/campaign_map.tscn")

var checks: Array[String] = []
var _level_count: int = 0

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    for chapter_id in LevelDatabase.get_chapter_ids():
        var chapter: Dictionary = LevelDatabase.get_chapter(chapter_id)
        var layers: Array = chapter.get("layers", [])
        for layer_index in layers.size():
            for level in layers[layer_index]:
                await _run_level(chapter_id, layer_index, level)

    await _run_altar_reward_flow()
    _check("total_levels_45", _level_count == 45)
    var fail_text := " ".join(checks)
    print("RESULT " + fail_text)
    get_tree().quit(1 if "FAIL" in fail_text else 0)

func _run_level(chapter_id: String, layer_index: int, level: Dictionary) -> void:
    _level_count += 1
    var label := "%s/%s" % [chapter_id, str(level["id"])]
    var scene := BATTLE.instantiate()
    scene.set("level_id", str(level["id"]))
    scene.set("level_type", str(level["type"]))
    scene.set("chapter_id", chapter_id)
    scene.set("objective_type", str(level.get("objective", "survive")))
    scene.set("is_boss_level", level["type"] == "boss")
    scene.set("is_curse_altar", level["type"] == "curse_altar")
    scene.set("difficulty", int(level.get("difficulty", 1)))
    scene.set("map_layer", layer_index)
    scene.set("return_map_path", "res://game/scenes/menus/main_menu.tscn")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().create_timer(0.15).timeout

    var player: Node = scene.get("player")
    _check("%s_player" % label, player != null and is_instance_valid(player))

    match str(level["type"]):
        "battle":
            _check("%s_objective" % label, scene.get("objective_manager") != null)
            if str(level.get("objective", "")) == "escape":
                _check("%s_exit" % label, scene.get("_escape_exit") != null)
            if str(level.get("objective", "")) == "defend":
                _check("%s_gate" % label, scene.get("_defend_gate") != null)
        "boss":
            _check("%s_platform" % label, scene.get("_point_general_platform") != null)
            scene.call("_spawn_boss")
            await get_tree().process_frame
            var boss: Node = scene.get("_boss_node")
            _check("%s_boss_spawned" % label, boss != null and is_instance_valid(boss))
            if boss != null:
                var expected_ids := BossDatabase.get_bosses_for_chapter(chapter_id)
                var spawned_ids: Array[String] = []
                var nodes: Array = scene.get("_boss_nodes")
                for node in nodes:
                    if is_instance_valid(node):
                        spawned_ids.append(str(node.get("boss_id")))
                _check("%s_boss_id" % label, spawned_ids == expected_ids)
                _check("%s_boss_name" % label, str(boss.get("boss_name")) != "")
                _check("%s_boss_health" % label, int(boss.get("maximum_health")) > 0)
        "event", "rest":
            _check("%s_choice_ui" % label, scene.get("_level_choice") != null)
            var options: Array = scene.get("_choice_options")
            _check("%s_choice_options" % label, options.size() >= 3)
        "curse_altar":
            _check("%s_altar" % label, scene.get("_curse_altar") != null)

    scene.queue_free()
    await get_tree().process_frame

func _run_altar_reward_flow() -> void:
    GameState.run_seed = 20261204
    GameState.cycle_count = 0
    Progression.unlocked_chapters.assign(["chapter1", "chapter2"])
    Progression.challenge_flags.clear()
    Progression.chapter_layer_progress.erase("chapter2")

    var map := CAMPAIGN_MAP.instantiate()
    get_tree().root.add_child(map)
    await get_tree().process_frame
    map.set("chapter_id", "chapter2")
    map.call("set_chapter", "chapter2")
    var layer_count: int = LevelDatabase.get_chapter("chapter2")["layers"].size()
    var altar_layer := layer_count - 2
    map.set("current_layer", altar_layer)
    map.call("_show_layer")
    await get_tree().process_frame

    var cards: Array = map.call("get_layer_cards", altar_layer)
    var has_altar := false
    var has_boss := false
    var altar_card: Dictionary = {}
    for card in cards:
        var card_type := str(card.get("type", ""))
        if card_type == "curse_altar":
            has_altar = true
            altar_card = card
        elif card_type == "boss":
            has_boss = true
    _check("altar_flow_cards_altar", has_altar)
    _check("altar_flow_cards_boss", has_boss)

    if not altar_card.is_empty():
        var config: Dictionary = map.call("build_level_config", altar_card)
        _check("altar_flow_reward_layer_stays", int(config.get("map_layer", -1)) == altar_layer - 1)
        map.call("prepare_level_launch", altar_card)
        await get_tree().process_frame
        _check("altar_flow_claimed", bool(map.call("is_altar_claimed")))
        _check("altar_flow_chest_claimed", bool(map.call("is_free_chest_claimed")))
        _check("altar_flow_layer_not_advanced", int(Progression.get_chapter_layer("chapter2")) == 0)

        var cards_after: Array = map.call("get_layer_cards", altar_layer)
        var altar_after := false
        var boss_after := false
        for card in cards_after:
            var card_type := str(card.get("type", ""))
            if card_type == "curse_altar":
                altar_after = true
            elif card_type == "boss":
                boss_after = true
        _check("altar_flow_no_repeat_card", not altar_after)
        _check("altar_flow_boss_still_available", boss_after)

        var claims_before: int = Progression.challenge_flags.size()
        map.call("prepare_level_launch", altar_card)
        await get_tree().process_frame
        _check("altar_flow_no_double_claim", bool(map.call("is_altar_claimed")))
        _check("altar_flow_no_duplicate_flags", Progression.challenge_flags.size() == claims_before)

    map.queue_free()
    await get_tree().process_frame

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])
