extends RefCounted
class_name UIFactory

const Localization := preload("res://game/scripts/meta/localization.gd")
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
        # Slow Ken Burns drift: a frozen menu painting reads as a placeholder,
        # a breathing one reads as a title screen.
        if not backdrop.has_meta("ken_burns"):
            backdrop.set_meta("ken_burns", true)
            backdrop.pivot_offset = root.size * 0.5
            backdrop.scale = Vector2(1.035, 1.035)
            var drift := backdrop.create_tween().set_loops()
            drift.tween_property(backdrop, "scale", Vector2(1.075, 1.075), 16.0) \
                .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
            drift.tween_property(backdrop, "scale", Vector2(1.035, 1.035), 16.0) \
                .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _add_menu_embers(root)
    _ensure_accent(root, "TopAccent", 0.0, 0.0, 1.0, 0.0, 3.0, GOLD)
    _ensure_accent(root, "BottomAccent", 0.0, 1.0, 1.0, 1.0, -3.0, Color(0.38, 0.28, 0.12, 0.8))
    apply_theme(root)

## Sparse embers drifting up from the lower edge. They sit between the painted
## backdrop and the buttons so the screen breathes without hurting readability.
static func _add_menu_embers(root: Control) -> void:
    if root.get_node_or_null("MenuEmbers") != null:
        return
    var viewport_size := root.get_viewport_rect().size
    if viewport_size.x <= 0.0:
        viewport_size = Vector2(1920.0, 1080.0)
    var embers := CPUParticles2D.new()
    embers.name = "MenuEmbers"
    embers.amount = 36
    embers.lifetime = 9.0
    embers.preprocess = 5.0
    embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
    embers.emission_rect_extents = Vector2(viewport_size.x * 0.34, 18.0)
    embers.position = Vector2(viewport_size.x * 0.7, viewport_size.y + 10.0)
    embers.direction = Vector2(-0.25, -1.0)
    embers.spread = 18.0
    embers.gravity = Vector2(-5.0, -16.0)
    embers.initial_velocity_min = 8.0
    embers.initial_velocity_max = 28.0
    embers.scale_amount_min = 1.2
    embers.scale_amount_max = 3.4
    embers.color = Color(1.0, 0.58, 0.24, 0.45)
    embers.local_coords = false
    embers.texture = _make_ember_texture()
    root.add_child(embers)
    root.move_child(embers, 1)

static func _make_ember_texture() -> GradientTexture2D:
    var gradient := Gradient.new()
    gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
    gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
    var texture := GradientTexture2D.new()
    texture.width = 32
    texture.height = 32
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5, 0.5)
    texture.fill_to = Vector2(1.0, 0.5)
    return texture

static func apply_theme(root: Control) -> void:
    if root == null:
        return
    if root.theme != null and bool(root.theme.get_meta("luanshi_theme", false)):
        return
    root.theme = build_theme()

## Single shared Theme resource (4.2). Built once per process and reused by every
## screen so menus, panels and HUD stop drifting apart. Kept in code so it is
## always in sync with the UISkin atlas and the ink/gold palette; callers can
## still override individual controls where a card needs its own accent.
static var _shared_theme: Theme = null

