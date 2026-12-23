extends RefCounted
class_name DialogueDatabase

## 剧情对白表。CSV 四列：trigger_id,speaker,portrait,text。
## 同一 trigger_id 可有多行，读取后按文件顺序保留。

const CSV_PATH := "res://data/dialogue.csv"
const REQUIRED_COLUMNS := ["trigger_id", "speaker", "portrait", "text"]

static var _lines_by_trigger: Dictionary = {}
static var _loaded: bool = false
static var _load_error: String = ""

## Trigger aliases. Level data names the split duo bosses `yanliang_wenchou`
## and `menghuo`, but the CSV writes each line under the actual speaker so the
## portrait matches. Aliasing here keeps level code untouched.
const TRIGGER_ALIASES := {
    "boss_yanliang_wenchou": "boss_yanliang",
    "boss_menghuo_zhurong": "boss_menghuo",
}


static func load_database(force_reload: bool = false) -> bool:
    if _loaded and not force_reload:
        return _load_error == ""
    _loaded = true
    _lines_by_trigger.clear()
    _load_error = ""

    var file := FileAccess.open(CSV_PATH, FileAccess.READ)
    if file == null:
        _load_error = "无法打开 %s（错误 %d）" % [CSV_PATH, FileAccess.get_open_error()]
        return false

    var header := file.get_csv_line()
    if not header.is_empty():
        header[0] = header[0].trim_prefix("\ufeff")
    if header.is_empty() or header[0].strip_edges().to_lower() != "trigger_id":
        _load_error = "CSV 表头无效，应为 %s" % ",".join(REQUIRED_COLUMNS)
        return false
    var column_index := {}
    for index in header.size():
        column_index[header[index].strip_edges().to_lower()] = index
    for required in REQUIRED_COLUMNS:
        if not column_index.has(required):
            _load_error = "CSV 缺少列：%s" % required
            return false

    while not file.eof_reached():
        var row := file.get_csv_line()
        if row.is_empty():
            continue
        var trigger_id := _cell(row, column_index["trigger_id"]).strip_edges()
        var speaker := _cell(row, column_index["speaker"]).strip_edges()
        var portrait := _cell(row, column_index["portrait"]).strip_edges()
        var text := _cell(row, column_index["text"]).strip_edges()
        if trigger_id == "" or speaker == "" or text == "":
            continue
        if not _lines_by_trigger.has(trigger_id):
            _lines_by_trigger[trigger_id] = []
        (_lines_by_trigger[trigger_id] as Array).append({
            "speaker": speaker,
            "portrait": portrait,
            "text": text,
        })

    if _lines_by_trigger.is_empty():
        _load_error = "CSV 中没有有效对白"
        return false
    return true


static func _cell(row: PackedStringArray, index: int) -> String:
    if index < 0 or index >= row.size():
        return ""
    return row[index]


static func has_trigger(trigger_id: String) -> bool:
    trigger_id = str(TRIGGER_ALIASES.get(trigger_id, trigger_id))
    load_database()
    return _lines_by_trigger.has(trigger_id)


static func get_lines(trigger_id: String) -> Array:
    trigger_id = str(TRIGGER_ALIASES.get(trigger_id, trigger_id))
    load_database()
    var source: Array = _lines_by_trigger.get(trigger_id, [])
    var result: Array = []
    for line in source:
        result.append((line as Dictionary).duplicate(true))
    return result


static func get_trigger_ids() -> Array[String]:
    load_database()
    var ids: Array[String] = []
    for trigger_id in _lines_by_trigger.keys():
        ids.append(str(trigger_id))
    ids.sort()
    return ids


static func get_last_error() -> String:
    load_database()
    return _load_error


static func clear_cache() -> void:
    _lines_by_trigger.clear()
    _loaded = false
    _load_error = ""
