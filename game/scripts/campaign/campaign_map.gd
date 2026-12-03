extends Control

const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")

const TEST_SCENE := preload("res://game/scenes/environment/test_plain.tscn")

@export var chapter_id: String = "chapter1"

var current_layer: int = 0

@onready var title_label: Label = $TitleLabel
@onready var options_box: VBoxContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel

func _ready() -> void:
    _show_layer()

func _show_layer() -> void:
    for child in options_box.get_children():
        child.queue_free()

    for chapter_id_iter in LevelDatabase.get_chapter_ids():
        if not Progression.is_chapter_unlocked(chapter_id_iter):
            continue
    if not Progression.is_chapter_unlocked(chapter_id):
        status_label.text = "章节未解锁"
        options_box.add_child(_create_chapter_switcher())
        return

    var chapter := LevelDatabase.get_chapter(chapter_id)
    if chapter.is_empty():
        status_label.text = "未找到章节"
        return

    var layers: Array = chapter["layers"]
    if current_layer >= layers.size():
        status_label.text = "章节完成"
        return

    title_label.text = "%s - 第 %d 层" % [chapter["name"], current_layer + 1]

    for level in layers[current_layer]:
        var button := Button.new()
        button.text = "%s（%s）" % [level["name"], _get_type_display(level["type"])]
        button.pressed.connect(_on_level_selected.bind(level))
        options_box.add_child(button)

func _create_chapter_switcher() -> Button:
    var button := Button.new()
    button.text = "切换到已解锁章节"
    button.pressed.connect(_on_open_chapter_selector)
    return button

func _on_open_chapter_selector() -> void:
    get_tree().change_scene_to_file("res://game/scenes/menus/chapter_select.tscn")

func _get_type_display(type: String) -> String:
    match type:
        "battle": return "战斗"
        "event": return "事件"
        "rest": return "休整"
        "curse_altar": return "祭坛"
        "boss": return "Boss"
    return "关卡"

func _on_level_selected(level: Dictionary) -> void:
    var instance := TEST_SCENE.instantiate()
    instance.set("level_id", level["id"])
    instance.set("chapter_id", chapter_id)
    instance.set("objective_type", level.get("objective", "survive"))
    instance.set("difficulty", GameState.selected_difficulty)
    instance.set("is_boss_level", level["type"] == "boss")
    instance.set("is_curse_altar", level["type"] == "curse_altar")
    instance.set("return_map_path", scene_file_path)
    get_tree().root.add_child(instance)
    get_tree().current_scene.queue_free()
    get_tree().current_scene = instance
