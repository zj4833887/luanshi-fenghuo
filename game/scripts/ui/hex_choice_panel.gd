extends CanvasLayer

## Three-card hex augment picker. Opens above the battle HUD (layer 140), takes
## focus and waits for the local player to pick one card. Every peer builds the
## same offer from a shared seed, but each player picks for themselves; the
## chosen id is sent to the host through BattleAuthority.request_hex_choice.

const HexDatabase := preload("res://game/scripts/combat/hex_database.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")

signal hex_chosen(hex_id: String)

const CARD_SIZE := Vector2(380, 470)
const CARD_GAP := 28

var _root: Control
var _cards_box: HBoxContainer
var _title_label: Label
var _subtitle_label: Label
var _cards: Array[Button] = []
var _offers: Array = []
var _resolved: bool = false
var _is_open: bool = false

func _ready() -> void:
    layer = 140
    process_mode = Node.PROCESS_MODE_ALWAYS
    if _root == null:
        _build()

func _build() -> void:
    _root = Control.new()
    _root.name = "HexChoiceRoot"
    _root.set_anchors_preset(Control.PRESET_FULL_RECT)
    _root.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(_root)

    var dim := ColorRect.new()
    dim.name = "Dim"
    dim.color = Color(0.02, 0.018, 0.015, 0.80)
    dim.set_anchors_preset(Control.PRESET_FULL_RECT)
    dim.mouse_filter = Control.MOUSE_FILTER_STOP
    _root.add_child(dim)

    var center := CenterContainer.new()
    center.name = "Center"
    center.set_anchors_preset(Control.PRESET_FULL_RECT)
    _root.add_child(center)

    var column := VBoxContainer.new()
    column.name = "Column"
    column.add_theme_constant_override("separation", 16)
    column.alignment = BoxContainer.ALIGNMENT_CENTER
    center.add_child(column)

    _title_label = Label.new()
    _title_label.name = "Title"
    _title_label.text = Localization.t_or("hex.title", "海克斯强化 · 三选一")
    _title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _title_label.add_theme_font_size_override("font_size", 40)
    _title_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74))
    column.add_child(_title_label)

    _subtitle_label = Label.new()
    _subtitle_label.name = "Subtitle"
    _subtitle_label.text = Localization.t_or("hex.subtitle", "选择一项强化，本局永久生效")
    _subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _subtitle_label.add_theme_font_size_override("font_size", 20)
    _subtitle_label.add_theme_color_override("font_color", Color(0.72, 0.70, 0.64))
    column.add_child(_subtitle_label)

    _cards_box = HBoxContainer.new()
    _cards_box.name = "Cards"
    _cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
    _cards_box.add_theme_constant_override("separation", CARD_GAP)
    column.add_child(_cards_box)

    var hint := Label.new()
    hint.name = "Hint"
    hint.text = Localization.t_or("hex.hint", "← → 选择 · Enter / 手柄 A 确认")
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.add_theme_font_size_override("font_size", 16)
    hint.add_theme_color_override("font_color", Color(0.60, 0.58, 0.52))
    column.add_child(hint)

    visible = false

func open(offers: Array, subtitle_text: String = "") -> void:
    if _root == null:
        _build()
    _offers = offers.duplicate(true)
    _resolved = false
    _is_open = true
    visible = true
    if subtitle_text != "":
        _subtitle_label.text = subtitle_text
    for child in _cards_box.get_children():
        child.queue_free()
    _cards.clear()
    for index in _offers.size():
        var hex_entry: Dictionary = _offers[index]
        var card := _make_card(hex_entry, index)
        _cards_box.add_child(card)
        _cards.append(card)
    UIFactory.link_focus_horizontal(_cards)
    UIFactory.focus_first.call_deferred(_cards_box)

func is_open() -> bool:
    return _is_open

func get_offers() -> Array:
    return _offers.duplicate(true)

