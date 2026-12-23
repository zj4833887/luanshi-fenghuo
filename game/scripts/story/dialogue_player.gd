extends Control
class_name DialoguePlayer

## 底部剧情对白播放器。只做表现，不暂停场景树、不抢角色输入。
## 确认键先补完当前行，再进下一行；跳过键立即收起整段对白。

const DialogueDatabaseScript := preload("res://game/scripts/story/dialogue_database.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")

signal dialogue_started(trigger_id: String)
signal line_changed(index: int, line: Dictionary)
signal dialogue_finished(trigger_id: String, skipped: bool)

const CLOSING_PUNCTUATION := "，。！？；：、」』"
const AUTO_ADVANCE_DELAY := 1.6

@export var characters_per_second: float = 30.0
@export var auto_play: bool = false

var _lines: Array = []
var _line_index: int = 0
var _visible_chars: float = 0.0
var _auto_timer: float = 0.0
var _playing: bool = false
var _active_trigger: String = ""
var _wrapped_line: String = ""
var _portrait_frame: Panel
var _portrait: TextureRect
var _name_label: Label
var _text_label: Label
var _progress_label: Label
var _hint_label: Label
var _auto_button: Button


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    visible = false
    _portrait_frame = get_node_or_null("Box/PortraitFrame") as Panel
    _portrait = get_node_or_null("Box/PortraitFrame/Portrait") as TextureRect
    _name_label = get_node_or_null("Box/NameLabel") as Label
    _text_label = get_node_or_null("Box/TextLabel") as Label
    _progress_label = get_node_or_null("Box/ProgressLabel") as Label
    _hint_label = get_node_or_null("Box/HintLabel") as Label
    _auto_button = get_node_or_null("Box/AutoButton") as Button
    if _text_label == null:
        push_error("DialogueBox 场景缺少 Box/TextLabel")
        return
    _text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _text_label.clip_text = false
    if _auto_button != null:
        _auto_button.pressed.connect(toggle_auto_play)
    _refresh_auto_label()


func play(trigger_id: String) -> bool:
    var lines: Array = DialogueDatabaseScript.get_lines(trigger_id)
    if lines.is_empty():
        return false
    _lines = lines
    _line_index = 0
    _active_trigger = trigger_id
    _playing = true
    visible = true
    dialogue_started.emit(trigger_id)
    _show_current_line()
    return true


func skip() -> void:
    if not _playing:
        return
    _finish(true)


func advance() -> void:
    if not _playing:
        return
    if not is_line_complete():
        _visible_chars = float(_wrapped_line.length())
        _render_text()
        return
    if _line_index + 1 >= _lines.size():
        _finish(false)
        return
    _line_index += 1
    _show_current_line()


func set_auto_play(enabled: bool) -> void:
    auto_play = enabled
    _auto_timer = 0.0
    _refresh_auto_label()


func toggle_auto_play() -> void:
    set_auto_play(not auto_play)


func is_playing() -> bool:
    return _playing


func is_line_complete() -> bool:
    return _visible_chars >= float(_wrapped_line.length())


func get_progress() -> float:
    if _wrapped_line.is_empty():
        return 0.0
    return clampf(_visible_chars / float(_wrapped_line.length()), 0.0, 1.0)


func get_current_line() -> Dictionary:
    if _lines.is_empty() or _line_index < 0 or _line_index >= _lines.size():
        return {}
    return _lines[_line_index]


func get_line_count() -> int:
    return _lines.size()


func get_current_index() -> int:
    return _line_index


func _process(delta: float) -> void:
    if not _playing:
        return
    if not is_line_complete():
        _visible_chars = minf(
            _visible_chars + maxf(characters_per_second, 1.0) * delta,
            float(_wrapped_line.length())
        )
        _render_text()
        return
    if auto_play:
        _auto_timer += delta
        if _auto_timer >= AUTO_ADVANCE_DELAY:
            _auto_timer = 0.0
            advance()