static func build_theme() -> Theme:
    if _shared_theme != null:
        return _shared_theme
    var theme := Theme.new()
    theme.set_meta("luanshi_theme", true)
    var serif := SystemFont.new()
    serif.font_names = PackedStringArray([
        "Noto Serif CJK SC", "Source Han Serif SC", "STSong", "SimSun", "Songti SC", "serif",
    ])
    serif.font_weight = 700
    theme.default_font = serif
    theme.default_font_size = 20
    theme.set_color("font_color", "Label", PAPER)
    theme.set_color("font_outline_color", "Label", Color(0.01, 0.014, 0.02, 0.72))
    theme.set_constant("outline_size", "Label", 3)
    theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
    theme.set_constant("shadow_offset_x", "Label", 2)
    theme.set_constant("shadow_offset_y", "Label", 2)

    theme.set_stylebox("normal", "Button", _atlas_or_flat("button", "button_1",
        _button_box(Color(0.042, 0.052, 0.062, 0.96), Color(0.38, 0.30, 0.15, 0.95), 1)))
    theme.set_stylebox("hover", "Button", _atlas_or_flat("button", "button_2",
        _button_box(Color(0.145, 0.118, 0.072, 1.0), GOLD, 2)))
    theme.set_stylebox("pressed", "Button", _atlas_or_flat("button", "button_3",
        _button_box(Color(0.34, 0.075, 0.058, 1.0), Color(0.98, 0.55, 0.30, 1.0), 2)))
    theme.set_stylebox("focus", "Button", gold_focus_style())
    theme.set_stylebox("disabled", "Button", _atlas_or_flat("button", "button_5",
        _button_box(Color(0.035, 0.04, 0.045, 0.72), Color(0.16, 0.17, 0.18), 1)))
    theme.set_color("font_color", "Button", PAPER)
    theme.set_color("font_hover_color", "Button", Color(1.0, 0.90, 0.64))
    theme.set_color("font_pressed_color", "Button", Color(1.0, 0.92, 0.80))
    theme.set_color("font_focus_color", "Button", Color(1.0, 0.96, 0.82))
    theme.set_color("font_disabled_color", "Button", Color(0.36, 0.37, 0.38))
    theme.set_color("font_outline_color", "Button", Color(0.01, 0.014, 0.02, 0.78))
    theme.set_constant("outline_size", "Button", 3)
    theme.set_font_size("font_size", "Button", 21)

    var panel_style := _atlas_or_flat("panel", "panel_5", _panel_box(), 22)
    theme.set_stylebox("panel", "PanelContainer", panel_style)
    theme.set_stylebox("panel", "Panel", panel_style)

    theme.set_stylebox("normal", "CheckButton", _atlas_or_flat("button", "button_1",
        _button_box(Color(0.045, 0.058, 0.07, 0.95), Color(0.38, 0.30, 0.15, 0.95), 1)))
    theme.set_stylebox("hover", "CheckButton", _atlas_or_flat("button", "button_2",
        _button_box(Color(0.145, 0.118, 0.072, 1.0), GOLD, 2)))
    theme.set_stylebox("pressed", "CheckButton", _atlas_or_flat("button", "button_3",
        _button_box(Color(0.28, 0.10, 0.06, 1.0), Color(0.98, 0.55, 0.30, 1.0), 2)))
    theme.set_stylebox("focus", "CheckButton", gold_focus_style())
    theme.set_color("font_color", "CheckButton", PAPER)
    theme.set_color("font_hover_color", "CheckButton", Color(1.0, 0.90, 0.64))
    theme.set_font_size("font_size", "CheckButton", 19)

    # CheckBox / OptionButton / SpinBox / TabContainer / ScrollBar / Tooltip:
    # the controls that used to fall back to Godot's grey default skin.
    theme.set_stylebox("normal", "CheckBox", _atlas_or_flat("button", "button_1",
        _button_box(Color(0.045, 0.058, 0.07, 0.95), Color(0.38, 0.30, 0.15, 0.95), 1)))
    theme.set_stylebox("hover", "CheckBox", _atlas_or_flat("button", "button_2",
        _button_box(Color(0.145, 0.118, 0.072, 1.0), GOLD, 2)))
    theme.set_stylebox("pressed", "CheckBox", _atlas_or_flat("button", "button_3",
        _button_box(Color(0.28, 0.10, 0.06, 1.0), Color(0.98, 0.55, 0.30, 1.0), 2)))
    theme.set_stylebox("focus", "CheckBox", gold_focus_style())
    theme.set_color("font_color", "CheckBox", PAPER)
    theme.set_color("font_hover_color", "CheckBox", Color(1.0, 0.90, 0.64))
    theme.set_color("font_pressed_color", "CheckBox", Color(1.0, 0.92, 0.80))
    theme.set_color("font_focus_color", "CheckBox", Color(1.0, 0.96, 0.82))
    theme.set_font_size("font_size", "CheckBox", 19)

    theme.set_stylebox("normal", "OptionButton", _atlas_or_flat("button", "button_1",
        _button_box(Color(0.042, 0.052, 0.062, 0.96), Color(0.38, 0.30, 0.15, 0.95), 1)))
    theme.set_stylebox("hover", "OptionButton", _atlas_or_flat("button", "button_2",
        _button_box(Color(0.145, 0.118, 0.072, 1.0), GOLD, 2)))
    theme.set_stylebox("pressed", "OptionButton", _atlas_or_flat("button", "button_3",
        _button_box(Color(0.34, 0.075, 0.058, 1.0), Color(0.98, 0.55, 0.30, 1.0), 2)))
    theme.set_stylebox("focus", "OptionButton", gold_focus_style())
    theme.set_stylebox("disabled", "OptionButton", _atlas_or_flat("button", "button_5",
        _button_box(Color(0.035, 0.04, 0.045, 0.72), Color(0.16, 0.17, 0.18), 1)))
    theme.set_color("font_color", "OptionButton", PAPER)
    theme.set_color("font_hover_color", "OptionButton", Color(1.0, 0.90, 0.64))
    theme.set_color("font_pressed_color", "OptionButton", Color(1.0, 0.92, 0.80))
    theme.set_color("font_focus_color", "OptionButton", Color(1.0, 0.96, 0.82))
    theme.set_color("font_disabled_color", "OptionButton", Color(0.36, 0.37, 0.38))
    theme.set_font_size("font_size", "OptionButton", 19)
    var popup_style := _atlas_or_flat("panel", "panel_5", _panel_box(), 22)
    theme.set_stylebox("panel", "PopupMenu", popup_style)
    theme.set_color("font_color", "PopupMenu", PAPER)
    theme.set_color("font_hover_color", "PopupMenu", Color(1.0, 0.90, 0.64))
    theme.set_font_size("font_size", "PopupMenu", 19)
    theme.set_stylebox("hover", "PopupMenu", _button_box(Color(0.145, 0.118, 0.072, 1.0), GOLD, 1))

    theme.set_stylebox("normal", "SpinBox", _atlas_or_flat("button", "button_1",
        _button_box(Color(0.025, 0.035, 0.045, 0.92), GOLD_DARK, 1)))
    theme.set_color("font_color", "SpinBox", PAPER)
    theme.set_font_size("font_size", "SpinBox", 18)

    var tab_selected := _atlas_or_flat("button", "button_2",
        _button_box(Color(0.145, 0.118, 0.072, 1.0), GOLD, 2))
    var tab_unselected := _atlas_or_flat("button", "button_1",
        _button_box(Color(0.042, 0.052, 0.062, 0.96), Color(0.38, 0.30, 0.15, 0.95), 1))
    theme.set_stylebox("tab_selected", "TabContainer", tab_selected)
    theme.set_stylebox("tab_unselected", "TabContainer", tab_unselected)
    theme.set_stylebox("tab_hovered", "TabContainer", tab_unselected)
    theme.set_stylebox("tab_focus", "TabContainer", gold_focus_style())
    theme.set_stylebox("panel", "TabContainer", _atlas_or_flat("panel", "panel_5", _panel_box(), 22))
    theme.set_color("font_selected_color", "TabContainer", Color(1.0, 0.92, 0.78))
    theme.set_color("font_unselected_color", "TabContainer", MUTED)
    theme.set_font_size("font_size", "TabContainer", 19)

    theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
    theme.set_stylebox("scroll", "VScrollBar", _bar_box(Color(0.02, 0.026, 0.032, 0.9), GOLD_DARK))
    theme.set_stylebox("grabber", "VScrollBar", _bar_box(Color(0.52, 0.40, 0.18, 0.95), GOLD))
    theme.set_stylebox("grabber_highlight", "VScrollBar", _bar_box(Color(0.74, 0.56, 0.24, 1.0), GOLD))
    theme.set_stylebox("grabber_pressed", "VScrollBar", _bar_box(Color(0.90, 0.70, 0.30, 1.0), Color(1.0, 0.86, 0.48)))
    theme.set_stylebox("scroll", "HScrollBar", _bar_box(Color(0.02, 0.026, 0.032, 0.9), GOLD_DARK))
    theme.set_stylebox("grabber", "HScrollBar", _bar_box(Color(0.52, 0.40, 0.18, 0.95), GOLD))
    theme.set_stylebox("grabber_highlight", "HScrollBar", _bar_box(Color(0.74, 0.56, 0.24, 1.0), GOLD))
    theme.set_stylebox("grabber_pressed", "HScrollBar", _bar_box(Color(0.90, 0.70, 0.30, 1.0), Color(1.0, 0.86, 0.48)))

    theme.set_stylebox("panel", "TooltipPanel", _atlas_or_flat("panel", "panel_3", _panel_box(), 22))
    theme.set_color("font_color", "TooltipLabel", PAPER)
    theme.set_font_size("font_size", "TooltipLabel", 16)

    theme.set_stylebox("slider", "HSlider", _bar_box(Color(0.02, 0.026, 0.032, 0.95), Color(0.30, 0.24, 0.13)))
    theme.set_stylebox("grabber_area", "HSlider", _bar_box(Color(0.62, 0.46, 0.16), Color(0.90, 0.70, 0.30)))
    theme.set_stylebox("grabber_area_highlight", "HSlider", _bar_box(Color(0.82, 0.62, 0.22), Color(1.0, 0.84, 0.44)))

    theme.set_stylebox("normal", "LineEdit", _button_box(Color(0.025, 0.035, 0.045, 0.92), GOLD_DARK, 1))
    theme.set_stylebox("focus", "LineEdit", _button_box(Color(0.025, 0.035, 0.045, 0.92), CYAN, 2))
    theme.set_color("font_color", "LineEdit", PAPER)
    theme.set_color("font_placeholder_color", "LineEdit", MUTED)
    theme.set_font_size("font_size", "LineEdit", 18)

    theme.set_stylebox("background", "ProgressBar", _bar_box(Color(0.03, 0.04, 0.045, 0.9), Color(0.16, 0.17, 0.18)))
    theme.set_stylebox("fill", "ProgressBar", _bar_box(Color(0.66, 0.12, 0.10), Color(0.94, 0.34, 0.20)))
    theme.set_font_size("font_size", "ProgressBar", 14)
    theme.set_color("font_color", "ProgressBar", PAPER)
    _shared_theme = theme
    return theme

