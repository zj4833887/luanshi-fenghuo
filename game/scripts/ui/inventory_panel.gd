extends Control

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const CombatOverlay := preload("res://game/scripts/ui/combat_readability_overlay.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")

const COLS := 6
const ROWS := 4
const SLOT_COUNT := COLS * ROWS
const SLOT_SIZE := Vector2(96, 96)

const RARITY_INFO := {
    "白": {"index": 1, "color": Color(0.76, 0.77, 0.73), "label": "凡品"},
    "绿": {"index": 2, "color": Color(0.33, 0.78, 0.44), "label": "良品"},
    "红": {"index": 3, "color": Color(0.80, 0.21, 0.16), "label": "珍品"},
    "金": {"index": 4, "color": Color(0.92, 0.72, 0.30), "label": "传世"},
    "诅咒": {"index": 3, "color": Color(0.62, 0.24, 0.62), "label": "诅咒"},
    "锦囊": {"index": 2, "color": Color(0.36, 0.62, 0.80), "label": "锦囊"},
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

const PREVIEW_IDS := ["G05", "W05", "H04", "F03", "E04", "R01", "T03", "C02"]

signal inventory_toggled(open: bool)

var player: Node = null
var items: Array = []

var _slots: Array[Panel] = []
var _tooltip: Panel
var _tooltip_name: Label
var _tooltip_rarity: Label
var _tooltip_desc: Label
var _capacity_label: Label
var _hint_label: Label
var _close_button: Button = null

func _ready() -> void:
    UIFactory.apply_theme(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    process_mode = Node.PROCESS_MODE_ALWAYS
    _build_ui()
    if items.is_empty() and player == null:
        set_item_ids(PREVIEW_IDS)
    else:
        refresh()
    visible = false
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    _attach_readability_overlay.call_deferred()

## The inventory panel is a long-lived child of the battle HUD in every level,
## so it is the safe place to attach the external readability layer without
## touching game_hud.gd or the battle scene.
func _attach_readability_overlay() -> void:
    var host := get_parent()
    if host is CanvasLayer:
        CombatOverlay.attach_to_hud(host)

func _process(_delta: float) -> void:
    if _tooltip == null or not _tooltip.visible:
        return
    var viewport_size := get_viewport_rect().size
    var pos := get_global_mouse_position() + Vector2(20, 18)
    pos.x = maxf(pos.x, 8.0)
    pos.y = maxf(pos.y, 8.0)
    pos.x = minf(pos.x, viewport_size.x - _tooltip.size.x - 12.0)
    pos.y = minf(pos.y, viewport_size.y - _tooltip.size.y - 12.0)
    _tooltip.position = pos

func _input(event: InputEvent) -> void:
    if event is InputEventKey:
        var key := event as InputEventKey
        if not key.echo and key.pressed and key.keycode == KEY_TAB:
            toggle()
            get_viewport().set_input_as_handled()
        elif key.pressed and key.keycode == KEY_ESCAPE and visible:
            close()
            get_viewport().set_input_as_handled()

func set_player(value: Node) -> void:
    player = value
    refresh()

func set_item_ids(ids: Array) -> void:
    items.clear()
    for raw_id in ids:
        var item := ItemDatabase.get_item(str(raw_id))
        if not item.is_empty():
            items.append(item)
    refresh()

func open() -> void:
    visible = true
    mouse_filter = Control.MOUSE_FILTER_STOP
    refresh()
    if _close_button != null:
        _close_button.grab_focus()
    if not get_tree().paused:
        get_tree().paused = true
    inventory_toggled.emit(true)

func close() -> void:
    visible = false
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hide_tooltip()
    refresh()
    if get_tree().paused and not _other_modal_open():
        get_tree().paused = false
    inventory_toggled.emit(false)

## The pause menu and shop own the pause state themselves; only release it when
## nothing else is on screen asking for a frozen world.
func _other_modal_open() -> bool:
    var host := get_parent()
    if host == null:
        return false
    var pause_menu := host.get_node_or_null("PauseMenu") as CanvasItem
    if pause_menu != null and pause_menu.visible:
        return true
    for child in host.get_children():
        if child == self:
            continue
        var script_path := str(child.get_script().resource_path) if child.get_script() != null else ""
        if script_path.ends_with("shop_panel.gd") or script_path.ends_with("settings_panel.gd"):
            if (child is CanvasItem and (child as CanvasItem).visible) \
                    or (child is CanvasLayer and not child.get_children().is_empty()
                    and (child.get_child(0) as CanvasItem) != null
                    and (child.get_child(0) as CanvasItem).visible):
                return true
    return false

func toggle() -> void:
    if visible:
        close()
    else:
        open()

func refresh() -> void:
    if _slots.is_empty():
        return
    var source: Array = []
    if player != null and is_instance_valid(player) and "items" in player:
        for raw_id in player.items:
            var item := ItemDatabase.get_item(str(raw_id))
            if not item.is_empty():
                source.append(item)
    else:
        source = items
    for index in _slots.size():
        _fill_slot(_slots[index], source[index] if index < source.size() else {})
    if _capacity_label != null:
        _capacity_label.text = "%d / %d" % [mini(source.size(), SLOT_COUNT), SLOT_COUNT]
    if _hint_label != null:
        _hint_label.text = Localization.t("inventory.tab_close") if visible \
            else Localization.t("inventory.tab_open")

func _build_ui() -> void:
    var backdrop := ColorRect.new()
    backdrop.name = "Backdrop"
    backdrop.color = Color(0.012, 0.015, 0.02, 0.62)
    backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(backdrop)

    var center := CenterContainer.new()
    center.name = "Center"
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(center)

    var edge := Panel.new()
    edge.name = "GoldEdge"
    edge.custom_minimum_size = Vector2(868, 648)
    edge.add_theme_stylebox_override("panel", _gold_edge_style())
    edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    center.add_child(edge)

    var frame := Panel.new()
    frame.name = "Frame"
    frame.custom_minimum_size = Vector2(860, 640)
    frame.add_theme_stylebox_override("panel", _panel_style("panel_2", Color(0.64, 0.59, 0.50), true))
    center.add_child(frame)
    UIFactory.add_panel_gloss(frame)
    UIFactory.make_responsive(frame, Vector2(860, 640))

    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 30)
    margin.add_theme_constant_override("margin_right", 30)
    margin.add_theme_constant_override("margin_top", 24)
    margin.add_theme_constant_override("margin_bottom", 22)
    frame.add_child(margin)

    var column := VBoxContainer.new()
    column.name = "Body"
    column.add_theme_constant_override("separation", 14)
    margin.add_child(column)

    var header := HBoxContainer.new()
    header.name = "Header"
    header.add_theme_constant_override("separation", 18)
    column.add_child(header)
    header.add_child(_portrait_block())

    var title_box := VBoxContainer.new()
    title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title_box.add_theme_constant_override("separation", 4)
    header.add_child(title_box)

    var title := Label.new()
    title.name = "TitleLabel"
    title.text = Localization.t("inventory.title")
    title.add_theme_font_size_override("font_size", 44)
    title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.76))
    title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
    title.add_theme_constant_override("outline_size", 6)
    title_box.add_child(title)

    var subtitle := Label.new()
    subtitle.name = "SubtitleLabel"
    subtitle.text = Localization.t("inventory.subtitle")
    subtitle.add_theme_font_size_override("font_size", 16)
    subtitle.add_theme_color_override("font_color", Color(0.74, 0.68, 0.52))
    title_box.add_child(subtitle)

    var capacity_box := VBoxContainer.new()
    capacity_box.alignment = BoxContainer.ALIGNMENT_CENTER
    capacity_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    header.add_child(capacity_box)
    _capacity_label = Label.new()
    _capacity_label.name = "CapacityLabel"
    _capacity_label.text = "0 / 24"
    _capacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _capacity_label.add_theme_font_size_override("font_size", 26)
    _capacity_label.add_theme_color_override("font_color", Color(0.92, 0.74, 0.34))
    capacity_box.add_child(_capacity_label)

    _close_button = Button.new()
    _close_button.name = "CloseButton"
    _close_button.text = Localization.t("ui.back")
    _close_button.custom_minimum_size = Vector2(108, 46)
    _close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    _style_button(_close_button, "button_6", "button_2")
    _close_button.pressed.connect(close)
    header.add_child(_close_button)

    var rule := ColorRect.new()
    rule.name = "GoldRule"
    rule.color = Color(0.72, 0.56, 0.24, 0.85)
    rule.custom_minimum_size = Vector2(0, 2)
    column.add_child(rule)

    var grid := GridContainer.new()
    grid.name = "Grid"
    grid.columns = COLS
    grid.add_theme_constant_override("h_separation", 10)
    grid.add_theme_constant_override("v_separation", 10)
    column.add_child(grid)

    for index in SLOT_COUNT:
        var slot := _make_slot(index)
        _slots.append(slot)
        grid.add_child(slot)

    _hint_label = Label.new()
    _hint_label.name = "HintLabel"
    _hint_label.text = Localization.t("inventory.tab_close")
    _hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _hint_label.add_theme_font_size_override("font_size", 15)
    _hint_label.add_theme_color_override("font_color", Color(0.58, 0.56, 0.50))
    column.add_child(_hint_label)
    column.add_child(UIFactory.make_hint_label())

    _build_tooltip()

