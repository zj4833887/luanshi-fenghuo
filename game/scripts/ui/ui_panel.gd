extends Control

@export var backdrop_path: String = "res://assets/backgrounds/chapter1.png"
@export var panel_title: String = ""
@export var panel_subtitle: String = ""
@export var corner_text: String = "THREE KINGDOMS · CO-OP ROGUELITE"

func _ready() -> void:
    UIFactory.style_screen(self, backdrop_path)
    if panel_title != "":
        UIFactory.add_header(self, panel_title, panel_subtitle)
    if corner_text != "":
        UIFactory.add_corner_mark(self, corner_text)
    _decorate_buttons(self)

func _decorate_buttons(node: Node) -> void:
    for child in node.get_children():
        if child is Button:
            UIFactory.prepare_button(child)
        _decorate_buttons(child)
