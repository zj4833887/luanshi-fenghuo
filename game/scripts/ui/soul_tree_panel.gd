extends Control
## 魂火天赋面板：局外用魂火永久强化六项基础属性。
## 这是肉鸽"每局结束都有所得"的落点，也是玩家反复开局的理由。

signal closed

const ROW_HEIGHT := 92

var _soul_label: Label
var _summary_label: Label
var _rows_box: VBoxContainer
var _focus_controls: Array[Control] = []
var _row_widgets: Dictionary = {}


func _ready() -> void:
	UIFactory.apply_theme(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	_refresh()
	visible = true
	if not _focus_controls.is_empty():
		_focus_controls[0].grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.012, 0.015, 0.02, 0.72)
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
	frame.custom_minimum_size = Vector2(920, 760)
	var frame_style := UISkin.frame_style("panel", "panel_2", Color(0, 0, 0, 0), true)
	if frame_style != null:
		frame_style.modulate_color = Color(0.64, 0.59, 0.50)
		frame.add_theme_stylebox_override("panel", frame_style)
	else:
		frame.add_theme_stylebox_override("panel", UIFactory.make_panel_style())
	center.add_child(frame)
	UIFactory.add_panel_gloss(frame)
	UIFactory.make_responsive(frame, Vector2(920, 760))

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 28)
	frame.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	var title := Label.new()
	title.text = "魂 火 · 天 赋"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.76))
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	title.add_theme_constant_override("outline_size", 6)
	column.add_child(title)

	_soul_label = Label.new()
	_soul_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_soul_label.add_theme_font_size_override("font_size", 20)
	_soul_label.add_theme_color_override("font_color", Color(0.95, 0.72, 0.32))
	column.add_child(_soul_label)

	var hint := Label.new()
	hint.text = "每局结束都会结算魂火（胜败都有），花在这里的强化永久生效。"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.66, 0.68, 0.66))
	column.add_child(hint)

	var rule := ColorRect.new()
	rule.color = Color(0.72, 0.56, 0.24, 0.85)
	rule.custom_minimum_size = Vector2(0, 2)
	column.add_child(rule)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_rows_box)

	for talent_id in MetaProgression.TALENTS.keys():
		_build_row(talent_id)

	_summary_label = Label.new()
	_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_label.add_theme_font_size_override("font_size", 15)
	_summary_label.add_theme_color_override("font_color", Color(0.58, 0.62, 0.60))
	column.add_child(_summary_label)

	var back := Button.new()
	back.text = "返 回"
	UIFactory.prepare_button(back, Vector2(0, 58))
	back.pressed.connect(close)
	column.add_child(back)
	_focus_controls.append(back)


func _build_row(talent_id: String) -> void:
	var info: Dictionary = MetaProgression.TALENTS[talent_id]
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.add_theme_stylebox_override("panel", UIFactory.make_card_style(Color(0.72, 0.56, 0.24)))
	_rows_box.add_child(row)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	row.add_child(margin)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	margin.add_child(line)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	line.add_child(text_col)

	var name_label := Label.new()
	name_label.text = "%s  %s" % [str(info.get("name", "")), _level_text(talent_id)]
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.82))
	text_col.add_child(name_label)

	var desc_label := Label.new()
	desc_label.text = str(info.get("desc", ""))
	desc_label.add_theme_font_size_override("font_size", 15)
	desc_label.add_theme_color_override("font_color", Color(0.68, 0.70, 0.68))
	text_col.add_child(desc_label)

	var upgrade := Button.new()
	upgrade.custom_minimum_size = Vector2(190, 52)
	upgrade.text = "升级"
	UIFactory.prepare_button(upgrade, Vector2(190, 52))
	upgrade.pressed.connect(_on_upgrade_pressed.bind(talent_id))
	line.add_child(upgrade)
	_focus_controls.append(upgrade)

	_row_widgets[talent_id] = {
		"name": name_label,
		"button": upgrade,
	}


func _level_text(talent_id: String) -> String:
	return "Lv %d / %d" % [
		MetaProgression.get_level(talent_id),
		MetaProgression.get_max_level(talent_id),
	]


func _on_upgrade_pressed(talent_id: String) -> void:
	if MetaProgression.upgrade(talent_id):
		UIFactory.play_confirm()
	_refresh()


func _refresh() -> void:
	if MetaProgression == null:
		return
	_soul_label.text = "持有魂火：%d" % MetaProgression.soul
	_summary_label.text = MetaProgression.summary()
	for talent_id in _row_widgets.keys():
		var widgets: Dictionary = _row_widgets[talent_id]
		var name_label: Label = widgets.get("name")
		var button: Button = widgets.get("button")
		if name_label != null:
			var info: Dictionary = MetaProgression.TALENTS[talent_id]
			name_label.text = "%s  %s" % [str(info.get("name", "")), _level_text(talent_id)]
		if button == null:
			continue
		var cost := MetaProgression.get_upgrade_cost(talent_id)
		if cost < 0:
			button.text = "已满级"
			button.disabled = true
			continue
		button.text = "升级 · %d 魂火" % cost
		button.disabled = not MetaProgression.can_upgrade(talent_id)
