extends Control

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const CHAPTER_SELECT_SCENE := preload("res://game/scenes/menus/chapter_select.tscn")
const Localization := preload("res://game/scripts/meta/localization.gd")
const DIFFICULTY_SELECT_SCENE := "res://game/scenes/menus/difficulty_select.tscn"

const PORTRAITS := {
    "guanyu": "guanyu",
    "zhaoyun": "zhaoyun",
    "zhangfei": "zhangfei",
    "huangzhong": "huangzhong",
    "zhugeliang": "zhugeliang",
    "huaxiong": "huaxiong",
}

@onready var options_box: GridContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel

var detail_portrait: TextureRect
var detail_name: Label
var detail_role: Label
var detail_element: Label
var detail_skill: Label
var detail_desc: Label
var stat_values: Array[Label] = []
var stat_bars: Array[ProgressBar] = []

var first_button: Button = null


func _ready() -> void:
    UIFactory.style_screen(self, "res://assets/backgrounds/chapter1.png")
    status_label.visible = false
    _build_detail_panel()
    var cards: Array[Control] = []
    for character_id in CharacterDatabase.CHARACTERS:
        var character: Dictionary = CharacterDatabase.CHARACTERS[character_id]
        var button := _make_character_card(character_id, character)
        options_box.add_child(button)
        cards.append(button)
        if first_button == null:
            first_button = button
    var back_button := UIFactory.add_back_button(
        self, Localization.t("character.back"), _on_back_pressed
    )
    UIFactory.link_focus_horizontal(cards)
    for card in cards:
        card.focus_neighbor_bottom = card.get_path_to(back_button)
    if not cards.is_empty():
        back_button.focus_neighbor_top = back_button.get_path_to(cards[0])
        back_button.focus_next = back_button.get_path_to(cards[0])
        back_button.focus_previous = back_button.get_path_to(cards[cards.size() - 1])
        cards[cards.size() - 1].focus_next = cards[cards.size() - 1].get_path_to(back_button)
        cards[0].focus_previous = cards[0].get_path_to(back_button)
    if first_button != null:
        first_button.grab_focus()
        _show_character(str(first_button.get_meta("character_id", "guanyu")))

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _on_back_pressed()


func _make_character_card(character_id: String, character: Dictionary) -> Button:
    var button := Button.new()
    button.text = ""
    button.custom_minimum_size = Vector2(264, 264)
    button.clip_contents = true
    button.set_meta("character_id", character_id)
    UIFactory.prepare_button(button, Vector2(264, 264))

    var portrait := TextureRect.new()
    portrait.position = Vector2.ZERO
    portrait.size = Vector2(264, 206)
    portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var portrait_path := "res://assets/portraits/%s.png" % str(PORTRAITS.get(character_id, "guanyu"))
    if ResourceLoader.exists(portrait_path):
        portrait.texture = load(portrait_path)
    button.add_child(portrait)

    var shade := ColorRect.new()
    shade.position = Vector2(0, 148)
    shade.size = Vector2(264, 116)
    shade.color = Color(0.018, 0.026, 0.032, 0.86)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_child(shade)

    var name_label := Label.new()
    name_label.text = _character_text(character_id, "name", character)
    name_label.position = Vector2(16, 194)
    name_label.size = Vector2(200, 34)
    name_label.add_theme_font_size_override("font_size", 25)
    name_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
    name_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.02))
    name_label.add_theme_constant_override("outline_size", 4)
    name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_child(name_label)

    var role_label := Label.new()
    role_label.text = _character_text(character_id, "role", character)
    role_label.position = Vector2(16, 228)
    role_label.size = Vector2(200, 24)
    role_label.add_theme_font_size_override("font_size", 13)
    role_label.add_theme_color_override("font_color", Color(0.62, 0.62, 0.58))
    role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_child(role_label)

    var element_label := Label.new()
    element_label.text = _element_display(str(character.get("element", "")))
    element_label.position = Vector2(222, 10)
    element_label.size = Vector2(32, 28)
    element_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    element_label.add_theme_font_size_override("font_size", 15)
    element_label.add_theme_color_override("font_color", Color(0.94, 0.78, 0.40))
    element_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.02))
    element_label.add_theme_constant_override("outline_size", 4)
    element_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_child(element_label)

    button.pressed.connect(_on_character_selected.bind(character_id))
    button.focus_entered.connect(_on_character_focused.bind(character_id))
    button.mouse_entered.connect(_on_character_focused.bind(character_id))
    return button


