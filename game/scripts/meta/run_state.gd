extends Node

## Carries gold, loot and talismans between the levels of one campaign run so
## that a shop is actually worth visiting. A run ends on death or on a boss
## clear, and the next run starts from zero.

signal changed(gold: int, item_count: int)

const ItemDatabase := preload("res://game/scripts/item_database.gd")

var active: bool = false
var gold: int = 0
var item_ids: Array[String] = []
var talisman: Dictionary = {}
var levels_cleared: int = 0

func begin_run(starting_gold: int = 0) -> void:
    active = true
    gold = maxi(starting_gold, 0)
    item_ids.clear()
    talisman.clear()
    levels_cleared = 0
    changed.emit(gold, item_ids.size())

func end_run() -> void:
    active = false
    gold = 0
    item_ids.clear()
    talisman.clear()
    levels_cleared = 0
    changed.emit(gold, item_ids.size())

func bank_from_player(player_node: Node) -> void:
    if player_node == null or not is_instance_valid(player_node):
        return
    active = true
    gold = int(player_node.get("gold"))
    item_ids.clear()
    var raw_items = player_node.get("items")
    if raw_items is Array:
        for raw_id in raw_items:
            item_ids.append(str(raw_id))
    var raw_talisman = player_node.get("talisman")
    talisman = raw_talisman.duplicate() if raw_talisman is Dictionary else {}
    levels_cleared += 1
    changed.emit(gold, item_ids.size())

func apply_to_player(player_node: Node) -> void:
    if not active or player_node == null or not is_instance_valid(player_node):
        return
    var talisman_item := talisman.duplicate()
    if player_node.has_method("sync_item_snapshot"):
        player_node.sync_item_snapshot(item_ids.duplicate(), talisman_item)
    else:
        for raw_id in item_ids:
            var item: Dictionary = ItemDatabase.get_item(str(raw_id))
            if item.is_empty():
                continue
            if player_node.has_method("receive_authority_item"):
                player_node.receive_authority_item(item)
        if not talisman_item.is_empty() and player_node.has_method("receive_authority_item"):
            player_node.receive_authority_item(talisman_item)
    player_node.set("gold", gold)
    if player_node.has_signal("gold_changed"):
        player_node.gold_changed.emit(gold)
    if player_node.has_signal("item_acquired"):
        player_node.item_acquired.emit("", "")

func summary() -> String:
    return "金币 %d ｜ 行囊 %d 件" % [gold, item_ids.size()]
