extends Area2D

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")

var item: Dictionary = {}
var pickup_id: int = 0
var _collected: bool = false

func _ready() -> void:
    body_entered.connect(_on_body_entered)
    if item.is_empty():
        item = ItemDatabase.get_random_normal_item()
    if pickup_id == 0:
        pickup_id = get_instance_id()
    $Label.text = Localization.data("item", str(item.get("id", "")), "name", str(item["name"]))
    if item["element"] == "诅咒":
        $Visual.color = Color(0.42, 0.12, 0.42)
        $Label.add_theme_color_override("font_color", Color(0.85, 0.5, 0.95))

func _on_body_entered(body: Node2D) -> void:
    if _collected or not body.is_in_group("players") or not body.is_local_player:
        return
    _collected = true
    visible = false
    AudioDirector.play("pickup", -6.0)
    BattleAuthority.request_item_pickup(pickup_id, body.network_owner_id, item)
