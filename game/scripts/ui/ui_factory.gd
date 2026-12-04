extends RefCounted
class_name UIFactory

const INK := Color(0.035, 0.045, 0.055)
const INK_SOFT := Color(0.07, 0.085, 0.10)
const PAPER := Color(0.88, 0.86, 0.80)
const MUTED := Color(0.56, 0.60, 0.62)
const GOLD := Color(0.86, 0.68, 0.27)
const GOLD_DARK := Color(0.38, 0.28, 0.12)
const CYAN := Color(0.22, 0.78, 0.88)
const RED := Color(0.68, 0.16, 0.14)
const PURPLE := Color(0.48, 0.30, 0.72)

const CHAPTER_TEXTURES := {
    "chapter1": "res://art_design/09-guandu.png",
    "chapter2": "res://art_design/07-hulao.png",
    "chapter3": "res://art_design/09-guandu.png",
    "chapter4": "res://art_design/10-luoyang.png",
    "chapter5": "res://art_design/07-hulao.png",
    "hidden_nazhong": "res://art_design/08-altar.png",
    "hidden_beimang": "res://art_design/08-altar.png",
}

static func style_screen(root: Control, texture_path: String = "", dim: float = 0.78) -> void:
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var background := root.get_node_or_null("Background") as ColorRect
    if background != null:
        background.color = Color(0.012, 0.018, 0.024, dim)
        background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    if texture_path != "" and ResourceLoader.exists(texture_path):
        var backdrop := root.get_node_or_null("MenuBackdrop") as TextureRect
        if backdrop == null:
            backdrop = TextureRect.new()
            backdrop.name = "MenuBackdrop"
            root.add_child(backdrop)
            root.move_child(backdrop, 0)
        backdrop.texture = load(texture_path)
        backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
        backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
        backdrop.modulate = Color(0.78, 0.86, 0.92, 0.82)
    _ensure_accent(root, "TopAccent", 0.0, 0.0, 1.0, 0.0, 3.0, GOLD)
    _ensure_accent(root, "BottomAccent", 0.0, 1.0, 1.0, 1.0, -3.0, Color(0.38, 0.28, 0.12, 0.8))
    apply_theme(root)

static func apply_theme(root: Control) -> void:
    var theme := Theme.new()
    theme.default_font_size = 20
    theme.set_color("font_color", "Label", PAPER)
    theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
    theme.set_constant("shadow_offset_x", "Label", 2)
    theme.set_constant("shadow_offset_y", "Label", 2)

    theme.set_stylebox("normal", "Button", _button_box(Color(0.045, 0.058, 0.07, 0.92), GOLD_DARK, 1))
    theme.set_stylebox("hover", "Button", _button_box(Color(0.11, 0.10, 0.075, 0.98), GOLD, 2))
    theme.set_stylebox("pressed", "Button", _button_box(Color(0.35, 0.08, 0.07, 0.98), RED, 2))
    theme.set_stylebox("focus", "Button", _button_box(Color(0.16, 0.13, 0.07, 0.18), GOLD, 3))
    theme.set_stylebox("disabled", "Button", _button_box(Color(0.035, 0.04, 0.045, 0.72), Color(0.16, 0.17, 0.18), 1))
    theme.set_color("font_color", "Button", PAPER)
    theme.set_color("font_hover_color", "Button", Color(1.0, 0.90, 0.64))
    theme.set_color("font_pressed_color", "Button", Color(1.0, 0.92, 0.80))
    theme.set_color("font_disabled_color", "Button", Color(0.36, 0.37, 0.38))
    theme.set_font_size("font_size", "Button", 21)

    theme.set_stylebox("panel", "PanelContainer", _panel_box())
    theme.set_stylebox("panel", "Panel", _panel_box())
    theme.set_stylebox("normal", "LineEdit", _button_box(Color(0.025, 0.035, 0.045, 0.92), GOLD_DARK, 1))
    theme.set_stylebox("focus", "LineEdit", _button_box(Color(0.025, 0.035, 0.045, 0.92), CYAN, 2))
    theme.set_color("font_color", "LineEdit", PAPER)
    theme.set_color("font_placeholder_color", "LineEdit", MUTED)
    theme.set_font_size("font_size", "LineEdit", 18)

    theme.set_stylebox("background", "ProgressBar", _bar_box(Color(0.03, 0.04, 0.045, 0.9), Color(0.16, 0.17, 0.18)))
    theme.set_stylebox("fill", "ProgressBar", _bar_box(Color(0.66, 0.12, 0.10), Color(0.94, 0.34, 0.20)))
    theme.set_font_size("font_size", "ProgressBar", 14)
    theme.set_color("font_color", "ProgressBar", PAPER)
    root.theme = theme

static func prepare_button(button: Button, min_size: Vector2 = Vector2(560, 66)) -> void:
    button.custom_minimum_size = min_size
    button.focus_mode = Control.FOCUS_ALL
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    button.alignment = HORIZONTAL_ALIGNMENT_CENTER
    if not button.pressed.is_connected(_play_click):
        button.pressed.connect(_play_click)
    if not button.focus_entered.is_connected(_play_focus):
        button.focus_entered.connect(_play_focus)
    if not button.mouse_entered.is_connected(button.grab_focus):
        button.mouse_entered.connect(button.grab_focus)

static func make_panel_style(
    fill: Color = Color(0.035, 0.048, 0.06, 0.88),
    border: Color = Color(0.34, 0.29, 0.18, 0.85),
    width: int = 1
) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    style.set_border_width_all(width)
    style.set_corner_radius_all(3)
    style.content_margin_left = 20.0
    style.content_margin_right = 20.0
    style.content_margin_top = 16.0
    style.content_margin_bottom = 16.0
    return style

