extends Control

signal closed

const Localization := preload("res://game/scripts/meta/localization.gd")

var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _vibration_check: CheckButton
var _fullscreen_check: CheckButton
var _keep_awake_check: CheckButton
var _master_value: Label
var _music_value: Label
var _sfx_value: Label
var _focus_controls: Array[Control] = []

var _resolution_option: OptionButton
var _quality_option: OptionButton
var _frame_cap_option: OptionButton
var _shake_slider: HSlider
var _shake_value: Label
var _damage_numbers_check: CheckButton
var _ui_scale_option: OptionButton
var _subtitles_check: CheckButton
var _rebind_button: Button
var _language_option: OptionButton
var _hint_label: Label
var _translation_bindings: Array[Dictionary] = []
## Set while the panel waits for the player to press a key to rebind.
var _rebind_action: String = ""
var _rebind_overlay: Control = null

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
    if _resolution_option != null:
        _resolution_option.select(clampi(
            GameSettings.resolution_index, 0, GameSettings.RESOLUTIONS.size() - 1
        ))
    if _quality_option != null:
        _quality_option.select(clampi(
            GameSettings.quality_index, 0, GameSettings.QUALITY_TIERS.size() - 1
        ))
    if _frame_cap_option != null:
        var cap_index := GameSettings.FRAME_CAPS.find(GameSettings.frame_cap)
        _frame_cap_option.select(cap_index if cap_index >= 0 else 1)
    if _shake_slider != null:
        _shake_slider.value = GameSettings.screen_shake
    if _damage_numbers_check != null:
        _damage_numbers_check.button_pressed = GameSettings.damage_numbers
    if _ui_scale_option != null:
        _ui_scale_option.select(clampi(
            GameSettings.ui_scale_index, 0, GameSettings.UI_SCALES.size() - 1
        ))
    if _subtitles_check != null:
        _subtitles_check.button_pressed = GameSettings.subtitles_enabled
    if _language_option != null:
        _language_option.select(GameSettings.language_index())
    _refresh_value_labels()
    _apply_language()

func _refresh_value_labels() -> void:
    _master_value.text = "%d%%" % roundi(_master_slider.value * 100.0)
    _music_value.text = "%d%%" % roundi(_music_slider.value * 100.0)
    _sfx_value.text = "%d%%" % roundi(_sfx_slider.value * 100.0)
    if _shake_value != null:
        _shake_value.text = "%d%%" % roundi(_shake_slider.value * 100.0)