## Nine-patch atlas frame when the sliced art exists, else the flat fallback.
## Margins are scaled to the source art (512x192 buttons, 256x256 panels) so the
## corner brackets stay crisp instead of stretching.
static func _atlas_or_flat(
    category: String,
    piece: String,
    fallback: StyleBoxFlat,
    margin: int = 22
) -> StyleBox:
    var style := UISkin.frame_style(category, piece, Color(0, 0, 0, 0), margin >= 22)
    if style == null:
        return fallback
    style.texture_margin_left = margin
    style.texture_margin_right = margin
    style.texture_margin_top = margin
    style.texture_margin_bottom = margin
    style.content_margin_left = 22.0
    style.content_margin_right = 22.0
    style.content_margin_top = 10.0
    style.content_margin_bottom = 10.0
    return style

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
    fill: Color = Color(0.026, 0.034, 0.042, 0.94),
    border: Color = Color(0.46, 0.36, 0.18, 0.90),
    width: int = 1
) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    style.set_border_width_all(width)
    style.border_width_top = maxi(width, 2)
    style.set_corner_radius_all(4)
    style.shadow_color = Color(0, 0, 0, 0.55)
    style.shadow_size = 10
    style.shadow_offset = Vector2(0, 4)
    style.content_margin_left = 20.0
    style.content_margin_right = 20.0
    style.content_margin_top = 16.0
    style.content_margin_bottom = 16.0
    return style

