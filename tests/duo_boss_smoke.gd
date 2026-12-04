extends Node

## Verifies that the pair encounters really spawn two bosses and that the
## level only finishes once both are down.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const BossDatabase := preload("res://game/scripts/campaign/boss_database.gd")

var checks: Array[String] = []
var failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    _check("chapter3_pair", _paired_ids("chapter3") == ["yanliang", "wenchou"])
    _check("nazhong_pair", _paired_ids("hidden_nazhong") == ["menghuo", "zhurong"])
    _check("chapter1_single", _paired_ids("chapter1") == ["zhangjiao"])

    for case in [
        {"chapter": "chapter3", "names": ["颜良", "文丑"]},
        {"chapter": "hidden_nazhong", "names": ["孟获", "祝融"]},
    ]:
        await _run_case(str(case["chapter"]), case["names"])

    print("RESULT ", " ".join(checks))
    print("RESULT failed=%d" % failed)
    get_tree().quit(0 if failed == 0 else 1)

func _paired_ids(chapter: String) -> Array:
    return BossDatabase.get_bosses_for_chapter(chapter)

func _run_case(chapter: String, expected_names: Array) -> void:
    var scene := BATTLE.instantiate()
    scene.set("chapter_id", chapter)
    scene.set("level_id", "")
    scene.set("level_type", "boss")
    scene.set("objective_type", "boss")
    scene.set("is_boss_level", true)
    scene.set("difficulty", 5)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().physics_frame
    await get_tree().physics_frame
    # Boss levels open with a charge-the-platform pre-phase; call the spawn
    # directly so this test only covers the pair logic.
    scene.call("_spawn_boss")
    await get_tree().physics_frame

    var bosses: Array = scene.get("_boss_nodes")
    _check("%s_two_bosses" % chapter, bosses.size() == 2)
    if bosses.size() != 2:
        scene.queue_free()
        return
    var names: Array[String] = []
    for boss in bosses:
        names.append(str(boss.boss_name))
        _check("%s_hp_positive" % chapter, boss.current_health > 0)
    _check("%s_names" % chapter, names == expected_names)

    bosses[0].receive_authority_damage(99999, bosses[0].global_position)
    _check("%s_first_death_not_finished" % chapter, not bool(scene.get("_finished")))

    bosses[1].receive_authority_damage(99999, bosses[1].global_position)
    _check("%sBothDead_finishes" % chapter, bool(scene.get("_finished")))
    get_tree().paused = false
    scene.queue_free()

func _check(name: String, condition: bool) -> void:
    checks.append("%s:%s" % [name, "PASS" if condition else "FAIL"])
    if not condition:
        failed += 1
        push_error("CHECK FAILED: " + name)