func _build_ui() -> void:
    _translation_bindings.clear()
    var backdrop := ColorRect.new()
    backdrop.name = "Backdrop"
    backdrop.color = Color(0.012, 0.015, 0.02, 0.70)
    backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(backdrop)

    # Plain Control + centered anchors (not CenterContainer): a container would
    # inflate the root Control's minimum size past a 720p viewport, so
    # make_responsive's scale would leave the panel pushed off the bottom edge.
    var center := Control.new()
    center.name = "Center"
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(center)

    var frame := Panel.new()
    frame.name = "Frame"
    frame.custom_minimum_size = Vector2(820, 880)
    frame.anchor_left = 0.5
    frame.anchor_top = 0.5
    frame.anchor_right = 0.5
    frame.anchor_bottom = 0.5
    frame.offset_left = -410.0
    frame.offset_top = -440.0
    frame.offset_right = 410.0
    frame.offset_bottom = 440.0
    frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
    frame.grow_vertical = Control.GROW_DIRECTION_BOTH
    var frame_style := UISkin.frame_style("panel", "panel_2", Color(0, 0, 0, 0), true)
    if frame_style != null:
        frame_style.modulate_color = Color(0.64, 0.59, 0.50)
        frame.add_theme_stylebox_override("panel", frame_style)
    else:
        frame.add_theme_stylebox_override("panel", UIFactory.make_panel_style())
    center.add_child(frame)
    UIFactory.add_panel_gloss(frame)
    UIFactory.make_responsive(frame, Vector2(820, 880))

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
    title.text = Localization.t("settings.title")
    _bind_text(title, "settings.title")
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 44)
    title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.76))
    title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
    title.add_theme_constant_override("outline_size", 6)
    column.add_child(title)

    var subtitle := Label.new()
    subtitle.text = Localization.t("settings.subtitle")
    _bind_text(subtitle, "settings.subtitle")
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 15)
    subtitle.add_theme_color_override("font_color", Color(0.72, 0.66, 0.50))
    column.add_child(subtitle)

    var rule := ColorRect.new()
    rule.color = Color(0.72, 0.56, 0.24, 0.85)
    rule.custom_minimum_size = Vector2(0, 2)
    column.add_child(rule)

    var rows_scroll := ScrollContainer.new()
    rows_scroll.name = "RowsScroll"
    rows_scroll.custom_minimum_size = Vector2(0, 420)
    rows_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    rows_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    rows_scroll.follow_focus = true
    column.add_child(rows_scroll)

    var rows := VBoxContainer.new()
    rows.name = "Rows"
    rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    rows.add_theme_constant_override("separation", 14)
    rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
    rows_scroll.add_child(rows)

    _language_option = _add_option_row(
        rows,
        Localization.t("settings.language"),
        "Language",
        Localization.LANGUAGE_LABELS,
        "settings.language"
    )
    _language_option.item_selected.connect(_on_language_selected)
    _focus_controls.append(_language_option)

    _master_slider = _add_slider_row(rows, "总音量", "Master", 0.0, 1.0, "settings.master")
    _master_value = _last_value_label
    _master_slider.value_changed.connect(_on_master_changed)
    _focus_controls.append(_master_slider)

    _music_slider = _add_slider_row(rows, "音乐", "Music", 0.0, 1.0, "settings.music")
    _music_value = _last_value_label
    _music_slider.value_changed.connect(_on_music_changed)
    _focus_controls.append(_music_slider)

    _sfx_slider = _add_slider_row(rows, "音效", "SFX", 0.0, 1.0, "settings.sfx")
    _sfx_value = _last_value_label
    _sfx_slider.value_changed.connect(_on_sfx_changed)
    _focus_controls.append(_sfx_slider)

    _vibration_check = _add_toggle_row(rows, "手柄震动", "Rumble", "settings.vibration")
    _vibration_check.toggled.connect(_on_vibration_toggled)
    _focus_controls.append(_vibration_check)

    _fullscreen_check = _add_toggle_row(rows, "全屏显示", "Fullscreen", "settings.fullscreen")
    _fullscreen_check.toggled.connect(_on_fullscreen_toggled)
    _focus_controls.append(_fullscreen_check)

    _keep_awake_check = _add_toggle_row(rows, "防止休眠", "KeepAwake")
    _keep_awake_check.toggled.connect(_on_keep_awake_toggled)
    _focus_controls.append(_keep_awake_check)

    # --- display section ---
    rows.add_child(_make_section_header("画面", "settings.display"))

    _resolution_option = _add_option_row(
        rows,
        "分辨率",
        "Resolution",
        GameSettings.RESOLUTION_LABELS,
        "settings.resolution"
    )
    _resolution_option.item_selected.connect(_on_resolution_selected)
    _focus_controls.append(_resolution_option)

    _quality_option = _add_option_row(
        rows,
        "画质",
        "Quality",
        GameSettings.QUALITY_LABELS,
        "settings.quality"
    )
    _quality_option.item_selected.connect(_on_quality_selected)
    _focus_controls.append(_quality_option)

    var cap_labels: Array[String] = []
    for cap in GameSettings.FRAME_CAPS:
        cap_labels.append(Localization.format("frame_cap.format", {"value": int(cap)}))
    _frame_cap_option = _add_option_row(
        rows,
        "帧率上限",
        "FrameCap",
        cap_labels,
        "settings.frame_cap"
    )
    _frame_cap_option.item_selected.connect(_on_frame_cap_selected)
    _focus_controls.append(_frame_cap_option)

    # --- accessibility section ---
    rows.add_child(_make_section_header("辅助", "settings.accessibility"))

    _shake_slider = _add_slider_row(rows, "震屏强度", "Shake", 0.0, 1.0, "settings.shake")
    _shake_value = _last_value_label
    _shake_slider.value_changed.connect(_on_shake_changed)
    _focus_controls.append(_shake_slider)

    _damage_numbers_check = _add_toggle_row(
        rows, "伤害数字", "DamageNumbers", "settings.damage_numbers"
    )
    _damage_numbers_check.toggled.connect(_on_damage_numbers_toggled)
    _focus_controls.append(_damage_numbers_check)

    _ui_scale_option = _add_option_row(
        rows,
        "界面缩放",
        "UIScale",
        GameSettings.UI_SCALE_LABELS,
        "settings.ui_scale"
    )
    _ui_scale_option.item_selected.connect(_on_ui_scale_selected)
    _focus_controls.append(_ui_scale_option)

    _subtitles_check = _add_toggle_row(
        rows, "提示字幕", "Subtitles", "settings.subtitles"
    )
    _subtitles_check.toggled.connect(_on_subtitles_toggled)
    _focus_controls.append(_subtitles_check)

    # --- controls section ---
    rows.add_child(_make_section_header("操作", "settings.controls"))

    _rebind_button = Button.new()
    _rebind_button.name = "RebindButton"
    _rebind_button.text = Localization.t("settings.rebind")
    _bind_text(_rebind_button, "settings.rebind")
    _rebind_button.custom_minimum_size = Vector2(0, 54)
    UIFactory.prepare_button(_rebind_button, Vector2(0, 54))
    _rebind_button.pressed.connect(_on_rebind_pressed)
    rows.add_child(_rebind_button)
    _focus_controls.append(_rebind_button)

    _hint_label = UIFactory.make_hint_label()
    _apply_hint_language()
    column.add_child(_hint_label)

    var back := Button.new()
    back.name = "BackButton"
    back.text = Localization.t("settings.back")
    _bind_text(back, "settings.back")
    back.custom_minimum_size = Vector2(0, 62)
    UIFactory.prepare_button(back, Vector2(0, 62))
    back.pressed.connect(close)
    column.add_child(back)
    _focus_controls.append(back)
    UIFactory.link_focus_vertical(_focus_controls)