func _unhandled_input(event: InputEvent) -> void:
    if not _playing:
        return
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        skip()
    elif event.is_action_pressed("ui_accept"):
        get_viewport().set_input_as_handled()
        advance()


func _show_current_line() -> void:
    var line := get_current_line()
    var trigger_key := str(DialogueDatabaseScript.TRIGGER_ALIASES.get(_active_trigger, _active_trigger))
    var speaker_key := "dialogue.%s.%d.speaker" % [trigger_key, _line_index]
    var text_key := "dialogue.%s.%d.text" % [trigger_key, _line_index]
    _visible_chars = 0.0
    _auto_timer = 0.0
    _name_label.text = Localization.t_or(speaker_key, str(line.get("speaker", "")))
    var portrait_name := str(line.get("portrait", ""))
    var portrait_path := "res://assets/portraits/%s.png" % portrait_name
    if portrait_name != "" and ResourceLoader.exists(portrait_path):
        _portrait.texture = load(portrait_path)
        _portrait_frame.visible = true
    else:
        _portrait.texture = null
        _portrait_frame.visible = false
    _wrapped_line = wrap_dialogue_text(Localization.t_or(text_key, str(line.get("text", ""))))
    _progress_label.text = "%d / %d" % [_line_index + 1, _lines.size()]
    _render_text()
    line_changed.emit(_line_index, line)


func _render_text() -> void:
    var count := clampi(int(_visible_chars), 0, _wrapped_line.length())
    _text_label.text = _wrapped_line.substr(0, count)
    if _hint_label != null:
        _hint_label.text = Localization.t("dialogue.hint")


func _refresh_auto_label() -> void:
    var label_text := Localization.t("dialogue.auto_on") if auto_play else Localization.t("dialogue.auto_off")
    if _auto_button != null:
        _auto_button.text = label_text


func _finish(skipped: bool) -> void:
    var finished_trigger := _active_trigger
    _playing = false
    _lines.clear()
    _line_index = 0
    _visible_chars = 0.0
    _active_trigger = ""
    _wrapped_line = ""
    visible = false
    dialogue_finished.emit(finished_trigger, skipped)


## 逐字显示时不能把中文标点留在行首。先按框宽估算换行，再在标点前
## 回退一个汉字；原文的换行与多余空白保留为语义分隔。
## 32 是按「一个汉字算两格」写的旧预算，实际只够 16 个汉字，一句 24 字的
## 台词会被拦腰截断。现在按字形数算：对话框正文宽 1342px、字号 23，一行
## 约能放 58 个汉字，留出标点回退的余量取 48。
static func wrap_dialogue_text(text: String, max_chars: int = 48) -> String:
    var normalized := text.replace("\r", "").strip_edges()
    if normalized == "":
        return ""
    var result := ""
    var pending_paragraph := ""
    for raw_char in normalized:
        var glyph := str(raw_char)
        if glyph == "\n":
            result += _wrap_paragraph(pending_paragraph, max_chars)
            pending_paragraph = ""
            if not result.ends_with("\n"):
                result += "\n"
            continue
        pending_paragraph += glyph
    result += _wrap_paragraph(pending_paragraph, max_chars)
    return result.strip_edges(false, true)


static func _wrap_paragraph(paragraph: String, max_chars: int) -> String:
    var source := paragraph.strip_edges()
    if source.is_empty():
        return ""
    var limit := maxi(max_chars, 2)
    var lines: Array[String] = []
    var current := ""
    var width := 0
    for index in source.length():
        var glyph := source.substr(index, 1)
        var glyph_width := 1
        if width > 0 and width + glyph_width > limit:
            if CLOSING_PUNCTUATION.contains(glyph) and current.length() > 1:
                var previous := current.substr(current.length() - 1, 1)
                current = current.substr(0, current.length() - 1)
                lines.append(current)
                current = previous + glyph
                width = 1 + glyph_width
                continue
            lines.append(current)
            current = glyph
            width = glyph_width
            continue
        current += glyph
        width += glyph_width
    if not current.is_empty():
        lines.append(current)
    return "\n".join(lines)
