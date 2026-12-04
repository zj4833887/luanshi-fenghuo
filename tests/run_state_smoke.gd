extends Node

const PLAYER_SCENE := preload("res://game/scenes/characters/player.tscn")
const ItemDatabase := preload("res://game/scripts/item_database.gd")

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
    _test_begin_and_bank()
    _test_apply_restores_gold_and_items()
    _test_save_round_trip()
    _test_end_run_clears()
    print("RESULT total=%d failed=%d" % [_passed + _failed, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, condition: bool) -> void:
    if condition:
        _passed += 1
        print("PASS %s" % label)
    else:
        _failed += 1
        print("FAIL %s" % label)

func _make_player() -> Node:
    var node := PLAYER_SCENE.instantiate()
    add_child(node)
    return node

func _test_begin_and_bank() -> void:
    RunState.begin_run()
    _check("begin_run_active", RunState.active)
    _check("begin_run_gold_zero", RunState.gold == 0)
    _check("begin_run_items_zero", RunState.item_ids.is_empty())

    var player := _make_player()
    player.gold = 640
    player.items.append("G01")
    player.items.append("W01")
    RunState.bank_from_player(player)
    _check("bank_gold", RunState.gold == 640)
    _check("bank_items", RunState.item_ids.size() == 2)
    _check("bank_cleared", RunState.levels_cleared == 1)
    _check("bank_summary", RunState.summary().contains("640"))
    player.queue_free()

func _test_apply_restores_gold_and_items() -> void:
    var player := _make_player()
    RunState.apply_to_player(player)
    _check("apply_gold", int(player.gold) == 640)
    _check("apply_items", player.items.size() == 2)
    _check("apply_item_effect", player.attack_damage > 0)
    player.queue_free()

func _test_end_run_clears() -> void:
    RunState.end_run()
    _check("end_run_inactive", not RunState.active)
    _check("end_run_gold_zero", RunState.gold == 0)
    _check("end_run_items_zero", RunState.item_ids.is_empty())
    _check("end_run_levels_zero", RunState.levels_cleared == 0)

func _test_save_round_trip() -> void:
    RunState.clear_save()
    GameState.selected_chapter = "chapter2"
    GameState.selected_character = "zhaoyun"
    GameState.selected_difficulty = 3
    GameState.run_seed = 424242
    GameState.cycle_count = 2
    RunState.begin_run()
    var player := _make_player()
    player.gold = 777
    player.items.append("G01")
    RunState.snapshot_from_player(player)
    player.queue_free()
    _check("save_file_written", RunState.has_save())
    _check("save_levels", RunState.levels_cleared == 0)

    RunState.active = false
    RunState.gold = 0
    RunState.item_ids.clear()
    _check("save_load_ok", RunState.load_run())
    _check("save_restores_active", RunState.active)
    _check("save_restores_gold", RunState.gold == 777)
    _check("save_restores_items", RunState.item_ids.size() == 1)
    _check("save_restores_chapter", GameState.selected_chapter == "chapter2")
    _check("save_restores_character", GameState.selected_character == "zhaoyun")
    _check("save_restores_difficulty", GameState.selected_difficulty == 3)
    _check("save_restores_seed", GameState.run_seed == 424242)
    _check("save_restores_cycle", GameState.cycle_count == 2)

    var restored := _make_player()
    RunState.apply_to_player(restored)
    RunState.apply_to_player(restored)
    _check("save_apply_no_duplicate_items", restored.items.size() == 1)
    _check("save_apply_gold", int(restored.gold) == 777)
    restored.queue_free()
    RunState.clear_save()
    _check("save_cleared", not RunState.has_save())