var _last_value_label: Label

func _bind_text(control: Control, key: String) -> void:
    control.set_meta("i18n_key", key)
    _translation_bindings.append({"node": control, "key": key})

func _apply_hint_language() -> void:
    if _hint_label == null or not is_instance_valid(_hint_label):
        return
    var use_gamepad := UIFactory.gamepad_connected() and InputSetup != null \
        and InputSetup.has_gamepad_binding("ui_accept")
    _hint_label.text = Localization.t(
        "settings.hint_gamepad" if use_gamepad else "settings.hint_keyboard"
    )

func _apply_language() -> void:
    for entry in _translation_bindings:
        var node = entry.get("node")
        if node != null and is_instance_valid(node) and "text" in node:
            node.text = Localization.t(str(entry.get("key", "")))
    if _resolution_option != null:
        var resolution_selection := _resolution_option.selected
        _resolution_option.clear()
        _resolution_option.add_item(Localization.t("resolution.follow"), 0)
        for index in range(1, GameSettings.RESOLUTIONS.size()):
            var resolution: Vector2i = GameSettings.RESOLUTIONS[index]
            _resolution_option.add_item("%d × %d" % [resolution.x, resolution.y], index)
        _resolution_option.select(clampi(
            resolution_selection, 0, GameSettings.RESOLUTIONS.size() - 1
        ))
    if _quality_option != null:
        var quality_selection := _quality_option.selected
        _quality_option.clear()
        for index in GameSettings.QUALITY_TIERS.size():
            _quality_option.add_item(
                Localization.t("quality.%s" % str(GameSettings.QUALITY_TIERS[index])),
                index
            )
        _quality_option.select(clampi(
            quality_selection, 0, GameSettings.QUALITY_TIERS.size() - 1
        ))
    if _frame_cap_option != null:
        var cap_selection := _frame_cap_option.selected
        _frame_cap_option.clear()
        for index in GameSettings.FRAME_CAPS.size():
            _frame_cap_option.add_item(
                Localization.format("frame_cap.format", {"value": int(GameSettings.FRAME_CAPS[index])}),
                index
            )
        _frame_cap_option.select(clampi(
            cap_selection, 0, GameSettings.FRAME_CAPS.size() - 1
        ))
    if _ui_scale_option != null:
        var scale_selection := _ui_scale_option.selected
        _ui_scale_option.clear()
        for index in GameSettings.UI_SCALES.size():
            _ui_scale_option.add_item(str(GameSettings.UI_SCALE_LABELS[index]), index)
        _ui_scale_option.select(clampi(
            scale_selection, 0, GameSettings.UI_SCALES.size() - 1
        ))
    _apply_hint_language()