func _build_detail_panel() -> void:
    var panel := Panel.new()
    panel.name = "HeroDetail"
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.anchor_left = 0.0
    panel.anchor_right = 1.0
    panel.anchor_top = 1.0
    panel.anchor_bottom = 1.0
    panel.offset_left = 140.0
    panel.offset_right = -140.0
    panel.offset_top = -560.0
    panel.offset_bottom = -120.0
    panel.add_theme_stylebox_override(
        "panel",
        UIFactory.make_panel_style(Color(0.022, 0.030, 0.038, 0.90), Color(0.36, 0.30, 0.18, 0.95), 1)
    )
    add_child(panel)

    var frame := Panel.new()
    frame.position = Vector2(22, 22)
    frame.size = Vector2(260, 376)
    frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    frame.add_theme_stylebox_override(
        "panel",
        UIFactory.make_panel_style(Color(0.030, 0.038, 0.046, 1.0), Color(0.30, 0.26, 0.17, 1.0), 1)
    )
    panel.add_child(frame)

    detail_portrait = TextureRect.new()
    detail_portrait.position = Vector2(5, 5)
    detail_portrait.size = Vector2(250, 366)
    detail_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    detail_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    detail_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
    frame.add_child(detail_portrait)

    detail_name = _label(panel, Localization.t("character.guanyu.name"), 44,
        Color(1.0, 0.95, 0.84), Vector2(310, 18), Vector2(700, 56))
    detail_role = _label(panel, Localization.t("character.guanyu.role"), 19,
        Color(0.80, 0.64, 0.32), Vector2(310, 76), Vector2(500, 28))
    detail_element = _label(panel,
        Localization.format("character.element", {"element": Localization.t("element.fire")}),
        15, Color(0.60, 0.68, 0.68), Vector2(310, 108), Vector2(300, 24))
    var rule := ColorRect.new()
    rule.position = Vector2(310, 138)
    rule.size = Vector2(720, 1)
    rule.color = Color(0.46, 0.38, 0.22, 0.7)
    rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_child(rule)

    _stat_row(panel, 150, Localization.t("character.hp"), Color(0.76, 0.20, 0.16))
    _stat_row(panel, 204, Localization.t("character.attack"), Color(0.86, 0.66, 0.28))
    _stat_row(panel, 258, Localization.t("character.mobility"), Color(0.30, 0.66, 0.64))

    detail_skill = _label(panel,
        Localization.format("character.skill", {"skill": Localization.t("character.guanyu.skill_name")}),
        24, Color(0.94, 0.80, 0.48), Vector2(310, 316), Vector2(760, 34))
    detail_desc = _label(panel, "", 17, Color(0.80, 0.80, 0.74), Vector2(310, 356), Vector2(820, 56))
    detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _label(panel, Localization.t("character.controls"), 14,
        Color(0.55, 0.56, 0.53), Vector2(310, 414), Vector2(820, 24))


func _stat_row(panel: Panel, y: float, title: String, color: Color) -> void:
    _label(panel, title, 17, Color(0.72, 0.70, 0.64), Vector2(310, y), Vector2(70, 28))
    var bar := ProgressBar.new()
    bar.position = Vector2(384, y + 4)
    bar.size = Vector2(300, 18)
    bar.show_percentage = false
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var back := StyleBoxFlat.new()
    back.bg_color = Color(0.015, 0.020, 0.024, 0.95)
    back.border_color = Color(0.16, 0.15, 0.13)
    back.set_border_width_all(1)
    var front := StyleBoxFlat.new()
    front.bg_color = color
    front.set_corner_radius_all(1)
    bar.add_theme_stylebox_override("background", back)
    bar.add_theme_stylebox_override("fill", front)
    panel.add_child(bar)
    var value_label := _label(panel, "0", 18, Color(0.92, 0.88, 0.78), Vector2(700, y - 2), Vector2(120, 30))
    stat_bars.append(bar)
    stat_values.append(value_label)


func _label(parent: Control, text_value: String, font_size: int, color: Color,
        pos: Vector2, size_value: Vector2) -> Label:
    var label := Label.new()
    label.text = text_value
    label.position = pos
    label.size = size_value
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.02, 0.85))
    label.add_theme_constant_override("outline_size", 3)
    parent.add_child(label)
    return label


func _show_character(character_id: String) -> void:
    var character: Dictionary = CharacterDatabase.get_character(character_id)
    var portrait_name := str(PORTRAITS.get(character_id, "guanyu"))
    var portrait_path := "res://assets/portraits/%s.png" % portrait_name
    if ResourceLoader.exists(portrait_path):
        detail_portrait.texture = load(portrait_path)
    detail_name.text = _character_text(character_id, "name", character)
    detail_role.text = _character_text(character_id, "role", character)
    detail_element.text = Localization.format("character.element", {
        "element": _element_display(str(character.get("element", "无")))
    })
    detail_skill.text = Localization.format("character.skill", {
        "skill": _character_text(character_id, "skill_name", character)
    })
    detail_desc.text = _character_text(character_id, "skill_desc", character)
    var health := float(character["health"])
    var damage := float(character["damage"])
    var speed := float(character["speed"])
    stat_bars[0].max_value = 1500.0
    stat_bars[1].max_value = 50.0
    stat_bars[2].max_value = 400.0
    stat_bars[0].value = health
    stat_bars[1].value = damage
    stat_bars[2].value = speed
    stat_values[0].text = str(int(health))
    stat_values[1].text = str(int(damage))
    stat_values[2].text = str(int(speed))


func _on_character_selected(character_id: String) -> void:
    GameState.selected_character = character_id
    if GameState.run_seed == 0:
        GameState.begin_run()
    UIFactory.play_confirm()
    get_tree().change_scene_to_packed(CHAPTER_SELECT_SCENE)


func _on_character_focused(character_id: String) -> void:
    _show_character(character_id)


func _on_back_pressed() -> void:
    get_tree().change_scene_to_file(DIFFICULTY_SELECT_SCENE)

func _character_text(character_id: String, field_name: String, character: Dictionary) -> String:
    var key := "character.%s.%s" % [character_id, field_name]
    if Localization.has_key(key):
        return Localization.t(key)
    return str(character.get(field_name, ""))

func _element_display(element_value: String) -> String:
    var key_by_element := {
        "金": "element.metal",
        "木": "element.wood",
        "水": "element.water",
        "火": "element.fire",
        "土": "element.earth",
    }
    var key := str(key_by_element.get(element_value, ""))
    if key != "" and Localization.has_key(key):
        return Localization.t(key)
    return element_value
