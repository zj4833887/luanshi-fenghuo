extends Control

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")

const RARITY_COLOR := {
    "白": Color(0.76, 0.77, 0.73),
    "绿": Color(0.33, 0.78, 0.44),
    "红": Color(0.80, 0.21, 0.16),
    "金": Color(0.92, 0.72, 0.30),
    "诅咒": Color(0.62, 0.24, 0.62),
    "锦囊": Color(0.36, 0.62, 0.80),
}

const ELEMENT_ICON := {
    "金": "icon_sword_1",
    "木": "icon_leaf_stem",
    "水": "icon_waves",
    "火": "icon_funnel",
    "土": "icon_shield_round",
    "无": "icon_ring_crest",
    "诅咒": "icon_scroll",
}

const ITEM_ICON := {
    "G05": "icon_bell",
    "F05": "icon_flag_red",
    "R01": "icon_sword_1",
    "R03": "icon_sword_3",
    "T03": "icon_scroll",
    "C02": "icon_helmet_face",
}

const DEMO_REWARDS := [
    {"id": "R01", "name": "青龙偃月刀碎片", "element": "无", "rarity": "金"},
    {"id": "F05", "name": "焚天幡", "element": "火", "rarity": "红"},
    {"id": "W05", "name": "神农鼎", "element": "木", "rarity": "红"},
    {"id": "T03", "name": "回春锦囊", "element": "无", "rarity": "锦囊"},
]

signal restart_requested
signal map_requested

@export var auto_demo: bool = true

var _frame: Panel
var _title_label: Label
var _subtitle_label: Label
var _kill_label: Label
var _gold_label: Label
var _damage_label: Label
var _time_label: Label
var _reward_title_label: Label
var _reward_list: HBoxContainer
var _again_button: Button
var _map_button: Button
var _stat_captions: Dictionary = {}
var _already_shown: bool = false
var _last_victory: bool = true

