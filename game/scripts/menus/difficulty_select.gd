extends Control

const CHARACTER_SELECT_SCENE := preload("res://game/scenes/menus/character_select.tscn")
const DIFFICULTY_NAMES := ["轻松", "普通", "困难", "噩梦", "炼狱"]

@onready var options_box: VBoxContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel

func _ready() -> void:
    for difficulty_index in range(1, 6):
        var button := Button.new()
        var unlocked: bool = difficulty_index <= Progression.unlocked_difficulty
        var difficulty_name: String = DIFFICULTY_NAMES[difficulty_index - 1]
        if unlocked:
            button.text = "难度 %d：%s" % [difficulty_index, difficulty_name]
            button.pressed.connect(_on_difficulty_selected.bind(difficulty_index))
        else:
            button.text = "难度 %d：%s（未解锁）" % [difficulty_index, difficulty_name]
            button.disabled = true
        options_box.add_child(button)

func _on_difficulty_selected(difficulty: int) -> void:
    GameState.selected_difficulty = difficulty
    get_tree().change_scene_to_packed(CHARACTER_SELECT_SCENE)
