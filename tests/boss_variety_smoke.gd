extends Node

## Structural guard for the boss rework: every boss must expose at least two
## distinct skills, a 50% phase breakpoint, a safe skill interval, and a
## populated ability list after configure().

const BOSS_SCENE := preload("res://game/scenes/enemies/boss_generic.tscn")
const BossDatabase := preload("res://game/scripts/campaign/boss_database.gd")
const PLAYER := preload("res://game/scenes/characters/player.tscn")

var _total: int = 0
var _failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    for boss_id in BossDatabase.get_boss_ids():
        await _check_boss(str(boss_id))
    await _check_difficulty_scaling()
    await _check_phase_break()
    await _check_every_skill_casts()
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
    # The V3 pass moved every boss from five to seven distinct skills; keep the
    # floor at seven so a future edit cannot quietly drop variety again.
    _check("%s:seven_skills" % boss_id, unique_skills.size() >= 7)
    _check(
        "%s:phase_threshold" % boss_id,
        is_equal_approx(float(boss.call("get_phase_threshold")), 0.5)
    )
    _check(
        "%s:skill_interval" % boss_id,
        float(boss.call("get_skill_interval")) >= 1.2
    )
    _check("%s:ability_list" % boss_id, boss.call("get_ability_ids").size() >= 7)
    _check(
        "%s:phase_skills" % boss_id,
        boss.call("get_phase_skill_ids").size() >= 7
    )
    var config: Dictionary = BossDatabase.get_boss(boss_id)
    _check("%s:config_skills" % boss_id, config.has("skills") and config["skills"].size() >= 7)
    _check("%s:signature_relic" % boss_id, str(config.get("relic", "")) != "")
    var phase_skills: Array = config.get("phase_skills", [])
    var phase_unique := {}
    for skill_id in phase_skills:
        phase_unique[str(skill_id)] = true
    _check("%s:phase_skills_distinct" % boss_id, phase_unique.size() >= 7)
    # Every id in the config must have a real branch in _cast_skill(); a typo
    # used to silently fall through to the generic shockwave.
    var known := _known_skill_ids()
    var unknown: Array[String] = []
    for skill_id in skills:
        if not known.has(str(skill_id)):
            unknown.append(str(skill_id))
    for skill_id in boss.call("get_phase_skill_ids"):
        if not known.has(str(skill_id)):
            unknown.append(str(skill_id))
    _check("%s:skills_have_handlers" % boss_id, unknown.is_empty())
    boss.queue_free()
    await get_tree().process_frame

## The difficulty screen promises boss health and reward scaling. Before this
## pass only trash waves scaled, so every boss was identical on 轻松 and 炼狱.
func _check_difficulty_scaling() -> void:
    var boss := BOSS_SCENE.instantiate()
    add_child(boss)
    boss.configure("zhangjiao")
    await get_tree().process_frame
    var base_health := int(boss.maximum_health)
    var base_damage := int(boss.attack_damage)
    var base_coins := int(boss.coin_count)
    var base_interval := float(boss.call("get_skill_interval"))

    boss.call("apply_run_difficulty", 1)
    _check("difficulty1_is_noop", int(boss.maximum_health) == base_health)

    boss.call("apply_run_difficulty", 5)
    _check(
        "difficulty5_boss_health",
        int(boss.maximum_health) == int(round(float(base_health) * 1.48))
    )
    _check("difficulty5_boss_current_health", int(boss.current_health) == int(boss.maximum_health))
    _check("difficulty5_boss_damage", int(boss.attack_damage) > base_damage)
    _check("difficulty5_boss_coins", int(boss.coin_count) > base_coins)
    _check(
        "difficulty5_boss_skill_interval",
        float(boss.call("get_skill_interval")) < base_interval
    )
    boss.queue_free()
    await get_tree().process_frame

func _known_skill_ids() -> Dictionary:
    var ids := {}
    var probe := BOSS_SCENE.instantiate()
    var source: String = probe.get_script().get_source_code()
    probe.free()
    var in_match := false
    for line in source.split("\n"):
        var trimmed := line.strip_edges()
        if trimmed.begins_with("func _cast_skill"):
            in_match = true
            continue
        if not in_match:
            continue
        if trimmed.begins_with("func "):
            break
        if trimmed.begins_with("\"") and trimmed.ends_with(":"):
            ids[trimmed.substr(1, trimmed.length() - 3)] = true
    return ids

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

## Runtime guard: drive every configured skill once against a live player. A
## missing branch or a bad argument shows up as a script error here instead of
## in a real fight.
func _check_every_skill_casts() -> void:
    var player := PLAYER.instantiate()
    get_tree().root.add_child(player)
    player.setup_network_owner(77, true)
    await get_tree().physics_frame
    var seen := {}
    var cast_count := 0
    for boss_id in BossDatabase.get_boss_ids():
        var config: Dictionary = BossDatabase.get_boss(boss_id)
        for key in ["skills", "phase_skills"]:
            for skill_id in config.get(key, []):
                if seen.has(str(skill_id)):
                    continue
                seen[str(skill_id)] = true
                var boss := BOSS_SCENE.instantiate()
                add_child(boss)
                boss.configure(boss_id)
                boss.global_position = player.global_position + Vector2(120.0, -30.0)
                await get_tree().physics_frame
                boss.call("_cast_skill", str(skill_id))
                await get_tree().physics_frame
                cast_count += 1
                boss.queue_free()
                await get_tree().process_frame
    # 28 legacy ids + 6 V3 ids = 34 distinct skills across the roster.
    _check("every_skill_cast_without_error", cast_count >= 34)
    _check("skill_catalogue_covers_new_moves",
        seen.has("spike_wave") and seen.has("ring_barrage"))
    # The V3 additions must stay reachable from the database, not just exist as
    # dead branches in _cast_skill().
    _check("v3_moves_wired_up",
        seen.has("chain_bolt") and seen.has("pounce_slam") and seen.has("quake_split")
        and seen.has("tidal_sweep") and seen.has("blood_mark") and seen.has("summon_guardians"))
    player.queue_free()
    await get_tree().process_frame

func _check(label: String, condition: bool) -> void:
    _total += 1
    if not condition:
        _failed += 1
        push_error("CHECK FAILED: " + label)
    print("%s %s" % ["PASS" if condition else "FAIL", label])
