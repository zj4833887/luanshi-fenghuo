extends Control

signal closed

var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _vibration_check: CheckButton
var _fullscreen_check: CheckButton
var _keep_awake_check: CheckButton
var _master_value: Label
var _music_value: Label
var _sfx_value: Label

func _ready() -> void:
    UIFactory.apply_theme(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    process_mode = Node.PROCESS_MODE_ALWAYS
    _build_ui()
    _sync_from_settings()
    visible = false

func _unhandled_input(event: InputEvent) -> void:
    if not visible:
        return
    if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
        close()
        get_viewport().set_input_as_handled()

func open() -> void:
    _sync_from_settings()
    visible = true
    if _master_slider != null:
        _master_slider.grab_focus()

func close() -> void:
    visible = false
    closed.emit()

func _sync_from_settings() -> void:
    if GameSettings == null:
        return
    _master_slider.value = GameSettings.master_volume
    _music_slider.value = GameSettings.music_volume
    _sfx_slider.value = GameSettings.sfx_volume
    _vibration_check.button_pressed = GameSettings.vibration_enabled
    _fullscreen_check.button_pressed = GameSettings.fullscreen
    _keep_awake_check.button_pressed = GameSettings.keep_awake
    _refresh_value_labels()

func _refresh_value_labels() -> void:
    _master_value.text = "%d%%" % roundi(_master_slider.value * 100.0)
    _music_value.text = "%d%%" % roundi(_music_slider.value * 100.0)
    _sfx_value.text = "%d%%" % roundi(_sfx_slider.value * 100.0)

func _build_ui() -> void:
    var backdrop := ColorRect.new()
    backdrop.name = "Backdrop"
    backdrop.color = Color(0.012, 0.015, 0.02, 0.70)
    backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(backdrop)

    var center := CenterContainer.new()
    center.name = "Center"
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(center)

    var frame := Panel.new()
    frame.name = "Frame"
    frame.custom_minimum_size = Vector2(760, 700)
    var frame_style := UISkin.frame_style("panel", "panel_2", Color(0, 0, 0, 0), true)
    if frame_style != null:
        frame_style.modulate_color = Color(0.64, 0.59, 0.50)
        frame.add_theme_stylebox_override("panel", frame_style)
    else:
        frame.add_theme_stylebox_override("panel", UIFactory.make_panel_style())
    center.add_child(frame)

    var margin := MarginContainer.new()
    margin.name = "Margin"
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 44)
    margin.add_theme_constant_override("margin_right", 44)
    margin.add_theme_constant_override("margin_top", 34)
    margin.add_theme_constant_override("margin_bottom", 30)
    frame.add_child(margin)

    var column := VBoxContainer.new()
    column.name = "Body"
    column.add_theme_constant_override("separation", 18)
    margin.add_child(column)

    var title := Label.new()
    title.name = "Title"
    title.text = "设 置"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 44)
    title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.76))
    title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
    title.add_theme_constant_override("outline_size", 6)
    column.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "OPTIONS · 声音 / 手感 / 画面"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 15)
    subtitle.add_theme_color_override("font_color", Color(0.72, 0.66, 0.50))
    column.add_child(subtitle)

    var rule := ColorRect.new()
    rule.color = Color(0.72, 0.56, 0.24, 0.85)
    rule.custom_minimum_size = Vector2(0, 2)
    column.add_child(rule)

    var rows := VBoxContainer.new()
    rows.name = "Rows"
    rows.add_theme_constant_override("separation", 14)
    rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(rows)

    _master_slider = _add_slider_row(rows, "总音量", "Master", 0.0, 1.0)
    _master_value = _last_value_label
    _master_slider.value_changed.connect(_on_master_changed)

    _music_slider = _add_slider_row(rows, "音乐", "Music", 0.0, 1.0)
    _music_value = _last_value_label
    _music_slider.value_changed.connect(_on_music_changed)

    _sfx_slider = _add_slider_row(rows, "音效", "SFX", 0.0, 1.0)
    _sfx_value = _last_value_label
    _sfx_slider.value_changed.connect(_on_sfx_changed)

    _vibration_check = _add_toggle_row(rows, "手柄震动", "Rumble")
    _vibration_check.toggled.connect(_on_vibration_toggled)

    _fullscreen_check = _add_toggle_row(rows, "全屏显示", "Fullscreen")
    _fullscreen_check.toggled.connect(_on_fullscreen_toggled)

    _keep_awake_check = _add_toggle_row(rows, "防止休眠", "KeepAwake")
    _keep_awake_check.toggled.connect(_on_keep_awake_toggled)

    var hint := Label.new()
    hint.text = "手柄：方向键切换 · A 确认 · B 返回"
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.add_theme_font_size_override("font_size", 14)
    hint.add_theme_color_override("font_color", Color(0.58, 0.56, 0.50))
    column.add_child(hint)

    var back := Button.new()
    back.name = "BackButton"
    back.text = "返 回"
    back.custom_minimum_size = Vector2(0, 62)
    UIFactory.prepare_button(back, Vector2(0, 62))
    back.pressed.connect(close)
    column.add_child(back)

