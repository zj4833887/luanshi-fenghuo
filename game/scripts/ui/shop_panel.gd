extends CanvasLayer

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")

const CATALOG := [
    {"id": "G05", "price": 140},
    {"id": "H05", "price": 170},
    {"id": "R06", "price": 200},
]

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
    "R06": "icon_ring_crest",
    "T03": "icon_scroll",
    "C02": "icon_helmet_face",
}

signal purchased(item: Dictionary, price: int)
signal purchase_failed(reason: String)

var player: Node = null
var gold: int = 320
var owned_item_ids: Array[String] = []

var _cards: Array[Panel] = []
var _buy_buttons: Array[Button] = []
var _price_labels: Array[Label] = []
var _gold_label: Label
var _status_label: Label
var _close_button: Button

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    var ui_root := Control.new()
    ui_root.name = "UIRoot"
    ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(ui_root)
    UIFactory.apply_theme(ui_root)
    _build_ui(ui_root)
    refresh()

func _unhandled_input(event: InputEvent) -> void:
    if not visible:
        return
    if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
        close()
        get_viewport().set_input_as_handled()

func open(player_node: Node = null) -> void:
    if player_node != null:
        set_player(player_node)
    visible = true
    var focused := false
    for button in _buy_buttons:
        if button != null and not button.disabled:
            button.grab_focus()
            focused = true
            break
    if not focused and _close_button != null:
        _close_button.grab_focus()

func close() -> void:
    visible = false
    AudioDirector.play("ui_close", -6.0)
    if get_tree().paused and not _any_other_pause_owner():
        get_tree().paused = false

func _any_other_pause_owner() -> bool:
    var current := get_tree().current_scene
    if current == null:
        return false
    var pause_menu := current.get_node_or_null("PauseMenu")
    if pause_menu != null and pause_menu.visible:
        return true
    return false

func set_player(value: Node) -> void:
    player = value
    if player != null and player.has_signal("gold_changed"):
        if not player.gold_changed.is_connected(_on_player_gold_changed):
            player.gold_changed.connect(_on_player_gold_changed)
    refresh()

func current_gold() -> int:
    if player != null and is_instance_valid(player):
        return int(player.get("gold"))
    return gold

func purchase(index: int) -> bool:
    if index < 0 or index >= CATALOG.size():
        return false
    var entry: Dictionary = CATALOG[index]
    var price := int(entry["price"])
    var item := ItemDatabase.get_item(str(entry["id"]))
    if item.is_empty():
        purchase_failed.emit(Localization.t("shop.no_item"))
        return false
    if current_gold() < price:
        var no_gold_text := Localization.t("shop.no_gold")
        _set_status(no_gold_text, Color(0.86, 0.28, 0.22))
        purchase_failed.emit(no_gold_text)
        return false
    if player != null and is_instance_valid(player):
        var owner_id := int(player.get("network_owner_id"))
        if BattleAuthority != null:
            BattleAuthority.request_gold(owner_id, -price)
        elif player.has_method("receive_authority_gold"):
            player.receive_authority_gold(-price)
        if player.has_method("apply_item"):
            player.apply_item(item)
        elif player.has_method("receive_authority_item"):
            player.receive_authority_item(item)
    else:
        gold -= price
        owned_item_ids.append(str(entry["id"]))
    _set_status(Localization.format("shop.bought", {
        "name": Localization.data("item", str(item.get("id", "")), "name",
                str(item.get("name", Localization.t("item.fallback"))))
    }), Color(0.90, 0.74, 0.36))
    purchased.emit(item, price)
    refresh()
    return true

func refresh() -> void:
    var coins := current_gold()
    if _gold_label != null:
        _gold_label.text = "%d" % coins
    for index in _buy_buttons.size():
        var price := int(CATALOG[index]["price"])
        var affordable := coins >= price
        _buy_buttons[index].disabled = not affordable
        if _price_labels[index] != null:
            _price_labels[index].add_theme_color_override(
                "font_color",
                Color(0.94, 0.78, 0.38) if affordable else Color(0.62, 0.26, 0.22)
            )

