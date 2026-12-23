extends CanvasLayer

signal choice_made(index: int)

const Localization := preload("res://game/scripts/meta/localization.gd")

var _options: Array = []

@onready var panel: ColorRect = $Dim
@onready var title_label: Label = $ChoiceBox/TitleLabel
@onready var hint_label: Label = $ChoiceBox/HintLabel
@onready var options_box: VBoxContainer = $ChoiceBox/OptionsBox

func _ready() -> void:
    visible = false

func setup(title: String, hint: String, options: Array) -> void:
    _options = options.duplicate()
    title_label.text = title
    hint_label.text = hint
    for child in options_box.get_children():
        child.queue_free()
    for index in _options.size():
        var option: Dictionary = _options[index]
        var button := Button.new()
        button.text = Localization.format("level_choice.option", {
            "title": str(option.get("title", "")),
            "desc": str(option.get("desc", "")),
        })
        button.custom_minimum_size = Vector2(520, 46)
        button.pressed.connect(_on_option_pressed.bind(index))
        options_box.add_child(button)
    visible = true

func disable_choices() -> void:
    for child in options_box.get_children():
        if child is Button:
            child.disabled = true

func _on_option_pressed(index: int) -> void:
    disable_choices()
    choice_made.emit(index)