func choose_index(index: int) -> void:
    if _resolved or index < 0 or index >= _offers.size():
        return
    _resolved = true
    var hex_entry: Dictionary = _offers[index]
    for card in _cards:
        if is_instance_valid(card):
            card.disabled = true
    _is_open = false
    UIFactory.play_confirm()
    hex_chosen.emit(str(hex_entry.get("id", "")))
    visible = false

func _make_card(hex_entry: Dictionary, index: int) -> Button:
    var rarity := str(hex_entry.get("rarity", "silver"))
    var accent := HexDatabase.rarity_color(rarity)
    var card := Button.new()
    card.name = "HexCard%d" % index
    card.custom_minimum_size = CARD_SIZE
    card.focus_mode = Control.FOCUS_ALL
    card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    card.add_theme_stylebox_override("normal", UIFactory.make_card_style(accent, false))
    card.add_theme_stylebox_override("hover", UIFactory.make_card_style(accent, true))
    card.add_theme_stylebox_override("focus", UIFactory.make_card_style(accent, true))
    card.add_theme_stylebox_override("pressed", UIFactory.make_card_style(accent, true))
    card.add_theme_stylebox_override("disabled", UIFactory.make_card_style(accent.darkened(0.4), false))
    card.set_meta("hex_id", str(hex_entry.get("id", "")))
    card.set_meta("rarity", rarity)
    card.pressed.connect(_on_card_pressed.bind(index))
    card.focus_entered.connect(_on_card_focused.bind(card))
    card.mouse_entered.connect(_on_card_focused.bind(card))

    var margin := MarginContainer.new()
    margin.set_anchors_preset(Control.PRESET_FULL_RECT)
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    margin.add_theme_constant_override("margin_left", 26)
    margin.add_theme_constant_override("margin_right", 26)
    margin.add_theme_constant_override("margin_top", 22)
    margin.add_theme_constant_override("margin_bottom", 22)
    card.add_child(margin)

    var box := VBoxContainer.new()
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.add_theme_constant_override("separation", 12)
    box.alignment = BoxContainer.ALIGNMENT_CENTER
    margin.add_child(box)

    var rarity_label := Label.new()
    rarity_label.text = HexDatabase.rarity_name(rarity)
    rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    rarity_label.add_theme_font_size_override("font_size", 20)
    rarity_label.add_theme_color_override("font_color", accent.lightened(0.18))
    rarity_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.add_child(rarity_label)

    var icon_frame := PanelContainer.new()
    icon_frame.custom_minimum_size = Vector2(112, 112)
    icon_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    icon_frame.add_theme_stylebox_override(
        "panel", UIFactory.make_panel_style(Color(0.06, 0.055, 0.05, 0.96), accent, 2)
    )
    box.add_child(icon_frame)

    var icon := TextureRect.new()
    icon.custom_minimum_size = Vector2(88, 88)
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var icon_path := "res://assets/ui/icon/%s.png" % str(hex_entry.get("icon", "icon_scroll"))
    if ResourceLoader.exists(icon_path):
        icon.texture = load(icon_path)
    icon_frame.add_child(icon)

    var name_label := Label.new()
    name_label.text = HexDatabase.display_name(hex_entry)
    name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    name_label.add_theme_font_size_override("font_size", 30)
    name_label.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86))
    name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.add_child(name_label)

    var desc_label := Label.new()
    desc_label.text = HexDatabase.display_desc(hex_entry)
    desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    desc_label.custom_minimum_size = Vector2(320, 110)
    desc_label.add_theme_font_size_override("font_size", 20)
    desc_label.add_theme_color_override("font_color", Color(0.84, 0.82, 0.76))
    desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.add_child(desc_label)

    var pick_label := Label.new()
    pick_label.text = Localization.t_or("hex.pick", "选择此强化")
    pick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pick_label.add_theme_font_size_override("font_size", 18)
    pick_label.add_theme_color_override("font_color", accent.lightened(0.25))
    pick_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.add_child(pick_label)
    return card

func _on_card_pressed(index: int) -> void:
    choose_index(index)

func _on_card_focused(card: Button) -> void:
    if card != null and is_instance_valid(card) and not card.disabled:
        UIFactory._play_focus()