func _add_slider_row(
    parent: Node,
    label_text: String,
    tag: String,
    minimum: float,
    maximum: float,
    i18n_key: String = ""
) -> HSlider:
    var row := HBoxContainer.new()
    row.name = "Row_%s" % tag
    row.add_theme_constant_override("separation", 18)
    parent.add_child(row)

    var name_label := Label.new()
    name_label.name = "NameLabel"
    name_label.text = Localization.t(i18n_key) if i18n_key != "" else label_text
    if i18n_key != "":
        _bind_text(name_label, i18n_key)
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

func _add_toggle_row(
    parent: Node, label_text: String, tag: String, i18n_key: String = ""
) -> CheckButton:
    var row := HBoxContainer.new()
    row.name = "Row_%s" % tag
    row.add_theme_constant_override("separation", 18)
    parent.add_child(row)

    var name_label := Label.new()
    name_label.name = "NameLabel"
    name_label.text = Localization.t(i18n_key) if i18n_key != "" else label_text
    if i18n_key != "":
        _bind_text(name_label, i18n_key)
    name_label.custom_minimum_size = Vector2(150, 0)
    name_label.add_theme_font_size_override("font_size", 21)
    name_label.add_theme_color_override("font_color", Color(0.90, 0.87, 0.78))
    row.add_child(name_label)

    var check := CheckButton.new()
    check.name = "Check_%s" % tag
    check.text = Localization.t("settings.on")
    _bind_text(check, "settings.on")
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

# ---------------------------------------------------------------- display

## A small section rule with a caption, so a longer options list stays scannable.
func _make_section_header(title: String, i18n_key: String = "") -> Control:
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 6)
    var label := Label.new()
    label.text = Localization.t(i18n_key) if i18n_key != "" else title
    if i18n_key != "":
        _bind_text(label, i18n_key)
    label.add_theme_font_size_override("font_size", 18)
    label.add_theme_color_override("font_color", Color(0.72, 0.62, 0.42))
    box.add_child(label)
    var rule := ColorRect.new()
    rule.color = Color(0.42, 0.34, 0.22, 0.55)
    rule.custom_minimum_size = Vector2(0, 1)
    box.add_child(rule)
    return box

func _add_option_row(
    parent: Node,
    label_text: String,
    tag: String,
    options: Array,
    i18n_key: String = ""
) -> OptionButton:
    var row := HBoxContainer.new()
    row.name = "Row_%s" % tag
    row.add_theme_constant_override("separation", 18)
    parent.add_child(row)

    var name_label := Label.new()
    name_label.name = "NameLabel"
    name_label.text = Localization.t(i18n_key) if i18n_key != "" else label_text
    if i18n_key != "":
        _bind_text(name_label, i18n_key)
    name_label.custom_minimum_size = Vector2(150, 0)
    name_label.add_theme_font_size_override("font_size", 21)
    name_label.add_theme_color_override("font_color", Color(0.90, 0.87, 0.78))
    row.add_child(name_label)

    var option := OptionButton.new()
    option.name = "Option_%s" % tag
    option.focus_mode = Control.FOCUS_ALL
    option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    option.custom_minimum_size = Vector2(0, 44)
    option.add_theme_font_size_override("font_size", 19)
    for index in options.size():
        option.add_item(str(options[index]), index)
    row.add_child(option)
    return option

