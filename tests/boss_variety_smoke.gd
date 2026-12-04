extends Node

## Structural guard for the boss rework: every boss must expose at least two
## distinct skills, a 50% phase breakpoint, a safe skill interval, and a
## populated ability list after configure().

const BOSS_SCENE := preload("res://game/scenes/enemies/boss_generic.tscn")
const BossDatabase := preload("res://game/scripts/campaign/boss_database.gd")

var _total: int = 0
var _failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    for boss_id in BossDatabase.get_boss_ids():
        await _check_boss(str(boss_id))
    await _check_phase_break()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_boss(boss_id: String) -> void:
    var boss := BOSS_SCENE.instantiate()
    add_child(boss)
    boss.configure(boss_id)
    await get_tree().process_frame

    var skills: Array = boss.call("get_skill_ids")
    var unique_skills := {}
    for skill_id in skills:
        unique_skills[str(skill_id)] = true
    _check("%s:three_skills" % boss_id, unique_skills.size() >= 3)
    _check(
        "%s:phase_threshold" % boss_id,
        is_equal_approx(float(boss.call("get_phase_threshold")), 0.5)
    )
    _check(
        "%s:skill_interval" % boss_id,
        float(boss.call("get_skill_interval")) >= 1.2
    )
    _check("%s:ability_list" % boss_id, boss.call("get_ability_ids").size() >= 3)
    _check(
        "%s:phase_skills" % boss_id,
        boss.call("get_phase_skill_ids").size() >= 3
    )
    var config: Dictionary = BossDatabase.get_boss(boss_id)
    _check("%s:config_skills" % boss_id, config.has("skills") and config["skills"].size() >= 3)
    var phase_skills: Array = config.get("phase_skills", [])
    var phase_unique := {}
    for skill_id in phase_skills:
        phase_unique[str(skill_id)] = true
    _check("%s:phase_skills_distinct" % boss_id, phase_unique.size() >= 3)
    boss.queue_free()
    await get_tree().process_frame

func _check_phase_break() -> void:
    var boss := BOSS_SCENE.instantiate()
    add_child(boss)
    boss.configure("lvbu")
    await get_tree().process_frame
    var maximum: int = int(boss.maximum_health)
    boss.receive_authority_damage(int(float(maximum) * 0.55), boss.global_position)
    await get_tree().process_frame
    _check("phase_break_enters_two", int(boss.call("get_phase")) == 2)
    _check("phase_break_still_alive", int(boss.current_health) > 0)
    boss.queue_free()
    await get_tree().process_frame

func _check(label: String, condition: bool) -> void:
    _total += 1
    if not condition:
        _failed += 1
        push_error("CHECK FAILED: " + label)
    print("%s %s" % ["PASS" if condition else "FAIL", label])