func _ready() -> void:
    UIFactory.apply_theme(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_ui()
    _apply_localization()
    if not GameSettings.language_changed.is_connected(_apply_localization):
        GameSettings.language_changed.connect(_apply_localization)
    if auto_demo:
        show_result(true, 12, 340, DEMO_REWARDS, 860, 307.0)

func show_result(
    victory: bool,
    kills: int = 0,
    gold: int = 0,
    rewards: Array = [],
    damage_taken: int = 0,
    duration_seconds: float = 0.0
) -> void:
    _already_shown = true
    _last_victory = victory
    _title_label.text = Localization.t("result.victory" if victory else "result.defeat")
    _title_label.add_theme_color_override(
        "font_color",
        Color(0.95, 0.91, 0.80) if victory else Color(0.86, 0.24, 0.19)
    )
    _subtitle_label.text = Localization.t(
        "result.subtitle_victory" if victory else "result.subtitle_defeat"
    )
    _kill_label.text = str(kills)
    _gold_label.text = str(gold)
    if _damage_label != null:
        _damage_label.text = str(damage_taken)
    if _time_label != null:
        _time_label.text = _format_duration(duration_seconds)
    _rebuild_rewards(rewards)
    visible = true
    _play_intro()
    if _again_button != null:
        _again_button.grab_focus()

func _build_ui() -> void:
    var backdrop := ColorRect.new()
    backdrop.name = "Backdrop"
    backdrop.color = Color(0.010, 0.012, 0.016, 0.90)
    backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(backdrop)

    var glow_top := ColorRect.new()
    glow_top.name = "GlowTop"
    glow_top.color = Color(0.84, 0.66, 0.27, 0.10)
    glow_top.anchor_right = 1.0
    glow_top.offset_bottom = 220.0
    glow_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(glow_top)

    var center := Control.new()
    center.name = "Center"
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(center)

    _frame = Panel.new()
    _frame.name = "Frame"
    _frame.custom_minimum_size = Vector2(1080, 820)
    _frame.anchor_left = 0.5
    _frame.anchor_top = 0.5
    _frame.anchor_right = 0.5
    _frame.anchor_bottom = 0.5
    _frame.offset_left = -540.0
    _frame.offset_top = -410.0
    _frame.offset_right = 540.0
    _frame.offset_bottom = 410.0
    _frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
    _frame.grow_vertical = Control.GROW_DIRECTION_BOTH
    var frame_style := UISkin.frame_style("panel", "panel_2", Color(0, 0, 0, 0), true)
    if frame_style != null:
        frame_style.modulate_color = Color(0.64, 0.59, 0.50)
        _frame.add_theme_stylebox_override("panel", frame_style)
    center.add_child(_frame)
    UIFactory.add_panel_gloss(_frame)
    UIFactory.make_responsive(_frame, Vector2(1080, 820))

    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 52)
    margin.add_theme_constant_override("margin_right", 52)
    margin.add_theme_constant_override("margin_top", 34)
    margin.add_theme_constant_override("margin_bottom", 32)
    _frame.add_child(margin)

    var column := VBoxContainer.new()
    column.name = "Body"
    column.add_theme_constant_override("separation", 14)
    margin.add_child(column)

    _title_label = Label.new()
    _title_label.name = "TitleLabel"
    _title_label.text = Localization.t("result.victory")
    _title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _title_label.add_theme_font_size_override("font_size", 92)
    _title_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
    _title_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.95))
    _title_label.add_theme_constant_override("outline_size", 14)
    _title_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
    column.add_child(_title_label)

    _subtitle_label = Label.new()
    _subtitle_label.name = "SubtitleLabel"
    _subtitle_label.text = Localization.t("result.subtitle_victory")
    _subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _subtitle_label.add_theme_font_size_override("font_size", 18)
    _subtitle_label.add_theme_color_override("font_color", Color(0.76, 0.66, 0.44))
    column.add_child(_subtitle_label)

    var rule_top := ColorRect.new()
    rule_top.name = "GoldRule"
    rule_top.color = Color(0.72, 0.56, 0.24, 0.85)
    rule_top.custom_minimum_size = Vector2(0, 2)
    column.add_child(rule_top)

    var content := HBoxContainer.new()
    content.name = "Content"
    content.add_theme_constant_override("separation", 30)
    content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(content)
    content.add_child(_portrait_block())
    content.add_child(_stats_block())

    var reward_panel := Panel.new()
    reward_panel.name = "RewardPanel"
    reward_panel.custom_minimum_size = Vector2(0, 190)
    var reward_style := UISkin.frame_style("panel", "panel_5", Color(0, 0, 0, 0), false)
    if reward_style != null:
        reward_style.modulate_color = Color(0.70, 0.62, 0.44)
        reward_panel.add_theme_stylebox_override("panel", reward_style)
    column.add_child(reward_panel)

    var reward_margin := MarginContainer.new()
    reward_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    reward_margin.add_theme_constant_override("margin_left", 20)
    reward_margin.add_theme_constant_override("margin_right", 20)
    reward_margin.add_theme_constant_override("margin_top", 12)
    reward_margin.add_theme_constant_override("margin_bottom", 12)
    reward_panel.add_child(reward_margin)

    var reward_column := VBoxContainer.new()
    reward_column.add_theme_constant_override("separation", 8)
    reward_margin.add_child(reward_column)
    _reward_title_label = Label.new()
    _reward_title_label.name = "RewardTitle"
    _reward_title_label.text = Localization.t("result.rewards")
    _reward_title_label.add_theme_font_size_override("font_size", 20)
    _reward_title_label.add_theme_color_override("font_color", Color(0.92, 0.76, 0.40))
    reward_column.add_child(_reward_title_label)

    _reward_list = HBoxContainer.new()
    _reward_list.name = "RewardList"
    _reward_list.add_theme_constant_override("separation", 14)
    _reward_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    reward_column.add_child(_reward_list)

    var hint := UIFactory.make_hint_label()
    column.add_child(hint)

    var buttons := HBoxContainer.new()
    buttons.name = "Buttons"
    buttons.alignment = BoxContainer.ALIGNMENT_CENTER
    buttons.add_theme_constant_override("separation", 26)
    column.add_child(buttons)

    _again_button = Button.new()
    _again_button.name = "AgainButton"
    _again_button.text = Localization.t("result.again")
    _again_button.custom_minimum_size = Vector2(300, 66)
    _style_button(_again_button, "button_3", "button_2", "button_4")
    _again_button.pressed.connect(_on_again)
    buttons.add_child(_again_button)

    _map_button = Button.new()
    _map_button.name = "MapButton"
    _map_button.text = Localization.t("result.map")
    _map_button.custom_minimum_size = Vector2(300, 66)
    _style_button(_map_button, "button_1", "button_2", "button_4")
    _map_button.pressed.connect(_on_map)
    buttons.add_child(_map_button)
    UIFactory.link_focus_horizontal([_again_button, _map_button])