## Thin gold inner highlight so atlas frames and flat frames share the same
## "ink + dark gold" finish.
static func add_panel_gloss(frame: Control) -> void:
    if frame == null or not is_instance_valid(frame):
        return
    if frame.get_node_or_null("InnerHighlight") != null:
        return
    var highlight := ColorRect.new()
    highlight.name = "InnerHighlight"
    highlight.color = Color(0.96, 0.78, 0.36, 0.22)
    highlight.anchor_right = 1.0
    highlight.offset_left = 5.0
    highlight.offset_right = -5.0
    highlight.offset_top = 2.0
    highlight.offset_bottom = 4.0
    highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
    frame.add_child(highlight)

## Gold rim for atlas-styled buttons, matching the theme focus ring.
static func gold_focus_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.18, 0.145, 0.075, 0.35)
    style.border_color = Color(1.0, 0.80, 0.36, 1.0)
    style.set_border_width_all(3)
    style.set_corner_radius_all(4)
    style.draw_center = false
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
    style.border_width_top = maxi(width, 2)
    style.set_corner_radius_all(4)
    style.content_margin_left = 22.0
    style.content_margin_right = 22.0
    style.content_margin_top = 10.0
    style.content_margin_bottom = 10.0
    style.shadow_color = Color(0, 0, 0, 0.45)
    style.shadow_size = 6
    style.shadow_offset = Vector2(0, 3)
    return style