func _on_player_gold_changed(_current: int) -> void:
    refresh()

func _build_ui(ui_root: Control) -> void:
    var backdrop := ColorRect.new()
    backdrop.name = "Backdrop"
    backdrop.color = Color(0.012, 0.015, 0.02, 0.60)
    backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui_root.add_child(backdrop)

    var center := Control.new()
    center.name = "Center"
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui_root.add_child(center)

    var frame := Panel.new()
    frame.name = "Frame"
    frame.custom_minimum_size = Vector2(1120, 820)
    frame.anchor_left = 0.5
    frame.anchor_top = 0.5
    frame.anchor_right = 0.5
    frame.anchor_bottom = 0.5
    frame.offset_left = -560.0
    frame.offset_top = -410.0
    frame.offset_right = 560.0
    frame.offset_bottom = 410.0
    frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
    frame.grow_vertical = Control.GROW_DIRECTION_BOTH
    var frame_style := UISkin.frame_style("panel", "panel_2", Color(0, 0, 0, 0), true)
    if frame_style != null:
        frame_style.modulate_color = Color(0.64, 0.59, 0.50)
        frame.add_theme_stylebox_override("panel", frame_style)
    center.add_child(frame)
    UIFactory.add_panel_gloss(frame)
    UIFactory.make_responsive(frame, Vector2(1120, 820))

    var margin := MarginContainer.new()
    margin.name = "Margin"
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 36)
    margin.add_theme_constant_override("margin_right", 36)
    margin.add_theme_constant_override("margin_top", 28)
    margin.add_theme_constant_override("margin_bottom", 26)
    frame.add_child(margin)

    var column := VBoxContainer.new()
    column.name = "Body"
    column.add_theme_constant_override("separation", 16)
    margin.add_child(column)

    var header := HBoxContainer.new()
    header.name = "Header"
    header.add_theme_constant_override("separation", 16)
    column.add_child(header)

    var title_box := VBoxContainer.new()
    title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title_box.add_theme_constant_override("separation", 4)
    header.add_child(title_box)
    var title := Label.new()
    title.name = "TitleLabel"
    title.text = Localization.t("shop.title")
    title.add_theme_font_size_override("font_size", 46)
    title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.76))
    title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
    title.add_theme_constant_override("outline_size", 6)
    title_box.add_child(title)
    var subtitle := Label.new()
    subtitle.name = "SubtitleLabel"
    subtitle.text = Localization.t("shop.subtitle")
    subtitle.add_theme_font_size_override("font_size", 16)
    subtitle.add_theme_color_override("font_color", Color(0.74, 0.68, 0.52))
    title_box.add_child(subtitle)

    header.add_child(_coin_block())

    var rule := ColorRect.new()
    rule.name = "GoldRule"
    rule.color = Color(0.72, 0.56, 0.24, 0.85)
    rule.custom_minimum_size = Vector2(0, 2)
    column.add_child(rule)

    var cards := HBoxContainer.new()
    cards.name = "Cards"
    cards.add_theme_constant_override("separation", 22)
    cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(cards)
    for index in CATALOG.size():
        var card := _make_card(index)
        _cards.append(card)
        cards.add_child(card)

    _status_label = Label.new()
    _status_label.name = "StatusLabel"
    _status_label.text = Localization.t("shop.status")
    _status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _status_label.add_theme_font_size_override("font_size", 15)
    _status_label.add_theme_color_override("font_color", Color(0.66, 0.62, 0.52))
    column.add_child(_status_label)
    column.add_child(UIFactory.make_hint_label())

    _close_button = Button.new()
    _close_button.name = "CloseButton"
    _close_button.text = Localization.t("ui.back")
    _close_button.custom_minimum_size = Vector2(240, 54)
    _close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    _style_button(_close_button)
    _close_button.pressed.connect(close)
    column.add_child(_close_button)
    UIFactory.link_focus_vertical(_buy_buttons + [_close_button])

