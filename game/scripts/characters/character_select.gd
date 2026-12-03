extends Control

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const CHAPTER_SELECT_SCENE := preload("res://game/scenes/menus/chapter_select.tscn")
const DIFFICULTY_SELECT_SCENE := "res://game/scenes/menus/difficulty_select.tscn"

@onready var options_box: GridContainer = $OptionsBox
@onready var status_label: Label = $StatusLabel

func _ready() -> void:
    UIFactory.style_screen(self, "res://art_design/overview.png")
    var first_button: Button = null
    for character_id in CharacterDatabase.CHARACTERS:
        var character: Dictionary = CharacterDatabase.CHARACTERS[character_id]
        var button := Button.new()
        button.text = "%s\n%s\n\n生命 %d    伤害 %d\n移速 %d" % [
            character["name"],
            character["role"],
            character["health"],
            character["damage"],
            int(character["speed"])
        ]
        button.custom_minimum_size = Vector2(520, 220)
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.add_theme_font_size_override("font_size", 24)
        UIFactory.prepare_button(button, Vector2(520, 220))
        button.pressed.connect(_on_character_selected.bind(character_id))
        button.focus_entered.connect(_on_character_focused.bind(character_id))
        button.mouse_entered.connect(_on_character_focused.bind(character_id))
        options_box.add_child(button)
        if first_button == null:
            first_button = button
    UIFactory.add_back_button(self, "返回难度", _on_back_pressed)
    if first_button != null:
        first_button.grab_focus()

func _on_character_selected(character_id: String) -> void:
    GameState.selected_character = character_id
    if GameState.run_seed == 0:
        GameState.begin_run()
    UIFactory.play_confirm()
    get_tree().change_scene_to_packed(CHAPTER_SELECT_SCENE)

func _on_character_focused(character_id: String) -> void:
    var character: Dictionary = CharacterDatabase.get_character(character_id)
    status_label.text = "%s · %s    生命 %d / 伤害 %d / 移速 %d" % [
        character["name"],
        character["role"],
        character["health"],
        character["damage"],
        int(character["speed"])
    ]

func _on_back_pressed() -> void:
    get_tree().change_scene_to_file(DIFFICULTY_SELECT_SCENE)
