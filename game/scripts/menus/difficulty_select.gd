extends Control

const CHARACTER_SELECT_SCENE := preload("res://game/scenes/menus/character_select.tscn")
const Localization := preload("res://game/scripts/meta/localization.gd")
const DIFFICULTY_COLORS := [
    Color(0.30, 0.58, 0.42),
    Color(0.64, 0.52, 0.22),
    Color(0.78, 0.36, 0.18),
    Color(0.58, 0.24, 0.52),
    Color(0.74, 0.12, 0.10)
]

@onready var options_box: HBoxContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel

func _ready() -> void:
    UIFactory.style_screen(self, "res://assets/backgrounds/chapter1.png")
    var back_button := UIFactory.add_back_button(
        self, Localization.t("difficulty.back"), _on_back_pressed
    )
    var focus_buttons: Array[Control] = []
    var first_button: Button = null
    for difficulty_index in range(1, 6):
        var unlocked: bool = difficulty_index <= clampi(Progression.unlocked_difficulty, 1, 5)
        var difficulty_name := Localization.t("difficulty.%d.name" % difficulty_index)
        var card := PanelContainer.new()
        card.custom_minimum_size = Vector2(290, 360)
        card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        card.modulate = Color.WHITE if unlocked else Color(0.56, 0.56, 0.56, 0.72)
        options_box.add_child(card)
        var box := VBoxContainer.new()
        box.add_theme_constant_override("separation", 12)
        card.add_child(box)
        var number := Label.new()
        number.text = ["I", "II", "III", "IV", "V"][difficulty_index - 1]
        number.add_theme_font_size_override("font_size", 18)
        number.add_theme_color_override("font_color", DIFFICULTY_COLORS[difficulty_index - 1])
        box.add_child(number)
        var name_label := Label.new()
        name_label.text = difficulty_name
        name_label.add_theme_font_size_override("font_size", 34)
        box.add_child(name_label)
        var tag := Label.new()
        tag.text = Localization.t("difficulty.%d.desc" % difficulty_index)
        tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        tag.add_theme_font_size_override("font_size", 15)
        tag.add_theme_color_override("font_color", Color(0.62, 0.66, 0.66))
        box.add_child(tag)
        var rule := ColorRect.new()
        rule.custom_minimum_size = Vector2(0, 1)
        rule.color = Color(0.28, 0.26, 0.20, 0.8)
        box.add_child(rule)
        var info := Label.new()
        # 数值必须和 enemy.gd / boss_generic.gd 里的真实倍率一致，否则玩家是在
        # 按一张假的说明卡做选择。
        info.text = Localization.format("difficulty.stats", {
            "enemy": 100 + (difficulty_index - 1) * 30,
            "boss": 100 + (difficulty_index - 1) * 12,
            "gold": 100 + (difficulty_index - 1) * 8
        })
        info.add_theme_font_size_override("font_size", 15)
        info.add_theme_color_override("font_color", Color(0.72, 0.74, 0.72))
        box.add_child(info)
        var spacer := Control.new()
        spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
        box.add_child(spacer)
        var button := Button.new()
        button.custom_minimum_size = Vector2(0, 54)
        if unlocked:
            button.text = Localization.t(
                "difficulty.enter" if difficulty_index == Progression.unlocked_difficulty else "difficulty.replay"
            )
            button.pressed.connect(_on_difficulty_selected.bind(difficulty_index))
            UIFactory.prepare_button(button, Vector2(0, 54))
            focus_buttons.append(button)
            if first_button == null:
                first_button = button
        else:
            button.text = Localization.t("difficulty.locked")
            button.disabled = true
        box.add_child(button)
    UIFactory.link_focus_horizontal(focus_buttons)
    for button in focus_buttons:
        button.focus_neighbor_bottom = button.get_path_to(back_button)
    if not focus_buttons.is_empty():
        back_button.focus_neighbor_top = back_button.get_path_to(focus_buttons[0])
        back_button.focus_previous = back_button.get_path_to(focus_buttons[focus_buttons.size() - 1])
    if first_button != null:
        first_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _on_back_pressed()

func _on_difficulty_selected(difficulty: int) -> void:
    GameState.selected_difficulty = difficulty
    if RunState != null:
        RunState.end_run()
    UIFactory.play_confirm()
    get_tree().change_scene_to_packed(CHARACTER_SELECT_SCENE)

func _on_back_pressed() -> void:
    get_tree().change_scene_to_file("res://game/scenes/menus/main_menu.tscn")