func _coin_block() -> Control:
    var holder := HBoxContainer.new()
    holder.name = "GoldBox"
    holder.add_theme_constant_override("separation", 10)
    holder.alignment = BoxContainer.ALIGNMENT_END
    var coin := TextureRect.new()
    coin.name = "CoinIcon"
    coin.texture = load("res://assets/ui/icon/icon_coin_circle.png")
    coin.custom_minimum_size = Vector2(38, 38)
    coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    holder.add_child(coin)
    _gold_label = Label.new()
    _gold_label.name = "GoldLabel"
    _gold_label.text = "320"
    _gold_label.add_theme_font_size_override("font_size", 30)
    _gold_label.add_theme_color_override("font_color", Color(0.94, 0.78, 0.38))
    holder.add_child(_gold_label)
    return holder

func _make_card(index: int) -> Panel:
    var entry: Dictionary = CATALOG[index]
    var item := ItemDatabase.get_item(str(entry["id"]))
    var rarity := str(item.get("rarity", "白"))
    var accent: Color = RARITY_COLOR.get(rarity, Color(0.76, 0.77, 0.73))

    var card := Panel.new()
    card.name = "ShopCard%d" % index
    card.custom_minimum_size = Vector2(330, 480)
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var card_style := UISkin.frame_style("panel", "panel_5", Color(0, 0, 0, 0), false)
    if card_style != null:
        card_style.modulate_color = Color(1.0, 0.96, 0.88)
        card.add_theme_stylebox_override("panel", card_style)

    var strip := ColorRect.new()
    strip.name = "AccentStrip"
    strip.color = accent
    strip.anchor_right = 1.0
    strip.offset_bottom = 4.0
    strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(strip)

    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 24)
    margin.add_theme_constant_override("margin_right", 24)
    margin.add_theme_constant_override("margin_top", 24)
    margin.add_theme_constant_override("margin_bottom", 22)
    card.add_child(margin)

    var column := VBoxContainer.new()
    column.name = "CardBody"
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)

    var icon_holder := Panel.new()
    icon_holder.name = "IconHolder"
    icon_holder.custom_minimum_size = Vector2(0, 150)
    var icon_style := UISkin.frame_style("slot", "slot_%d" % (index + 1), Color(0, 0, 0, 0), false)
    if icon_style != null:
        icon_style.modulate_color = Color(1.0, 0.95, 0.86)
        icon_holder.add_theme_stylebox_override("panel", icon_style)
    column.add_child(icon_holder)

    var icon := TextureRect.new()
    icon.name = "ItemIcon"
    icon.texture = load("res://assets/ui/icon/%s.png" % _icon_for(item))
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    icon.offset_left = 26.0
    icon.offset_top = 18.0
    icon.offset_right = -26.0
    icon.offset_bottom = -18.0
    icon_holder.add_child(icon)

    column.add_child(_name_band(Localization.data("item", str(item.get("id", "")), "name",
            str(item.get("name", Localization.t("item.fallback")))), rarity))

    var rarity_label := Label.new()
    rarity_label.name = "ItemRarity"
    rarity_label.text = Localization.format("item.rarity_format", {
        "rarity": Localization.t_or("rarity.%s" % rarity, rarity)
    })
    rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    rarity_label.add_theme_font_size_override("font_size", 15)
    rarity_label.add_theme_color_override("font_color", accent)
    column.add_child(rarity_label)

    var desc := Label.new()
    desc.name = "ItemDesc"
    desc.text = Localization.data("item", str(item.get("id", "")), "desc",
            str(item.get("description", "")))
    desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    desc.custom_minimum_size = Vector2(0, 92)
    desc.add_theme_font_size_override("font_size", 15)
    desc.add_theme_color_override("font_color", Color(0.78, 0.76, 0.68))
    column.add_child(desc)

    var price_row := HBoxContainer.new()
    price_row.name = "PriceRow"
    price_row.alignment = BoxContainer.ALIGNMENT_CENTER
    price_row.add_theme_constant_override("separation", 8)
    column.add_child(price_row)
    var coin := TextureRect.new()
    coin.texture = load("res://assets/ui/icon/icon_coin_circle.png")
    coin.custom_minimum_size = Vector2(26, 26)
    coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    price_row.add_child(coin)
    var price_label := Label.new()
    price_label.name = "PriceLabel"
    price_label.text = str(int(entry["price"]))
    price_label.add_theme_font_size_override("font_size", 24)
    price_label.add_theme_color_override("font_color", Color(0.94, 0.78, 0.38))
    price_row.add_child(price_label)
    _price_labels.append(price_label)

    var buy := Button.new()
    buy.name = "BuyButton"
    buy.text = Localization.t("shop.buy")
    buy.custom_minimum_size = Vector2(0, 58)
    _style_button(buy)
    buy.pressed.connect(purchase.bind(index))
    column.add_child(buy)
    _buy_buttons.append(buy)

    return card

