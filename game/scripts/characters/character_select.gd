extends Control

const TEST_SCENE := preload("res://game/scenes/environment/test_plain.tscn")
const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")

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
    var packed_scene: PackedScene = TEST_SCENE
    var scene := packed_scene.instantiate()
    scene.set("selected_character", character_id)
    get_tree().root.add_child(scene)
    get_tree().current_scene.queue_free()
    get_tree().current_scene = scene