func _portrait_block() -> Control:
    var holder := Control.new()
    holder.name = "Portrait"
    holder.custom_minimum_size = Vector2(92, 92)
    var frame := TextureRect.new()
    frame.name = "PortraitFrame"
    frame.texture = load("res://assets/ui/portrait/frame_square_gold.png")
    frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    frame.stretch_mode = TextureRect.STRETCH_SCALE
    frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    holder.add_child(frame)
    var portrait := TextureRect.new()
    portrait.name = "PortraitTexture"
    portrait.texture = load("res://assets/portraits/guanyu.png")
    portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    portrait.offset_left = 4.0
    portrait.offset_top = 4.0
    portrait.offset_right = -4.0
    portrait.offset_bottom = -4.0
    holder.add_child(portrait)
    return holder

func _make_slot(index: int) -> Panel:
    var slot := Panel.new()
    slot.name = "Slot%d" % index
    slot.custom_minimum_size = SLOT_SIZE
    slot.mouse_filter = Control.MOUSE_FILTER_STOP
    var piece := "slot_%d" % ((index % 4) + 1)
    var style := _panel_style(piece, Color(0.62, 0.58, 0.48), false)
    slot.add_theme_stylebox_override("panel", style)

    var icon := TextureRect.new()
    icon.name = "Icon"
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    icon.offset_left = 14.0
    icon.offset_top = 14.0
    icon.offset_right = -14.0
    icon.offset_bottom = -14.0
    slot.add_child(icon)

    var badge := TextureRect.new()
    badge.name = "RarityBadge"
    badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    badge.stretch_mode = TextureRect.STRETCH_SCALE
    badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    badge.anchor_left = 0.5
    badge.anchor_right = 0.5
    badge.anchor_top = 1.0
    badge.anchor_bottom = 1.0
    badge.offset_left = -26.0
    badge.offset_top = -17.0
    badge.offset_right = 26.0
    badge.offset_bottom = -5.0
    slot.add_child(badge)

    var count := Label.new()
    count.name = "StackLabel"
    count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
    count.add_theme_font_size_override("font_size", 15)
    count.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
    count.anchor_left = 0.0
    count.anchor_top = 0.0
    count.anchor_right = 1.0
    count.anchor_bottom = 1.0
    count.offset_right = -8.0
    count.offset_bottom = -4.0
    count.mouse_filter = Control.MOUSE_FILTER_IGNORE
    slot.add_child(count)

    slot.mouse_entered.connect(_show_tooltip.bind(index))
    slot.mouse_exited.connect(_hide_tooltip)
    return slot

