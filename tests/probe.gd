extends Node
const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")
func _ready() -> void:
    print("A")
    var ids: Array = LevelDatabase.get_chapter_ids()
    print("B ", ids)
    var target: Array[String] = []
    target.assign(ids)
    print("C ", target)
    Progression.unlocked_chapters.assign(ids)
    print("D ", Progression.unlocked_chapters)
    get_tree().quit()