static func make_card_style(accent: Color, selected: bool = false) -> StyleBoxFlat:
    var fill := Color(0.055, 0.068, 0.078, 0.94)
    if selected:
        fill = Color(0.12, 0.095, 0.065, 0.98)
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = accent if selected else accent.darkened(0.35)
    style.border_width_left = 5
    style.border_width_right = 1
    style.border_width_top = 1
    style.border_width_bottom = 1
    style.set_corner_radius_all(2)
    style.content_margin_left = 24.0
    style.content_margin_right = 20.0
    style.content_margin_top = 14.0
    style.content_margin_bottom = 14.0
    return style

static func focus_first(root: Node) -> bool:
    for child in root.get_children():
        if child is Button:
            var button := child as Button
            if button.visible and not button.disabled and button.focus_mode != Control.FOCUS_NONE:
                button.grab_focus()
                return true
        if focus_first(child):
            return true
    return false

static func add_back_button(root: Control, text: String, callback: Callable) -> Button:
    var existing := root.get_node_or_null("BackButton") as Button
    if existing != null:
        prepare_button(existing, Vector2(240, 54))
        existing.pressed.connect(callback)
        return existing
    var button := Button.new()
    button.name = "BackButton"
    button.text = text
    button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    button.offset_left = 72.0
    button.offset_top = -108.0
    button.offset_right = 312.0
    button.offset_bottom = -54.0
    root.add_child(button)
    prepare_button(button, Vector2(240, 54))
    button.pressed.connect(callback)
    return button

static func add_header(root: Control, title: String, subtitle: String = "") -> Label:
    var existing := root.get_node_or_null("Title") as Label
    if existing == null:
        existing = Label.new()
        existing.name = "Title"
        root.add_child(existing)
    existing.text = title
    existing.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    existing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    existing.add_theme_font_size_override("font_size", 44)
    existing.add_theme_color_override("font_color", Color(1.0, 0.94, 0.80))
    existing.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.9))
    existing.add_theme_constant_override("outline_size", 6)
    existing.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    existing.offset_left = 76.0
    existing.offset_top = 42.0
    existing.offset_right = 1000.0
    existing.offset_bottom = 116.0
    var subtitle_label := root.get_node_or_null("Subtitle") as Label
    if subtitle_label == null:
        subtitle_label = Label.new()
        subtitle_label.name = "Subtitle"
        root.add_child(subtitle_label)
    subtitle_label.text = subtitle
    subtitle_label.add_theme_font_size_override("font_size", 16)
    subtitle_label.add_theme_color_override("font_color", Color(0.56, 0.72, 0.76))
    subtitle_label.position = Vector2(80, 116)
    subtitle_label.size = Vector2(1100, 28)
    return existing

static func add_corner_mark(root: Control, text: String) -> Label:
    var label := root.get_node_or_null("CornerMark") as Label
    if label == null:
        label = Label.new()
        label.name = "CornerMark"
        root.add_child(label)
    label.text = text
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    label.add_theme_font_size_override("font_size", 14)
    label.add_theme_color_override("font_color", GOLD)
    label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    label.offset_left = -720.0
    label.offset_top = 56.0
    label.offset_right = -76.0
    label.offset_bottom = 82.0
    return label

static func chapter_texture(chapter_id: String) -> String:
    var path := "res://assets/backgrounds/%s.png" % chapter_id
    if ResourceLoader.exists(path):
        return path
    return "res://assets/backgrounds/chapter1.png"

static func play_confirm() -> void:
    if AudioDirector != null:
        AudioDirector.play("ui_confirm", -3.0)

static func _play_click() -> void:
    if AudioDirector != null:
        AudioDirector.play("ui_click", -4.0)

static func _play_focus() -> void:
    if AudioDirector != null:
        AudioDirector.play("ui_click", -16.0, 1.22)

static func _ensure_accent(
    root: Control,
    node_name: String,
    anchor_left: float,
    anchor_top: float,
    anchor_right: float,
    anchor_bottom: float,
    bottom_offset: float,
    color: Color
) -> void:
    var line := root.get_node_or_null(node_name) as ColorRect
    if line == null:
        line = ColorRect.new()
        line.name = node_name
        line.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.add_child(line)
    line.color = color
    line.anchor_left = anchor_left
    line.anchor_top = anchor_top
    line.anchor_right = anchor_right
    line.anchor_bottom = anchor_bottom
    line.offset_left = 0.0
    line.offset_top = 0.0 if anchor_top < 0.5 else bottom_offset
    line.offset_right = 0.0
    line.offset_bottom = 3.0 if anchor_top < 0.5 else 0.0

static func _button_box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    style.set_border_width_all(width)
    style.set_corner_radius_all(2)
    style.content_margin_left = 22.0
    style.content_margin_right = 22.0
    style.content_margin_top = 10.0
    style.content_margin_bottom = 10.0
    style.shadow_color = Color(0, 0, 0, 0.28)
    style.shadow_size = 4
    return style

static func _panel_box() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.035, 0.048, 0.06, 0.88)
    style.border_color = Color(0.34, 0.29, 0.18, 0.85)
    style.set_border_width_all(1)
    style.set_corner_radius_all(3)
    style.content_margin_left = 22.0
    style.content_margin_right = 22.0
    style.content_margin_top = 18.0
    style.content_margin_bottom = 18.0
    return style

static func _bar_box(fill: Color, border: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    style.set_border_width_all(1)
    style.set_corner_radius_all(1)
    return style
