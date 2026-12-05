extends Control

const CHARACTER_SELECT_SCENE := preload("res://game/scenes/menus/character_select.tscn")
const DIFFICULTY_NAMES := ["轻松", "普通", "困难", "噩梦", "炼狱"]
const DIFFICULTY_TAGS := [
    "适合首次体验 · 敌人伤害较低",
    "标准战场节奏 · 推荐 1-2 人",
    "精英开始携带词缀 · 补给更少",
    "夜袭与火攻频率提升 · 敌人会追击",
    "为四人队伍准备的极限战场"
]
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
    UIFactory.add_back_button(self, "返回主菜单", _on_back_pressed)
    var first_button: Button = null
    for difficulty_index in range(1, 6):
        var unlocked: bool = difficulty_index <= clampi(Progression.unlocked_difficulty, 1, 5)
        var difficulty_name: String = DIFFICULTY_NAMES[difficulty_index - 1]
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
        tag.text = DIFFICULTY_TAGS[difficulty_index - 1]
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
        info.text = "敌军血量  %d%%\n首领血量  %d%%\n金币收益  %d%%" % [
            100 + (difficulty_index - 1) * 30,
            100 + (difficulty_index - 1) * 12,
            100 + (difficulty_index - 1) * 8
        ]
        info.add_theme_font_size_override("font_size", 15)
        info.add_theme_color_override("font_color", Color(0.72, 0.74, 0.72))
        box.add_child(info)
        var spacer := Control.new()
        spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
        box.add_child(spacer)
        var button := Button.new()
        button.custom_minimum_size = Vector2(0, 54)
        if unlocked:
            button.text = "进入战场" if difficulty_index == Progression.unlocked_difficulty else "重游此难度"
            button.pressed.connect(_on_difficulty_selected.bind(difficulty_index))
            UIFactory.prepare_button(button, Vector2(0, 54))
            if first_button == null:
                first_button = button
        else:
            button.text = "尚未解锁"
            button.disabled = true
        box.add_child(button)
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