static func _panel_box() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.026, 0.034, 0.042, 0.94)
    style.border_color = Color(0.46, 0.36, 0.18, 0.90)
    style.set_border_width_all(1)
    style.border_width_top = 2
    style.set_corner_radius_all(4)
    style.shadow_color = Color(0, 0, 0, 0.55)
    style.shadow_size = 12
    style.shadow_offset = Vector2(0, 4)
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

# ---------------------------------------------------------------------------
# Control hints / focus / responsive fitting
# ---------------------------------------------------------------------------

const PAD_HINT := "A 确认 · B 返回 · 十字键选择"
const KEY_HINT := "Enter 确认 · Esc 返回 · 方向键选择"

static func gamepad_connected() -> bool:
    return Input.get_connected_joypads().size() > 0

## Reads InputSetup only; never mutates bindings.
static func control_hint_text() -> String:
    if gamepad_connected() and InputSetup != null \
            and InputSetup.has_gamepad_binding("ui_accept"):
        return Localization.t("settings.hint_gamepad")
    if InputSetup != null and InputSetup.has_keyboard_binding("ui_accept"):
        return Localization.t("settings.hint_keyboard")
    return Localization.t("settings.hint_keyboard")

static func make_hint_label() -> Label:
    var hint := Label.new()
    hint.name = "ControlHint"
    hint.text = control_hint_text()
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.add_theme_font_size_override("font_size", 14)
    hint.add_theme_color_override("font_color", Color(0.58, 0.56, 0.50))
    hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return hint

## Keeps a centered dialog inside the viewport on both 1280x720 and 1920x1080.
## `design_size` is the authored logical size; the frame only shrinks, never
## grows, so 1920x1080 keeps the intended composition.
static func fit_control(frame: Control, design_size: Vector2) -> void:
    if frame == null or not is_instance_valid(frame):
        return
    var viewport_size := frame.get_viewport_rect().size
    if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
        return
    var combined := frame.get_combined_minimum_size()
    var measure := Vector2(
        maxf(design_size.x, combined.x),
        maxf(design_size.y, combined.y)
    )
    var factor := minf(
        viewport_size.x * 0.94 / maxf(measure.x, 1.0),
        viewport_size.y * 0.92 / maxf(measure.y, 1.0)
    )
    factor = clampf(factor, 0.55, 1.0)
    frame.pivot_offset = measure * 0.5
    frame.scale = Vector2(factor, factor)

