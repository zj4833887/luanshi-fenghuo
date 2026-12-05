extends Node

## Guards wave pacing and clear rewards for all 45 stages: every combat stage
## has a readable wave curve, chapter enemy totals climb, boss stages end on a
## boss wave, elite rolls are deterministic, and every clear pays out.

const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")
const LevelWaves := preload("res://game/scripts/campaign/level_waves.gd")
const LevelRewards := preload("res://game/scripts/campaign/level_rewards.gd")
const LevelWaveDirector := preload("res://game/scripts/campaign/level_wave_director.gd")
const DirectorBudget := preload("res://game/scripts/combat/director_budget.gd")

const CHAPTER_ORDER: Array[String] = [
    "chapter1", "chapter2", "chapter3", "chapter4", "chapter5",
    "hidden_nazhong", "hidden_beimang",
]

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    _run()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _run() -> void:
    var level_ids: Array[String] = []
    var chapter_totals := {}
    for chapter_id in CHAPTER_ORDER:
        var chapter: Dictionary = LevelDatabase.get_chapter(chapter_id)
        var chapter_total := 0
        for layer in chapter.get("layers", []):
            for level in layer:
                var level_id := str(level.get("id", ""))
                var level_type := str(level.get("type", "battle"))
                level_ids.append(level_id)
                chapter_total += LevelWaves.total_enemies(level_id)
                _check_level(level_id, level_type)
        chapter_totals[chapter_id] = chapter_total

    _check("level_count_is_45", level_ids.size() == 45)
    var previous_total := -1
    for chapter_id in CHAPTER_ORDER:
        var total := int(chapter_totals.get(chapter_id, 0))
        _check("chapter_enemies_increase:%s" % chapter_id, total > previous_total)
        previous_total = total

    _check("progress_text_format", _progress_text_for("spawning", 1, ["infantry"]) == "第 2/3 波 · 剩余 1")
    _check("progress_delay_format", _progress_text_for("delay", 1, [], 2.4) == "下一波来袭 · 3s")
    _check_heavy_unit_gating(level_ids)
    _check_director_card_indexes()

## The director resolves a card's scene_index against EnemySpawner.enemy_scenes,
## which is ordered by LevelWaves.ENEMY_ORDER. A card that points at the wrong
## index silently spawns the wrong unit, so pin the two tables together.
func _check_director_card_indexes() -> void:
    for card in DirectorBudget.ENEMY_CARDS:
        var card_id := str(card["id"])
        var card_index := int(card["scene_index"])
        _check(
            "director_card_in_order:%s" % card_id,
            LevelWaves.ENEMY_ORDER.has(card_id)
        )
        _check(
            "director_card_scene_index:%s" % card_id,
            LevelWaves.scene_index_for(card_id) == card_index
        )

## Chapters 1 and 2 stay light so new players are not walled by shieldmen, and
## every unlocked chapter really uses the heavy units it earned.
func _check_heavy_unit_gating(level_ids: Array[String]) -> void:
    _check("heavy_units_registered", LevelWaves.ENEMY_ORDER.has("shieldman") and LevelWaves.ENEMY_ORDER.has("warlock"))
    _check("heavy_scenes_defined", ResourceLoader.exists(LevelWaves.scene_path_for("shieldman")) \
        and ResourceLoader.exists(LevelWaves.scene_path_for("warlock")))
    var used: Dictionary = {}
    for level_id in level_ids:
        for wave in LevelWaves.get_waves(level_id):
            for spawn in wave.get("spawns", []):
                var enemy_type := str(spawn[0])
                _check(
                    "heavy_unlock:%s:%s" % [level_id, enemy_type],
                    LevelWaves.enemy_allowed_in_level(level_id, enemy_type)
                )
                if enemy_type == "shieldman" or enemy_type == "warlock":
                    if not used.has(enemy_type):
                        used[enemy_type] = LevelWaves.chapter_for_level(level_id)
    _check("shieldman_appears_from_ch3", int(used.get("shieldman", 0)) == LevelWaves.SHIELDMAN_FROM_CHAPTER)
    _check("warlock_appears_from_ch4", int(used.get("warlock", 0)) == LevelWaves.WARLOCK_FROM_CHAPTER)

