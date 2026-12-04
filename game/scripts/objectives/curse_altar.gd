extends CanvasLayer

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
    hint_label.text = "等待主机抽取诅咒..."
    for child in options_box.get_children():
        child.queue_free()

func setup_options(options: Array) -> void:
    _built = true
    _options = options.duplicate()
    for child in options_box.get_children():
        child.queue_free()
    for option in _options:
        var button := Button.new()
        button.text = "%s：%s" % [option["name"], _describe_curse(option)]
        button.pressed.connect(_on_option_pressed.bind(option))
        options_box.add_child(button)
    hint_label.text = "选择一项诅咒，换取奖励宝箱"

func get_options() -> Array:
    return _options.duplicate()

func disable_choices() -> void:
    for child in options_box.get_children():
        if child is Button:
            child.disabled = true

func _describe_curse(item: Dictionary) -> String:
    var custom := str(item.get("description", ""))
    if custom != "":
        return custom
    match item["effect_type"]:
        "curse_attack_for_health": return "攻击 +%d，最大生命 -150" % item["value"]
        "curse_skill_for_health": return "技能/大招 +%d，最大生命 -120" % item["value"]
        "curse_damage_for_speed": return "攻击 +%d，移速 -60" % item["value"]
        "curse_attack_for_cooldown": return "攻击 +%d，普攻变慢" % item["value"]
        "curse_health_cost_damage": return "攻击 +%d，立即受伤 100" % item["value"]
    return item.get("effect", "")

func _on_option_pressed(item: Dictionary) -> void:
    hint_label.text = "已选择：%s" % item["name"]
    disable_choices()
    curse_chosen.emit(item)
