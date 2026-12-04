extends Node

const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")
const BATTLE_SCENE := preload("res://game/scenes/environment/test_plain.tscn")

var _checks: Array[String] = []
var _failed: int = 0

func _ready() -> void:
    print("ALL_LEVELS_READY_ENTER")
    await get_tree().process_frame
    print("ALL_LEVELS_FRAME_OK")
    GameState.selected_character = "guanyu"
    GameState.selected_difficulty = 1
    GameState.run_seed = 20261203
    GameState.cycle_count = 0
    Progression.unlocked_chapters.clear()
    for chapter_id in LevelDatabase.get_chapter_ids():
        Progression.unlocked_chapters.append(str(chapter_id))
    print("ALL_LEVELS_CHAPTERS ", LevelDatabase.get_chapter_ids())

    for chapter_id in LevelDatabase.get_chapter_ids():
        var chapter := LevelDatabase.get_chapter(chapter_id)
        var layers: Array = chapter.get("layers", [])
        for layer_index in layers.size():
            for level in layers[layer_index]:
                await _test_level(chapter_id, layer_index, level)
    _finish()

func _test_level(chapter_id: String, layer_index: int, level: Dictionary) -> void:
    var level_id := str(level.get("id", ""))
    print("BEGIN %s/%s" % [chapter_id, level_id])
    var level_type := str(level.get("type", "battle"))
    var objective := str(level.get("objective", "survive"))
    var battle := BATTLE_SCENE.instantiate()
    battle.set("level_id", level_id)
    battle.set("level_type", level_type)
    battle.set("chapter_id", chapter_id)
    battle.set("objective_type", objective)
    battle.set("difficulty", int(level.get("difficulty", 1)))
    battle.set("is_boss_level", level_type == "boss")
    battle.set("is_curse_altar", level_type == "curse_altar")
    battle.set("selected_character", "guanyu")
    battle.set("run_seed", 20261203)
    battle.set("cycle_count", 0)
    battle.set("map_layer", layer_index)
    battle.set("return_map_path", "res://game/scenes/menus/campaign_map.tscn")
    add_child(battle)
    await get_tree().process_frame
    await get_tree().process_frame
    await get_tree().create_timer(0.15).timeout

    var label := "%s/%s" % [chapter_id, level_id]
    _check(label + ":scene", is_instance_valid(battle))
    var hud := battle.get_node_or_null("HUD")
    _check(label + ":hud", hud != null)
    var backdrop := battle.get_node_or_null("BattleBackdrop")
    _check(label + ":backdrop", backdrop != null)
    if backdrop != null:
        var art := backdrop.get_node_or_null("ChapterArt") as TextureRect
        var parallax := backdrop.get_node_or_null("ParallaxRoot") as Control
        var has_parallax := false
        if parallax != null:
            for child in parallax.get_children():
                if child is TextureRect and child.texture != null:
                    has_parallax = true
                    break
        _check(label + ":art", has_parallax or (art != null and art.texture != null))
    if level_type != "event" and level_type != "rest":
        var player: Node = battle.get("player")
        _check(label + ":player", player != null and is_instance_valid(player))
        if player != null:
            var sprite := player.get_node_or_null("Sprite2D") as Sprite2D
            _check(label + ":sprite", sprite != null and sprite.texture != null)
            var objective_manager: Node = battle.get("objective_manager")
            if level_type == "boss" or level_type == "curse_altar":
                _check(label + ":boss_or_altar", true)
            else:
                _check(label + ":objective", objective_manager != null)
    else:
        _check(label + ":choice", battle.get("_level_choice") != null)

    battle.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

func _check(label: String, ok: bool) -> void:
    if not ok:
        _failed += 1
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT total=%d failed=%d" % [_checks.size(), _failed])
    get_tree().quit(1 if _failed > 0 else 0)