func _check_level(level_id: String, level_type: String) -> void:
    var non_combat := level_type == "event" or level_type == "rest" or LevelWaves.is_non_combat(level_id)
    var waves := LevelWaves.wave_count(level_id)

    if non_combat:
        _check("non_combat:" + level_id, waves == 0)
    else:
        _check("wave_count>=2:" + level_id, waves >= 2)
        _check("has_enemies:" + level_id, LevelWaves.total_enemies(level_id) >= 5)
        if level_type == "boss":
            var last: Dictionary = LevelWaves.get_waves(level_id)[waves - 1]
            _check("boss_wave_last:" + level_id, bool(last.get("boss", false)))
        else:
            _check("no_boss_wave:" + level_id, not LevelWaves.has_boss_wave(level_id))
        if level_id.begins_with("c1_"):
            _check("chapter1_wave_count:" + level_id, waves == 3)
            for wave in LevelWaves.get_waves(level_id):
                if bool(wave.get("boss", false)):
                    continue
                var count := 0
                for spawn in wave.get("spawns", []):
                    count += int(spawn[1])
                _check("chapter1_wave_size:%s:%d" % [level_id, count], count >= 3 and count <= 6)

        for wave_index in waves:
            var wave: Dictionary = LevelWaves.get_waves(level_id)[wave_index]
            var is_boss := bool(wave.get("boss", false))
            if wave_index == 0:
                _check("first_wave_delay:" + level_id, is_equal_approx(float(wave.get("delay", -1.0)), 0.0))
            if is_boss:
                _check("boss_wave_no_elite:%s:%d" % [level_id, wave_index], not bool(wave.get("elite", false)))
                _check(
                    "elite_boss_clean:%s:%d" % [level_id, wave_index],
                    LevelWaves.elite_affix_for_wave(level_id, wave_index, 3, 2) == ""
                )
                continue
            if wave_index == 0:
                _check("wave1_no_elite:" + level_id, not bool(wave.get("elite", false)))
                _check(
                    "elite_wave1_clean:" + level_id,
                    LevelWaves.elite_affix_for_wave(level_id, wave_index, 3, 2) == ""
                )
                continue
            _check("elite_marker:%s:%d" % [level_id, wave_index], bool(wave.get("elite", false)))
            _check(
                "wave_delay_2s:%s:%d" % [level_id, wave_index],
                float(wave.get("delay", 99.0)) <= 2.0
            )
            var tier3_affix := LevelWaves.elite_affix_for_wave(level_id, wave_index, 3, 2)
            _check(
                "elite_tier3_on:%s:%d" % [level_id, wave_index],
                LevelWaves.ELITE_AFFIXES.has(tier3_affix)
            )
            _check(
                "elite_tier2_off:%s:%d" % [level_id, wave_index],
                LevelWaves.elite_affix_for_wave(level_id, wave_index, 2, 2) == ""
            )

    var reward: Dictionary = LevelRewards.get_reward(level_id)
    _check("reward_defined:" + level_id, LevelRewards.has_level(level_id))
    _check("reward_gold:" + level_id, int(reward.get("gold", 0)) >= 1)
    _check("reward_item:" + level_id, (reward.get("items", []) as Array).size() >= 1)
    var expected_items := 3 if level_type == "boss" else 1
    _check("reward_item_count:%s" % level_id, LevelRewards.reward_item_count(level_id) == expected_items)

    var first := LevelWaves.elite_affix_for(level_id, 3, 2)
    var second := LevelWaves.elite_affix_for(level_id, 3, 2)
    _check("elite_deterministic:" + level_id, first == second)
    if level_type == "boss":
        _check("boss_no_elite:" + level_id, first == "")

func _progress_text_for(phase: String, wave_index: int, queue: Array, delay: float = 0.0) -> String:
    var director := LevelWaveDirector.new()
    director.set("level_id", "c1_camp")
    director.set("_waves", LevelWaves.get_waves("c1_camp"))
    director.set("_wave_index", wave_index)
    director.set("_phase", phase)
    director.set("_spawn_queue", queue)
    director.set("_delay_timer", delay)
    var text := str(director.call("get_progress_text"))
    director.free()
    return text

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
        print("FAIL " + label)
