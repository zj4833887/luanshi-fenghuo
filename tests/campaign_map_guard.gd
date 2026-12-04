extends Node

## Data-only guard for campaign map progression.
## Keeps the "curse altar must never be the only node in a layer" rule fast
## and headless-safe without instantiating the full campaign map UI.

const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")

var checks: Array[String] = []

func _ready() -> void:
    await get_tree().process_frame
    _check("no_altar_only_layer", _find_altar_only_layers().is_empty())
    _check("chapter2_has_layers", LevelDatabase.get_chapter("chapter2").get("layers", []).size() > 0)
    _check("chapter2_boss_layer_has_levels", _layer_has_playable("chapter2", -1))
    _check(
        "chapter2_altar_is_optional",
        _has_altar_before_boss("chapter2") or _campaign_map_can_insert_altar()
    )
    _finish()

func _find_altar_only_layers() -> Array[String]:
    var result: Array[String] = []
    for chapter_id in LevelDatabase.get_chapter_ids():
        var chapter: Dictionary = LevelDatabase.get_chapter(chapter_id)
        var layers: Array = chapter.get("layers", [])
        for layer_index in layers.size():
            if not _layer_has_playable(chapter_id, layer_index):
                result.append("%s/%d" % [chapter_id, layer_index])
    return result

func _layer_has_playable(chapter_id: String, layer_index: int) -> bool:
    var layers: Array = LevelDatabase.get_chapter(chapter_id).get("layers", [])
    if layers.is_empty():
        return false
    var resolved := layer_index
    if resolved < 0:
        resolved = layers.size() + resolved
    if resolved < 0 or resolved >= layers.size():
        return false
    for level in layers[resolved]:
        if str(level.get("type", "battle")) != "curse_altar":
            return true
    return false

func _has_altar_before_boss(chapter_id: String) -> bool:
    var layers: Array = LevelDatabase.get_chapter(chapter_id).get("layers", [])
    if layers.size() < 2:
        return false
    for level in layers[layers.size() - 2]:
        if str(level.get("type", "")) == "curse_altar":
            return true
    return false

func _campaign_map_can_insert_altar() -> bool:
    var source := FileAccess.get_file_as_string("res://game/scripts/campaign/campaign_map.gd")
    return source.contains("血祭祭坛") and source.contains("layer_index == layers.size() - 2")

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    var summary := " ".join(checks)
    print("RESULT " + summary)
    get_tree().quit(1 if "FAIL" in summary else 0)