func _on_resolution_selected(index: int) -> void:
    if GameSettings != null:
        GameSettings.set_resolution_index(index)

func _on_quality_selected(index: int) -> void:
    if GameSettings != null:
        GameSettings.set_quality_index(index)

func _on_frame_cap_selected(index: int) -> void:
    if GameSettings != null:
        GameSettings.set_frame_cap(int(GameSettings.FRAME_CAPS[index]))

func _on_language_selected(index: int) -> void:
    if GameSettings == null:
        return
    var code := str(GameSettings.LANGUAGES[clampi(index, 0, GameSettings.LANGUAGES.size() - 1)])
    GameSettings.set_language(code)
    _apply_language()

# ---------------------------------------------------------------- accessibility

func _on_shake_changed(value: float) -> void:
    if GameSettings != null:
        GameSettings.set_screen_shake(value)
    if _shake_value != null:
        _shake_value.text = "%d%%" % int(round(value * 100.0))

func _on_damage_numbers_toggled(pressed: bool) -> void:
    if GameSettings != null:
        GameSettings.set_damage_numbers(pressed)

func _on_ui_scale_selected(index: int) -> void:
    if GameSettings != null:
        GameSettings.set_ui_scale_index(index)

func _on_subtitles_toggled(pressed: bool) -> void:
    if GameSettings != null:
        GameSettings.set_subtitles_enabled(pressed)

# ---------------------------------------------------------------- rebinding

func _on_rebind_pressed() -> void:
    _open_rebind_overlay()

## The rebind list is built from GameSettings.REBINDABLE_ACTIONS so it can never
## drift from what the settings layer is willing to persist.
func _open_rebind_overlay() -> void:
    if _rebind_overlay != null and is_instance_valid(_rebind_overlay):
        return
    _rebind_overlay = Control.new()
    _rebind_overlay.name = "RebindOverlay"
    _rebind_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _rebind_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(_rebind_overlay)

    var dim := ColorRect.new()
    dim.color = Color(0.02, 0.02, 0.03, 0.86)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _rebind_overlay.add_child(dim)

    var panel := PanelContainer.new()
    panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    panel.custom_minimum_size = Vector2(680, 620)
    panel.add_theme_stylebox_override("panel", UIFactory.make_panel_style())
    _rebind_overlay.add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 10)
    panel.add_child(column)

    var title := Label.new()
    title.text = Localization.t("rebind.title")
    title.add_theme_font_size_override("font_size", 26)
    title.add_theme_color_override("font_color", Color(0.95, 0.88, 0.68))
    column.add_child(title)

    var hint := Label.new()
    hint.text = Localization.t("rebind.hint")
    hint.add_theme_font_size_override("font_size", 16)
    hint.add_theme_color_override("font_color", Color(0.66, 0.64, 0.58))
    column.add_child(hint)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.custom_minimum_size = Vector2(0, 420)
    column.add_child(scroll)

    var rows := VBoxContainer.new()
    rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    rows.add_theme_constant_override("separation", 6)
    scroll.add_child(rows)

    for action in GameSettings.REBINDABLE_ACTIONS:
        rows.add_child(_make_rebind_row(str(action)))

    var footer := HBoxContainer.new()
    footer.add_theme_constant_override("separation", 12)
    column.add_child(footer)

    var reset := Button.new()
    reset.text = Localization.t("rebind.reset")
    reset.custom_minimum_size = Vector2(0, 52)
    UIFactory.prepare_button(reset, Vector2(0, 52))
    reset.pressed.connect(_on_reset_bindings)
    footer.add_child(reset)

    var close_button := Button.new()
    close_button.text = Localization.t("rebind.close")
    close_button.custom_minimum_size = Vector2(0, 52)
    UIFactory.prepare_button(close_button, Vector2(0, 52))
    close_button.pressed.connect(_close_rebind_overlay)
    footer.add_child(close_button)