func _build_tooltip() -> void:
    _tooltip = Panel.new()
    _tooltip.name = "Tooltip"
    _tooltip.custom_minimum_size = Vector2(320, 120)
    _tooltip.size = Vector2(340, 150)
    _tooltip.add_theme_stylebox_override("panel", _panel_style("panel_3", Color(0.64, 0.59, 0.49), false))
    _tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _tooltip.z_index = 20
    add_child(_tooltip)

    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 16)
    margin.add_theme_constant_override("margin_right", 16)
    margin.add_theme_constant_override("margin_top", 12)
    margin.add_theme_constant_override("margin_bottom", 12)
    _tooltip.add_child(margin)

    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 6)
    margin.add_child(box)

    _tooltip_name = Label.new()
    _tooltip_name.name = "TooltipName"
    _tooltip_name.add_theme_font_size_override("font_size", 22)
    _tooltip_name.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
    box.add_child(_tooltip_name)

    _tooltip_rarity = Label.new()
    _tooltip_rarity.name = "TooltipRarity"
    _tooltip_rarity.add_theme_font_size_override("font_size", 15)
    box.add_child(_tooltip_rarity)

    _tooltip_desc = Label.new()
    _tooltip_desc.name = "TooltipDesc"
    _tooltip_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _tooltip_desc.add_theme_font_size_override("font_size", 15)
    _tooltip_desc.add_theme_color_override("font_color", Color(0.80, 0.78, 0.70))
    _tooltip_desc.custom_minimum_size = Vector2(300, 0)
    box.add_child(_tooltip_desc)

    _tooltip.visible = false