func _style_button(button: Button) -> void:
    var normal := UISkin.frame_style("button", "button_1", Color(0, 0, 0, 0), false)
    var hover := UISkin.frame_style("button", "button_2", Color(0, 0, 0, 0), false)
    var pressed := UISkin.frame_style("button", "button_3", Color(0, 0, 0, 0), false)
    var disabled := UISkin.frame_style("button", "button_5", Color(0, 0, 0, 0), false)
    if normal != null:
        button.add_theme_stylebox_override("normal", normal)
    if hover != null:
        button.add_theme_stylebox_override("hover", hover)
    if pressed != null:
        button.add_theme_stylebox_override("pressed", pressed)
    if disabled != null:
        button.add_theme_stylebox_override("disabled", disabled)
    button.add_theme_stylebox_override("focus", UIFactory.gold_focus_style())
    button.add_theme_font_size_override("font_size", 20)
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    button.focus_mode = Control.FOCUS_ALL
    if not button.mouse_entered.is_connected(button.grab_focus):
        button.mouse_entered.connect(button.grab_focus)

func _set_status(text: String, color: Color) -> void:
    if _status_label == null:
        return
    _status_label.text = text
    _status_label.add_theme_color_override("font_color", color)

func _rarity_index(rarity: String) -> int:
    match rarity:
        "绿", "锦囊":
            return 2
        "红", "诅咒":
            return 3
        "金":
            return 4
    return 1

func _icon_for(item: Dictionary) -> String:
    var item_id := str(item.get("id", ""))
    var dedicated := ItemDatabase.get_icon(item_id)
    if dedicated != "":
        return dedicated
    if ITEM_ICON.has(item_id):
        return str(ITEM_ICON[item_id])
    return str(ELEMENT_ICON.get(str(item.get("element", "无")), "icon_ring_crest"))

func _name_band(item_name: String, rarity: String) -> Control:
    var band := Control.new()
    band.name = "NameBand"
    band.custom_minimum_size = Vector2(0, 34)
    var bar := TextureRect.new()
    bar.name = "RarityBar"
    bar.texture = load("res://assets/ui/rarity/rarity_%d.png" % _rarity_index(rarity))
    bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    bar.stretch_mode = TextureRect.STRETCH_SCALE
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    band.add_child(bar)
    var label := Label.new()
    label.name = "ItemName"
    label.text = item_name
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 23)
    label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.80))
    label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    band.add_child(label)
    return band

func _gold_edge_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0, 0, 0, 0)
    style.border_color = Color(0.84, 0.67, 0.30, 0.85)
    style.set_border_width_all(1)
    style.draw_center = false
    return style