var _last_value_label: Label

func _add_slider_row(parent: Node, label_text: String, tag: String, minimum: float, maximum: float) -> HSlider:
    var row := HBoxContainer.new()
    row.name = "Row_%s" % tag
    row.add_theme_constant_override("separation", 18)
    parent.add_child(row)

    var name_label := Label.new()
    name_label.text = label_text
    name_label.custom_minimum_size = Vector2(150, 0)
    name_label.add_theme_font_size_override("font_size", 21)
    name_label.add_theme_color_override("font_color", Color(0.90, 0.87, 0.78))
    row.add_child(name_label)

    var slider := HSlider.new()
    slider.name = "Slider_%s" % tag
    slider.min_value = minimum
    slider.max_value = maximum
    slider.step = 0.01
    slider.custom_minimum_size = Vector2(0, 40)
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    slider.focus_mode = Control.FOCUS_ALL
    row.add_child(slider)

    var value_label := Label.new()
    value_label.name = "Value_%s" % tag
    value_label.custom_minimum_size = Vector2(64, 0)
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    value_label.add_theme_font_size_override("font_size", 18)
    value_label.add_theme_color_override("font_color", Color(0.94, 0.78, 0.38))
    row.add_child(value_label)
    _last_value_label = value_label
    return slider

func _add_toggle_row(parent: Node, label_text: String, tag: String) -> CheckButton:
    var row := HBoxContainer.new()
    row.name = "Row_%s" % tag
    row.add_theme_constant_override("separation", 18)
    parent.add_child(row)

    var name_label := Label.new()
    name_label.text = label_text
    name_label.custom_minimum_size = Vector2(150, 0)
    name_label.add_theme_font_size_override("font_size", 21)
    name_label.add_theme_color_override("font_color", Color(0.90, 0.87, 0.78))
    row.add_child(name_label)

    var check := CheckButton.new()
    check.name = "Check_%s" % tag
    check.text = "开启"
    check.focus_mode = Control.FOCUS_ALL
    check.add_theme_font_size_override("font_size", 19)
    row.add_child(check)
    return check

func _on_master_changed(value: float) -> void:
    if GameSettings != null:
        GameSettings.set_master(value)
    _refresh_value_labels()

func _on_music_changed(value: float) -> void:
    if GameSettings != null:
        GameSettings.set_music(value)
    _refresh_value_labels()

func _on_sfx_changed(value: float) -> void:
    if GameSettings != null:
        GameSettings.set_sfx(value)
    _refresh_value_labels()

func _on_vibration_toggled(pressed: bool) -> void:
    if GameSettings != null:
        GameSettings.set_vibration(pressed)

func _on_fullscreen_toggled(pressed: bool) -> void:
    if GameSettings != null:
        GameSettings.set_fullscreen(pressed)

func _on_keep_awake_toggled(pressed: bool) -> void:
    if GameSettings != null:
        GameSettings.set_keep_awake(pressed)
