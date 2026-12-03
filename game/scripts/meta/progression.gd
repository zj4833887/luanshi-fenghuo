extends Node

const SAVE_PATH := "user://progression_save.cfg"

var unlocked_chapters: Array[String] = ["chapter1"]
var unlocked_difficulty: int = 1
var unlocked_characters: Array[String] = ["guanyu", "zhaoyun", "zhangfei", "huangzhong", "zhugeliang", "huatuo"]
var total_kills: int = 0
var total_gold: int = 0

func _ready() -> void:
    load_progress()

func load_progress() -> void:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) != OK:
        return
    unlocked_chapters.assign(config.get_value("progress", "unlocked_chapters", ["chapter1"]))
    unlocked_difficulty = int(config.get_value("progress", "unlocked_difficulty", 1))
    total_kills = int(config.get_value("stats", "total_kills", 0))
    total_gold = int(config.get_value("stats", "total_gold", 0))

func save_progress() -> void:
    var config := ConfigFile.new()
    config.set_value("progress", "unlocked_chapters", unlocked_chapters)
    config.set_value("progress", "unlocked_difficulty", unlocked_difficulty)
    config.set_value("stats", "total_kills", total_kills)
    config.set_value("stats", "total_gold", total_gold)
    config.save(SAVE_PATH)

func unlock_chapter(chapter_id: String) -> void:
    if not unlocked_chapters.has(chapter_id):
        unlocked_chapters.append(chapter_id)
        save_progress()

func unlock_next_difficulty() -> void:
    unlocked_difficulty += 1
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
