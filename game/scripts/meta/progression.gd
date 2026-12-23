extends Node

const SAVE_PATH := "user://progression_save.cfg"
const Localization := preload("res://game/scripts/meta/localization.gd")

var unlocked_chapters: Array[String] = ["chapter1"]
## 普通难度是基线，不该要求先通关一次才能选；否则新档只能玩「轻松」，
## 整局都会显得没有压力。
const BASELINE_DIFFICULTY := 2

var unlocked_difficulty: int = BASELINE_DIFFICULTY
var unlocked_characters: Array[String] = ["guanyu", "zhaoyun", "zhangfei", "huangzhong", "zhugeliang", "huaxiong"]
var total_kills: int = 0
var total_gold: int = 0
var discovered_items: Array[String] = []
var discovered_enemies: Array[String] = []
var cleared_chapters: Array[String] = []
var challenge_flags: Array[String] = []
var highest_cycle: int = 0
var best_kills: int = 0
var chapter_layer_progress: Dictionary = {}

func _ready() -> void:
    load_progress()

func load_progress() -> void:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) != OK:
        return
    unlocked_chapters.assign(config.get_value("progress", "unlocked_chapters", ["chapter1"]))
    # Old saves may still say 1; migrate them to the baseline instead of
    # leaving the player locked into the tutorial difficulty forever.
    unlocked_difficulty = maxi(
        int(config.get_value("progress", "unlocked_difficulty", BASELINE_DIFFICULTY)),
        BASELINE_DIFFICULTY
    )
    total_kills = int(config.get_value("stats", "total_kills", 0))
    total_gold = int(config.get_value("stats", "total_gold", 0))
    discovered_items.assign(config.get_value("codex", "items", []))
    discovered_enemies.assign(config.get_value("codex", "enemies", []))
    cleared_chapters.assign(config.get_value("codex", "cleared_chapters", []))
    challenge_flags.assign(config.get_value("codex", "challenges", []))
    highest_cycle = int(config.get_value("codex", "highest_cycle", 0))
    best_kills = int(config.get_value("codex", "best_kills", 0))
    chapter_layer_progress = config.get_value("progress", "chapter_layers", {})

func save_progress() -> void:
    var config := ConfigFile.new()
    config.set_value("progress", "unlocked_chapters", unlocked_chapters)
    config.set_value("progress", "unlocked_difficulty", unlocked_difficulty)
    config.set_value("stats", "total_kills", total_kills)
    config.set_value("stats", "total_gold", total_gold)
    config.set_value("codex", "items", discovered_items)
    config.set_value("codex", "enemies", discovered_enemies)
    config.set_value("codex", "cleared_chapters", cleared_chapters)
    config.set_value("codex", "challenges", challenge_flags)
    config.set_value("codex", "highest_cycle", highest_cycle)
    config.set_value("codex", "best_kills", best_kills)
    config.set_value("progress", "chapter_layers", chapter_layer_progress)
    config.save(SAVE_PATH)

func get_chapter_layer(chapter: String) -> int:
    return int(chapter_layer_progress.get(chapter, 0))

func advance_chapter_layer(chapter: String, cleared_layer: int) -> void:
    var next_layer := cleared_layer + 1
    chapter_layer_progress[chapter] = maxi(get_chapter_layer(chapter), next_layer)
    save_progress()

func reset_chapter_layers() -> void:
    chapter_layer_progress.clear()
    save_progress()

func get_total_layer_progress() -> int:
    var total := 0
    for value in chapter_layer_progress.values():
        total += int(value)
    return total

func discover_item(item_id: String) -> void:
    if item_id == "" or discovered_items.has(item_id):
        return
    discovered_items.append(item_id)
    save_progress()

func discover_enemy(enemy_id: String) -> void:
    if enemy_id == "" or discovered_enemies.has(enemy_id):
        return
    discovered_enemies.append(enemy_id)
    save_progress()

func record_boss_clear(chapter: String, cycle: int, kills: int) -> void:
    if not cleared_chapters.has(chapter):
        cleared_chapters.append(chapter)
    highest_cycle = maxi(highest_cycle, cycle)
    best_kills = maxi(best_kills, kills)
    if cycle >= 1:
        unlock_challenge("cycle_1")
    _check_challenge_unlocks()
    save_progress()

func _check_challenge_unlocks() -> void:
    if cleared_chapters.size() >= 1:
        unlock_challenge("first_clear")
    if cleared_chapters.size() >= 3:
        unlock_challenge("three_chapters")
    if cleared_chapters.size() >= 5:
        unlock_challenge("all_main_chapters")
    if best_kills >= 100:
        unlock_challenge("slayer_100")
    if highest_cycle >= 3:
        unlock_challenge("cycle_3")

func unlock_challenge(challenge_id: String) -> void:
    if challenge_id == "" or challenge_flags.has(challenge_id):
        return
    challenge_flags.append(challenge_id)
    save_progress()

func has_challenge(challenge_id: String) -> bool:
    return challenge_flags.has(challenge_id)

func get_codex_summary() -> String:
    return Localization.format("codex.summary", {
        "items": discovered_items.size(),
        "enemies": discovered_enemies.size(),
        "chapters": cleared_chapters.size(),
        "cycle": highest_cycle,
    })

func unlock_chapter(chapter_id: String) -> void:
    if not unlocked_chapters.has(chapter_id):
        unlocked_chapters.append(chapter_id)
        save_progress()

func unlock_next_difficulty() -> void:
    unlocked_difficulty = clampi(unlocked_difficulty + 1, BASELINE_DIFFICULTY, 5)
    save_progress()

func is_chapter_unlocked(chapter_id: String) -> bool:
    return unlocked_chapters.has(chapter_id)

func get_next_chapter_id(current_chapter_id: String) -> String:
    var chapter_ids := ["chapter1", "chapter2", "chapter3", "chapter4", "chapter5"]
    var index := chapter_ids.find(current_chapter_id)
    if index == -1 or index + 1 >= chapter_ids.size():
        return ""
    return chapter_ids[index + 1]

func unlock_hidden_chapters_if_eligible() -> void:
    if unlocked_chapters.size() >= 5:
        unlock_chapter("hidden_nazhong")
    if unlocked_chapters.has("hidden_nazhong") and unlocked_chapters.size() >= 6:
        unlock_chapter("hidden_beimang")
