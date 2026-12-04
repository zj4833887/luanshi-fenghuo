extends Control

const CAMPAIGN_MAP_SCENE := preload("res://game/scenes/menus/campaign_map.tscn")
const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")

const CHAPTER_LINES := {
    "chapter1": "苍天已死，黄巾四起。官军溃散，唯有以刀止乱。",
    "chapter2": "虎牢关外落日如血，洛阳城头烽火连天。",
    "chapter3": "官渡对峙，粮道即命脉，一炬可定北方。",
    "chapter4": "长江风急，火船顺流，赤壁一夜改写天下。",
    "chapter5": "剑阁崔嵬，五丈原秋风，北伐之路无归期。",
    "hidden_nazhong": "毒瘴深林，蛮兵与象阵潜伏于雾中。",
    "hidden_beimang": "北邙鬼火，术士与亡魂盘踞旧都。",
}

@onready var options_box: VBoxContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel
@onready var preview: TextureRect = $Preview
@onready var preview_title: Label = $PreviewTitle
@onready var preview_text: Label = $PreviewText

func _ready() -> void:
    UIFactory.style_screen(self, "res://assets/backgrounds/chapter1.png", 0.72)
    UIFactory.add_header(self, "选择章节", "CAMPAIGN / 逐鹿中原")
    UIFactory.add_corner_mark(self, "第 %d 轮 · 难度 %d" % [
        GameState.cycle_count + 1, GameState.selected_difficulty
    ])
    UIFactory.add_back_button(self, "返回武将", _on_back_pressed)
    _add_control_hint()

    var first_button: Button = null
    var chapter_buttons: Array[Control] = []
    var unlocked_count := 0
    for chapter_id in LevelDatabase.get_chapter_ids():
        if not Progression.is_chapter_unlocked(chapter_id):
            continue
        unlocked_count += 1
        var chapter := LevelDatabase.get_chapter(chapter_id)
        var button := Button.new()
        button.text = "%s   %s" % [chapter["name"], _chapter_subtitle(chapter_id)]
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.add_theme_font_size_override("font_size", 23)
        button.set_meta("chapter_id", chapter_id)
        UIFactory.prepare_button(button, Vector2(520, 62))
        button.pressed.connect(_on_chapter_selected.bind(chapter_id))
        button.focus_entered.connect(_show_preview.bind(chapter_id))
        button.mouse_entered.connect(_show_preview.bind(chapter_id))
        options_box.add_child(button)
        chapter_buttons.append(button)
        if first_button == null:
            first_button = button
    UIFactory.link_focus_vertical(chapter_buttons)
    if unlocked_count == 0:
        status_label.text = "暂无已解锁章节"
        preview_title.text = "尚未启程"
        preview_text.text = "完成前一章后可解锁新的战场。"
    else:
        status_label.text = "选择章节后进入战役地图"
        first_button.grab_focus()
        _show_preview(str(first_button.get_meta("chapter_id")))

func _add_control_hint() -> void:
    var hint := UIFactory.make_hint_label()
    hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    hint.offset_left = -720.0
    hint.offset_top = -74.0
    hint.offset_right = -96.0
    hint.offset_bottom = -42.0
    add_child(hint)

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _on_back_pressed()

func _chapter_subtitle(chapter_id: String) -> String:
    var chapter := LevelDatabase.get_chapter(chapter_id)
    var layers: Array = chapter.get("layers", [])
    var cleared := int(Progression.get_chapter_layer(chapter_id))
    if Progression.cleared_chapters.has(chapter_id):
        return "已通关 · %d 层" % layers.size()
    if cleared > 0:
        return "进行中 · 第 %d/%d 层" % [mini(cleared + 1, layers.size()), layers.size()]
    return "%d 层" % layers.size()

func _show_preview(chapter_id: String) -> void:
    if not Progression.is_chapter_unlocked(chapter_id):
        return
    var chapter := LevelDatabase.get_chapter(chapter_id)
    var path := UIFactory.chapter_texture(chapter_id)
    if ResourceLoader.exists(path):
        preview.texture = load(path)
    preview_title.text = str(chapter.get("name", ""))
    var level_names: Array[String] = []
    for layer in chapter.get("layers", []):
        for level in layer:
            level_names.append(str(level.get("name", "")))
    preview_text.text = "%s\n\n关卡：%s" % [
        str(CHAPTER_LINES.get(chapter_id, "")), " · ".join(level_names)
    ]

func _on_chapter_selected(chapter_id: String) -> void:
    GameState.selected_chapter = chapter_id
    if NetworkManager.is_network_active():
        if not NetworkManager.is_host:
            status_label.text = "只有房主可以选择章节"
            return
        NetworkManager.broadcast_chapter_selection(chapter_id)
    UIFactory.play_confirm()
    var map := CAMPAIGN_MAP_SCENE.instantiate()
    if map.has_method("set_chapter"):
        map.set_chapter(chapter_id)
    else:
        map.set("chapter_id", chapter_id)
    get_tree().root.add_child(map)
    get_tree().current_scene.queue_free()
    get_tree().current_scene = map

func _on_back_pressed() -> void:
    get_tree().change_scene_to_file("res://game/scenes/menus/character_select.tscn")
