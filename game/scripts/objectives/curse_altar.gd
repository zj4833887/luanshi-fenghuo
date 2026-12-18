extends CanvasLayer
const Localization := preload("res://game/scripts/meta/localization.gd")

signal curse_chosen(item: Dictionary)

const ItemDatabase := preload("res://game/scripts/item_database.gd")

var _options: Array = []
var _built: bool = false

@onready var title_label: Label = $AltarBox/TitleLabel
@onready var options_box: VBoxContainer = $AltarBox/OptionsBox
@onready var hint_label: Label = $AltarBox/HintLabel

func _ready() -> void:
    if NetworkManager.is_network_active() and not NetworkManager.is_host:
        set_waiting()
        return
    setup_options(generate_options())

func generate_options() -> Array:
    var pool := ItemDatabase.get_cursed_items()
    pool = pool.duplicate()
    pool.shuffle()
    return pool.slice(0, mini(3, pool.size()))

func set_waiting() -> void:
    _built = true
    hint_label.text = Localization.t("obj.curse_wait_host")
    for child in options_box.get_children():
        child.queue_free()

func setup_options(options: Array) -> void:
    _built = true
    _options = options.duplicate()
    for child in options_box.get_children():
        child.queue_free()
    for option in _options:
        var button := Button.new()
        var curse_name := Localization.data("item", str(option.get("id", "")), "name", str(option["name"]))
        button.text = "%s：%s" % [curse_name, _describe_curse(option)]
        button.pressed.connect(_on_option_pressed.bind(option))
        options_box.add_child(button)
    hint_label.text = Localization.t("obj.curse_choose")

func get_options() -> Array:
    return _options.duplicate()

func disable_choices() -> void:
    for child in options_box.get_children():
        if child is Button:
            child.disabled = true

func _describe_curse(item: Dictionary) -> String:
    var custom := str(item.get("description", ""))
    if custom != "":
        return Localization.data("item", str(item.get("id", "")), "desc", custom)
    match item["effect_type"]:
        "curse_attack_for_health":
            return Localization.format("curse.attack_for_health", {"value": item["value"]})
        "curse_skill_for_health":
            return Localization.format("curse.skill_for_health", {"value": item["value"]})
        "curse_damage_for_speed":
            return Localization.format("curse.damage_for_speed", {"value": item["value"]})
        "curse_attack_for_cooldown":
            return Localization.format("curse.attack_for_cooldown", {"value": item["value"]})
        "curse_health_cost_damage":
            return Localization.format("curse.health_cost_damage", {"value": item["value"]})
    return item.get("effect", "")

func _on_option_pressed(item: Dictionary) -> void:
    hint_label.text = Localization.format("obj.curse_chosen", {
        "name": Localization.data("item", str(item.get("id", "")), "name", str(item["name"]))
    })
    disable_choices()
    curse_chosen.emit(item)