static func make_responsive(frame: Control, design_size: Vector2) -> void:
    if frame == null or not is_instance_valid(frame):
        return
    var apply := func() -> void:
        fit_control(frame, design_size)
    fit_control(frame, design_size)
    if not frame.resized.is_connected(apply):
        frame.resized.connect(apply)
    var viewport := frame.get_viewport()
    if viewport != null and not viewport.size_changed.is_connected(apply):
        viewport.size_changed.connect(apply)
    var tree := frame.get_tree()
    if tree != null and not tree.process_frame.is_connected(apply):
        tree.process_frame.connect(apply, CONNECT_ONE_SHOT)
    frame.tree_exiting.connect(func() -> void:
        if viewport != null and is_instance_valid(viewport) \
                and viewport.size_changed.is_connected(apply):
            viewport.size_changed.disconnect(apply)
        if tree != null and is_instance_valid(tree) \
                and tree.process_frame.is_connected(apply):
            tree.process_frame.disconnect(apply)
    )

## Explicit neighbours keep d-pad / arrow navigation readable even when the
## buttons live in nested containers.
static func link_focus_vertical(controls: Array) -> void:
    _link_focus(controls, false)

static func link_focus_horizontal(controls: Array) -> void:
    _link_focus(controls, true)

static func _link_focus(controls: Array, horizontal: bool) -> void:
    var valid: Array[Control] = []
    for control in controls:
        if control is Control and (control as Control).focus_mode != Control.FOCUS_NONE:
            valid.append(control as Control)
    if valid.size() < 2:
        return
    for index in valid.size():
        var current := valid[index]
        var previous := valid[(index - 1 + valid.size()) % valid.size()]
        var next := valid[(index + 1) % valid.size()]
        if horizontal:
            current.focus_neighbor_left = current.get_path_to(previous)
            current.focus_neighbor_right = current.get_path_to(next)
            current.focus_previous = current.get_path_to(previous)
            current.focus_next = current.get_path_to(next)
        else:
            current.focus_neighbor_top = current.get_path_to(previous)
            current.focus_neighbor_bottom = current.get_path_to(next)
            current.focus_previous = current.get_path_to(previous)
            current.focus_next = current.get_path_to(next)

## A compact value plate used by the result screens.
static func make_stat_block(
    caption: String,
    value: String,
    accent: Color,
    value_name: String
) -> Panel:
    var block := Panel.new()
    block.name = value_name + "Block"
    block.custom_minimum_size = Vector2(150, 120)
    block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.055, 0.064, 0.074, 0.92)
    style.border_color = accent.darkened(0.25)
    style.set_border_width_all(1)
    style.border_width_top = 3
    style.set_corner_radius_all(4)
    style.shadow_color = Color(0, 0, 0, 0.48)
    style.shadow_size = 7
    style.shadow_offset = Vector2(0, 3)
    style.content_margin_left = 14.0
    style.content_margin_right = 14.0
    style.content_margin_top = 10.0
    style.content_margin_bottom = 10.0
    block.add_theme_stylebox_override("panel", style)

    var column := VBoxContainer.new()
    column.name = "Body"
    column.alignment = BoxContainer.ALIGNMENT_CENTER
    column.add_theme_constant_override("separation", 2)
    column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    block.add_child(column)

    var value_label := Label.new()
    value_label.name = value_name
    value_label.text = value
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    value_label.add_theme_font_size_override("font_size", 38)
    value_label.add_theme_color_override("font_color", accent)
    value_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
    value_label.add_theme_constant_override("outline_size", 7)
    column.add_child(value_label)

    var caption_label := Label.new()
    caption_label.name = "Caption"
    caption_label.text = caption
    caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    caption_label.add_theme_font_size_override("font_size", 15)
    caption_label.add_theme_color_override("font_color", Color(0.68, 0.65, 0.56))
    column.add_child(caption_label)
    return block
