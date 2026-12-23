extends Node

## Guards the 45-stage content contract: every level has waves + rewards,
## non-combat stages stay empty, boss stages end on a boss wave, and every
## reward item id really exists in ItemDatabase.

const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")
const LevelWaves := preload("res://game/scripts/campaign/level_waves.gd")
const LevelRewards := preload("res://game/scripts/campaign/level_rewards.gd")
const ItemDatabase := preload("res://game/scripts/item_database.gd")

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    var level_ids: Array[String] = []
    for chapter_id in LevelDatabase.get_chapter_ids():
        var chapter: Dictionary = LevelDatabase.get_chapter(str(chapter_id))
        for layer in chapter.get("layers", []):
            for level in layer:
                level_ids.append(str(level.get("id", "")))
                _check_level(str(chapter_id), level)

    _check("level_count_is_45", level_ids.size() == 45)
    for level_id in level_ids:
        _check("waves_defined:" + level_id, LevelWaves.has_level(level_id))
        _check("reward_defined:" + level_id, LevelRewards.has_level(level_id))
        _check("enemy_scenes_load:" + level_id, _level_scenes_load(level_id))

    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_level(chapter_id: String, level: Dictionary) -> void:
    var level_id := str(level.get("id", ""))
    var level_type := str(level.get("type", "battle"))
    var label := "%s/%s" % [chapter_id, level_id]
    var non_combat := level_type == "event" or level_type == "rest"

    if non_combat:
        _check(label + ":non_combat", LevelWaves.is_non_combat(level_id))
        _check(label + ":no_waves", LevelWaves.wave_count(level_id) == 0)
        return

    _check(label + ":combat", not LevelWaves.is_non_combat(level_id))
    var waves := LevelWaves.wave_count(level_id)
    _check(label + ":wave_count>=2", waves >= 2)
    _check(label + ":has_enemies", LevelWaves.total_enemies(level_id) >= 5)

    var total := LevelWaves.total_enemies(level_id)
    var previous := 0
    for wave in LevelWaves.get_waves(level_id):
        var count := 0
        for spawn in wave.get("spawns", []):
            var enemy_type := str(spawn[0])
            _check(label + ":enemy_type:" + enemy_type, LevelWaves.ENEMY_ORDER.has(enemy_type))
            count += int(spawn[1])
        if bool(wave.get("boss", false)):
            continue
        _check(label + ":wave_not_empty", count > 0)
        previous += count
    _check(label + ":total_matches", previous == total)

    if level_type == "boss":
        _check(label + ":has_boss_wave", LevelWaves.has_boss_wave(level_id))
        var last: Dictionary = LevelWaves.get_waves(level_id)[waves - 1]
        _check(label + ":boss_wave_last", bool(last.get("boss", false)))
    else:
        _check(label + ":no_boss_wave", not LevelWaves.has_boss_wave(level_id))

    var reward := LevelRewards.get_reward(level_id)
    if level_type == "boss":
        _check(label + ":boss_gold", int(reward.get("gold", 0)) >= 100)
    _check(label + ":reward_gold>=0", int(reward.get("gold", 0)) >= 0)
    var pool: Array = reward.get("items", [])
    if non_combat:
        return
    _check(label + ":reward_item", pool.size() >= 1)
    for item_id in pool:
        _check(label + ":item_exists:" + str(item_id), not ItemDatabase.get_item(str(item_id)).is_empty())

func _level_scenes_load(level_id: String) -> bool:
    for wave in LevelWaves.get_waves(level_id):
        for spawn in wave.get("spawns", []):
            var path := LevelWaves.scene_path_for(str(spawn[0]))
            if not ResourceLoader.exists(path):
                return false
    return true

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
        print("FAIL " + label)