func _fill_slot(slot: Panel, item: Dictionary) -> void:
    var icon := slot.get_node("Icon") as TextureRect
    var badge := slot.get_node("RarityBadge") as TextureRect
    var count := slot.get_node("StackLabel") as Label
    var style := slot.get_theme_stylebox("panel") as StyleBoxTexture
    if item.is_empty():
        icon.texture = null
        badge.texture = null
        count.text = ""
        if style != null:
            style.modulate_color = Color(0.46, 0.46, 0.44, 0.55)
        slot.set_meta("item", {})
        return
    var rarity := _rarity_of(item)
    icon.texture = load("res://assets/ui/icon/%s.png" % _icon_for(item))
    icon.modulate = Color(1, 1, 1, 1)
    var badge_path := "res://assets/ui/rarity/rarity_%d.png" % int(rarity["index"])
    badge.texture = load(badge_path) if ResourceLoader.exists(badge_path) else null
    badge.modulate = Color(1, 1, 1, 0.95)
    count.text = ""
    if style != null:
        style.modulate_color = rarity["color"].lerp(Color.WHITE, 0.32)
    slot.set_meta("item", item)

func _show_tooltip(index: int) -> void:
    if index < 0 or index >= _slots.size():
        return
    var item: Dictionary = _slots[index].get_meta("item", {})
    if item.is_empty():
        _hide_tooltip()
        return
    var rarity := _rarity_of(item)
    var item_id := str(item.get("id", ""))
    _tooltip_name.text = Localization.data("item", item_id, "name",
            str(item.get("name", Localization.t("item.unknown"))))
    var rarity_key := "rarity.%s" % str(item.get("rarity", "白"))
    _tooltip_rarity.text = Localization.format("item.rarity_format", {
        "rarity": Localization.t_or(rarity_key, str(rarity["label"]))
    })
    _tooltip_rarity.add_theme_color_override("font_color", rarity["color"])
    _tooltip_desc.text = Localization.data("item", item_id, "desc", str(item.get("description", "")))
    _tooltip.visible = true
    _tooltip.size = Vector2(360, 176)

func _hide_tooltip() -> void:
    if _tooltip != null:
        _tooltip.visible = false

func _rarity_of(item: Dictionary) -> Dictionary:
    var key := str(item.get("rarity", "白"))
    return RARITY_INFO.get(key, RARITY_INFO["白"])

func _icon_for(item: Dictionary) -> String:
    var item_id := str(item.get("id", ""))
    var dedicated := ItemDatabase.get_icon(item_id)
    if dedicated != "":
        return dedicated
    if ITEM_ICON.has(item_id):
        return str(ITEM_ICON[item_id])
    var element := str(item.get("element", "无"))
    if item.get("talisman", false):
        return "icon_scroll"
    return ELEMENT_ICON.get(element, "icon_ring_crest")

func _panel_style(piece: String, tint: Color, wide: bool) -> StyleBoxTexture:
    var category := "panel" if piece.begins_with("panel") else "slot"
    var style := UISkin.frame_style(category, piece, Color(0, 0, 0, 0), wide)
    if style != null:
        style.modulate_color = tint
        return style
    return _fallback_texture_box(tint)

func _style_button(button: Button, normal: String, hover: String) -> void:
    var normal_style := UISkin.frame_style("button", normal, Color(0, 0, 0, 0), false)
    var hover_style := UISkin.frame_style("button", hover, Color(0, 0, 0, 0), false)
    var pressed_style := UISkin.frame_style("button", "button_3", Color(0, 0, 0, 0), false)
    if normal_style != null:
        button.add_theme_stylebox_override("normal", normal_style)
    if hover_style != null:
        button.add_theme_stylebox_override("hover", hover_style)
    if pressed_style != null:
        button.add_theme_stylebox_override("pressed", pressed_style)
    button.add_theme_stylebox_override("focus", UIFactory.gold_focus_style())
    button.add_theme_font_size_override("font_size", 17)
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    button.focus_mode = Control.FOCUS_ALL
    if not button.mouse_entered.is_connected(button.grab_focus):
        button.mouse_entered.connect(button.grab_focus)

func _fallback_texture_box(tint: Color) -> StyleBoxTexture:
    var dummy := StyleBoxTexture.new()
    dummy.modulate_color = tint
    var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
    image.fill(Color(0.04, 0.05, 0.06, 0.94))
    dummy.texture = ImageTexture.create_from_image(image)
    return dummy

func _gold_edge_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0, 0, 0, 0)
    style.border_color = Color(0.84, 0.67, 0.30, 0.85)
    style.set_border_width_all(1)
    style.draw_center = false
    return style