func _portrait_block() -> Control:
    var holder := Control.new()
    holder.name = "Portrait"
    holder.custom_minimum_size = Vector2(220, 260)
    var portrait := TextureRect.new()
    portrait.name = "PortraitTexture"
    portrait.texture = load("res://assets/portraits/guanyu.png")
    portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    portrait.offset_left = 5.0
    portrait.offset_top = 5.0
    portrait.offset_right = -5.0
    portrait.offset_bottom = -5.0
    var frame := TextureRect.new()
    frame.name = "PortraitFrame"
    frame.texture = load("res://assets/ui/portrait/frame_square_gold.png")
    frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    frame.stretch_mode = TextureRect.STRETCH_SCALE
    frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    holder.add_child(frame)
    holder.add_child(portrait)
    return holder

func _stats_block() -> Control:
    var grid := GridContainer.new()
    grid.name = "Stats"
    grid.columns = 2
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    grid.add_theme_constant_override("h_separation", 14)
    grid.add_theme_constant_override("v_separation", 14)
    var entries := [
        [Localization.t("result.kills"), "12", Color(0.90, 0.34, 0.26), "KillLabel"],
        [Localization.t("result.gold"), "340", Color(0.94, 0.78, 0.38), "GoldLabel"],
        [Localization.t("result.damage"), "0", Color(0.82, 0.30, 0.48), "DamageLabel"],
        [Localization.t("result.time"), "--", Color(0.40, 0.76, 0.82), "TimeLabel"],
    ]
    for entry in entries:
        var block := UIFactory.make_stat_block(
            str(entry[0]), str(entry[1]), entry[2] as Color, str(entry[3])
        )
        grid.add_child(block)
        var caption_label := block.find_child("Caption", true, false) as Label
        if caption_label != null:
            _stat_captions[str(entry[3])] = caption_label
        var value_label := block.find_child(str(entry[3]), true, false) as Label
        if str(entry[3]) == "KillLabel":
            _kill_label = value_label
        elif str(entry[3]) == "GoldLabel":
            _gold_label = value_label
        elif str(entry[3]) == "DamageLabel":
            _damage_label = value_label
        elif str(entry[3]) == "TimeLabel":
            _time_label = value_label
    return grid

func _format_duration(seconds: float) -> String:
    if seconds <= 0.0:
        return "--"
    var total := int(seconds)
    return "%02d:%02d" % [int(total / 60.0), total % 60]

func _stat_row(caption: String, label_name: String, value: String, accent: Color) -> Control:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)
    var caption_label := Label.new()
    caption_label.text = caption
    caption_label.custom_minimum_size = Vector2(96, 0)
    caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    caption_label.add_theme_font_size_override("font_size", 20)
    caption_label.add_theme_color_override("font_color", Color(0.70, 0.66, 0.54))
    row.add_child(caption_label)
    var value_label := Label.new()
    value_label.name = label_name
    value_label.text = value
    value_label.add_theme_font_size_override("font_size", 54)
    value_label.add_theme_color_override("font_color", accent)
    value_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
    value_label.add_theme_constant_override("outline_size", 8)
    row.add_child(value_label)
    if label_name == "KillLabel":
        _kill_label = value_label
    elif label_name == "GoldLabel":
        _gold_label = value_label
    return row

func _rebuild_rewards(rewards: Array) -> void:
    for child in _reward_list.get_children():
        _reward_list.remove_child(child)
        child.queue_free()
    if rewards.is_empty():
        var empty := Label.new()
        empty.name = "RewardEmpty"
        empty.text = Localization.t("result.empty_rewards")
        empty.add_theme_font_size_override("font_size", 16)
        empty.add_theme_color_override("font_color", Color(0.56, 0.54, 0.48))
        _reward_list.add_child(empty)
        return
    for index in rewards.size():
        var item: Dictionary = rewards[index]
        _reward_list.add_child(_reward_card(index, item))

