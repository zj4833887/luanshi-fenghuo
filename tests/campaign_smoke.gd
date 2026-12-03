extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")
const BossDatabase := preload("res://game/scripts/campaign/boss_database.gd")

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

    _check("total_levels_25", _level_count == 25)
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
                var expected := BossDatabase.get_boss_for_chapter(chapter_id)
                _check("%s_boss_id" % label, str(boss.get("boss_id")) == expected)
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

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])
