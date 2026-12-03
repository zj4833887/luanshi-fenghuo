extends Control

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const CHAPTER_SELECT_SCENE := preload("res://game/scenes/menus/chapter_select.tscn")

@onready var options_box: VBoxContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel

func _ready() -> void:
    for character_id in CharacterDatabase.CHARACTERS:
        var character: Dictionary = CharacterDatabase.CHARACTERS[character_id]
        var button := Button.new()
        button.text = "%s（%s） 生命:%d 伤害:%d" % [
            character["name"], character["role"], character["health"], character["damage"]
        ]
        button.pressed.connect(_on_character_selected.bind(character_id))
        options_box.add_child(button)

func _on_character_selected(character_id: String) -> void:
    GameState.selected_character = character_id
    if GameState.run_seed == 0:
        GameState.begin_run()
    get_tree().change_scene_to_packed(CHAPTER_SELECT_SCENE)