func _reward_card(index: int, item: Dictionary) -> Panel:
    var rarity := str(item.get("rarity", "白"))
    var accent: Color = RARITY_COLOR.get(rarity, Color(0.76, 0.77, 0.73))
    var card := Panel.new()
    card.name = "RewardCard%d" % index
    card.custom_minimum_size = Vector2(150, 120)
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var style := UISkin.frame_style("slot", "slot_%d" % ((index % 4) + 1), Color(0, 0, 0, 0), false)
    if style != null:
        style.modulate_color = accent
        card.add_theme_stylebox_override("panel", style)

    var icon := TextureRect.new()
    icon.name = "ItemIcon"
    icon.texture = load("res://assets/ui/icon/%s.png" % _icon_for(item))
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    icon.anchor_bottom = 1.0
    icon.anchor_right = 1.0
    icon.offset_left = 20.0
    icon.offset_top = 6.0
    icon.offset_right = -20.0
    icon.offset_bottom = -38.0
    card.add_child(icon)

    var label := Label.new()
    label.name = "ItemName"
    label.text = Localization.data("item", str(item.get("id", "")), "name",
            str(item.get("name", Localization.t("result.item_fallback"))))
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
    label.add_theme_font_size_override("font_size", 14)
    label.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.25))
    label.anchor_top = 1.0
    label.anchor_right = 1.0
    label.anchor_bottom = 1.0
    label.offset_left = 4.0
    label.offset_right = -4.0
    label.offset_top = -34.0
    label.offset_bottom = -6.0
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(label)
    return card

func _style_button(button: Button, normal: String, hover: String, pressed: String) -> void:
    var normal_style := UISkin.frame_style("button", normal, Color(0, 0, 0, 0), false)
    var hover_style := UISkin.frame_style("button", hover, Color(0, 0, 0, 0), false)
    var pressed_style := UISkin.frame_style("button", pressed, Color(0, 0, 0, 0), false)
    if normal_style != null:
        button.add_theme_stylebox_override("normal", normal_style)
    if hover_style != null:
        button.add_theme_stylebox_override("hover", hover_style)
    if pressed_style != null:
        button.add_theme_stylebox_override("pressed", pressed_style)
    button.add_theme_stylebox_override("focus", UIFactory.gold_focus_style())
    button.add_theme_font_size_override("font_size", 24)
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    button.focus_mode = Control.FOCUS_ALL
    if not button.mouse_entered.is_connected(button.grab_focus):
        button.mouse_entered.connect(button.grab_focus)

func _apply_localization(_language: String = "") -> void:
    if _subtitle_label != null and not _already_shown:
        _subtitle_label.text = Localization.t("result.subtitle_victory")
    if _reward_title_label != null:
        _reward_title_label.text = Localization.t("result.rewards")
    if _again_button != null:
        _again_button.text = Localization.t("result.again")
    if _map_button != null:
        _map_button.text = Localization.t("result.map")
    var caption_keys := {
        "KillLabel": "result.kills",
        "GoldLabel": "result.gold",
        "DamageLabel": "result.damage",
        "TimeLabel": "result.time",
    }
    for label_name in caption_keys.keys():
        var caption := _stat_captions.get(label_name) as Label
        if caption != null:
            caption.text = Localization.t(str(caption_keys[label_name]))
    var empty_reward: Label = null
    if _reward_list != null:
        empty_reward = _reward_list.get_node_or_null("RewardEmpty") as Label
    if empty_reward != null:
        empty_reward.text = Localization.t("result.empty_rewards")
    if _already_shown and _title_label != null:
        _title_label.text = Localization.t("result.victory" if _last_victory else "result.defeat")
        _subtitle_label.text = Localization.t(
            "result.subtitle_victory" if _last_victory else "result.subtitle_defeat"
        )

func _play_intro() -> void:
    if _frame == null:
        return
    _frame.modulate.a = 0.0
    var tween := create_tween()
    tween.set_parallel(true)
    tween.set_trans(Tween.TRANS_CUBIC)
    tween.set_ease(Tween.EASE_OUT)
    tween.tween_property(_frame, "modulate:a", 1.0, 0.35)
    if _title_label != null:
        _title_label.modulate.a = 0.0
        tween.tween_property(_title_label, "modulate:a", 1.0, 0.5)

func _on_again() -> void:
    UIFactory.play_confirm()
    restart_requested.emit()

func _on_map() -> void:
    UIFactory.play_confirm()
    map_requested.emit()

func _icon_for(item: Dictionary) -> String:
    var item_id := str(item.get("id", ""))
    var dedicated := ItemDatabase.get_icon(item_id)
    if dedicated != "":
        return dedicated
    if ITEM_ICON.has(item_id):
        return str(ITEM_ICON[item_id])
    return str(ELEMENT_ICON.get(str(item.get("element", "无")), "icon_ring_crest"))
