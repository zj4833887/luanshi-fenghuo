extends Node

## Carries gold, loot and talismans between the levels of one campaign run so
## that a shop is actually worth visiting. A run ends on death or on a boss
## clear, and the next run starts from zero.

signal changed(gold: int, item_count: int)

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const SAVE_PATH := "user://run_save.cfg"

var active: bool = false
var gold: int = 0
var item_ids: Array[String] = []
var hex_ids: Array[String] = []
## Offer keys ("stage:..." / "boss:...") already consumed this run, so a
## reconnect or re-entering the same room never hands out a second pick.
var hex_offer_keys: Array[String] = []
var hex_choices_made: int = 0
var talisman: Dictionary = {}
var levels_cleared: int = 0
## Last campaign-map layer reached. Kept separately from levels_cleared so a
## handoff snapshot can resume at the right room on the map.
var chapter_layer: int = 0

func begin_run(starting_gold: int = 0) -> void:
    active = true
    gold = maxi(starting_gold, 0)
    item_ids.clear()
    hex_ids.clear()
    hex_offer_keys.clear()
    hex_choices_made = 0
    talisman.clear()
    levels_cleared = 0
    chapter_layer = 0
    clear_save()
    changed.emit(gold, item_ids.size())

func end_run() -> void:
    active = false
    gold = 0
    item_ids.clear()
    hex_ids.clear()
    hex_offer_keys.clear()
    hex_choices_made = 0
    talisman.clear()
    levels_cleared = 0
    chapter_layer = 0
    clear_save()
    changed.emit(gold, item_ids.size())

func bank_from_player(player_node: Node) -> void:
    if player_node == null or not is_instance_valid(player_node):
        return
    snapshot_from_player(player_node, false)
    levels_cleared += 1
    save_run()

func snapshot_from_player(player_node: Node, write_save: bool = true) -> void:
    if player_node == null or not is_instance_valid(player_node):
        return
    if not active:
        return
    gold = maxi(int(player_node.get("gold")), 0)
    item_ids.clear()
    var raw_items = player_node.get("items")
    if raw_items is Array:
        for raw_id in raw_items:
            item_ids.append(str(raw_id))
    var raw_talisman = player_node.get("talisman")
    talisman = raw_talisman.duplicate() if raw_talisman is Dictionary else {}
    hex_ids.clear()
    var raw_hexes = player_node.get("hex_ids")
    if raw_hexes is Array:
        for raw_hex in raw_hexes:
            hex_ids.append(str(raw_hex))
    changed.emit(gold, item_ids.size())
    if write_save:
        save_run()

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
    if player_node.has_method("sync_hex_snapshot"):
        player_node.sync_hex_snapshot(hex_ids.duplicate())
    if player_node.has_signal("gold_changed"):
        player_node.gold_changed.emit(gold)
    if player_node.has_signal("item_acquired"):
        player_node.item_acquired.emit("", "")

func summary() -> String:
    return "金币 %d ｜ 行囊 %d 件" % [gold, item_ids.size()]

func to_dict() -> Dictionary:
    return {
        "active": active,
        "gold": gold,
        "item_ids": item_ids.duplicate(),
        "hex_ids": hex_ids.duplicate(),
        "hex_offer_keys": hex_offer_keys.duplicate(),
        "hex_choices_made": hex_choices_made,
        "talisman": talisman.duplicate(true),
        "levels_cleared": levels_cleared,
        "chapter_layer": chapter_layer,
        "chapter_id": GameState.selected_chapter,
        "character_id": GameState.selected_character,
        "difficulty": GameState.selected_difficulty,
        "run_seed": GameState.run_seed,
        "cycle_count": GameState.cycle_count,
    }

func from_dict(data: Dictionary) -> void:
    active = bool(data.get("active", false))
    gold = maxi(int(data.get("gold", 0)), 0)
    item_ids.clear()
    var raw_items = data.get("item_ids", [])
    if raw_items is Array:
        for raw_id in raw_items:
            item_ids.append(str(raw_id))
    hex_ids.clear()
    var raw_hexes = data.get("hex_ids", [])
    if raw_hexes is Array:
        for raw_hex in raw_hexes:
            hex_ids.append(str(raw_hex))
    hex_offer_keys.clear()
    var raw_offer_keys = data.get("hex_offer_keys", [])
    if raw_offer_keys is Array:
        for raw_key in raw_offer_keys:
            hex_offer_keys.append(str(raw_key))
    hex_choices_made = maxi(int(data.get("hex_choices_made", 0)), 0)
    var raw_talisman = data.get("talisman", {})
    talisman = raw_talisman.duplicate(true) if raw_talisman is Dictionary else {}
    levels_cleared = maxi(int(data.get("levels_cleared", 0)), 0)
    chapter_layer = maxi(int(data.get("chapter_layer", 0)), 0)
    var chapter := str(data.get("chapter_id", ""))
    if chapter != "":
        GameState.selected_chapter = chapter
        if chapter_layer > 0 and Progression != null:
            var existing_layer := Progression.get_chapter_layer(chapter)
            if chapter_layer > existing_layer:
                Progression.chapter_layer_progress[chapter] = chapter_layer
    var character := str(data.get("character_id", ""))
    if character != "":
        GameState.selected_character = character
    GameState.selected_difficulty = clampi(int(data.get("difficulty", 1)), 1, 5)
    GameState.run_seed = int(data.get("run_seed", 0))
    GameState.cycle_count = maxi(int(data.get("cycle_count", 0)), 0)
    changed.emit(gold, item_ids.size())

func save_run(force: bool = false) -> bool:
    if not active:
        return false
    if not force and NetworkManager != null and NetworkManager.is_network_active():
        return false
    var config := ConfigFile.new()
    config.set_value("run", "data", to_dict())
    return config.save(SAVE_PATH) == OK

func load_run() -> bool:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) != OK:
        return false
    var data = config.get_value("run", "data", {})
    if not data is Dictionary:
        return false
    from_dict(data)
    return active

func has_save() -> bool:
    return bool(peek_save().get("active", false))

func peek_save() -> Dictionary:
    if not FileAccess.file_exists(SAVE_PATH):
        return {}
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) != OK:
        return {}
    var data = config.get_value("run", "data", {})
    return data if data is Dictionary else {}

func clear_save() -> void:
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