func _make_rebind_row(action: String) -> Control:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)

    var label := Label.new()
    label.text = _action_display_name(action)
    label.custom_minimum_size = Vector2(220, 0)
    label.add_theme_font_size_override("font_size", 19)
    label.add_theme_color_override("font_color", Color(0.88, 0.85, 0.76))
    row.add_child(label)

    var button := Button.new()
    button.name = "Bind_%s" % action
    button.text = GameSettings.binding_label(action)
    button.custom_minimum_size = Vector2(0, 44)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    UIFactory.prepare_button(button, Vector2(0, 44))
    button.set_meta("action", action)
    button.pressed.connect(_on_rebind_action_pressed.bind(action, button))
    row.add_child(button)
    return row

func _on_rebind_action_pressed(action: String, button: Button) -> void:
    _rebind_action = action
    button.text = Localization.t("rebind.press_key")

## Captures the next key press while a rebind is armed. Runs in _input so it sees
## the event before any gameplay handler consumes it.
func _input(event: InputEvent) -> void:
    if _rebind_action == "":
        return
    if not (event is InputEventKey):
        return
    var key_event := event as InputEventKey
    if not key_event.pressed or key_event.echo:
        return
    get_viewport().set_input_as_handled()
    var action := _rebind_action
    _rebind_action = ""
    if key_event.keycode == KEY_ESCAPE:
        _refresh_rebind_labels()
        return
    var code := key_event.physical_keycode
    if code == 0:
        code = key_event.keycode
    if code == KEY_DELETE:
        GameSettings.reset_bindings()
        _refresh_rebind_labels()
        return
    if GameSettings.set_binding(action, code):
        _refresh_rebind_labels()
    else:
        # Refuse the change rather than silently stealing another action's key.
        _refresh_rebind_labels()
        _show_rebind_conflict()

func _refresh_rebind_labels() -> void:
    if _rebind_overlay == null or not is_instance_valid(_rebind_overlay):
        return
    for action in GameSettings.REBINDABLE_ACTIONS:
        var button := _rebind_overlay.find_child("Bind_%s" % str(action), true, false)
        if button is Button:
            (button as Button).text = GameSettings.binding_label(str(action))

func _show_rebind_conflict() -> void:
    if _rebind_overlay == null or not is_instance_valid(_rebind_overlay):
        return
    var label := _rebind_overlay.find_child("RebindHint", true, false)
    if label is Label:
        (label as Label).text = Localization.t("rebind.conflict")

func _on_reset_bindings() -> void:
    GameSettings.reset_bindings()
    _refresh_rebind_labels()

func _close_rebind_overlay() -> void:
    _rebind_action = ""
    if _rebind_overlay != null and is_instance_valid(_rebind_overlay):
        _rebind_overlay.queue_free()
    _rebind_overlay = null

## Display names for rebindable actions. Declared at class scope because GDScript
## does not allow a const inside a function.
const ACTION_NAMES := {
    "move_left": "左移", "move_right": "右移", "move_up": "上移", "move_down": "下移",
    "jump": "跳跃", "attack": "攻击", "dash": "闪避", "skill": "技能",
    "ultimate": "大招", "talisman": "锦囊", "revive": "救援",
    "skill_1": "技能 1", "skill_2": "技能 2", "skill_3": "技能 3", "skill_4": "技能 4",
}

static func _action_display_name(action: String) -> String:
    var fallback := str(ACTION_NAMES.get(action, action))
    return Localization.t_or("action.%s" % action, fallback)
