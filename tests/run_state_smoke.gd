extends Node

const PLAYER_SCENE := preload("res://game/scenes/characters/player.tscn")
const ItemDatabase := preload("res://game/scripts/item_database.gd")

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
    _test_begin_and_bank()
    _test_apply_restores_gold_and_items()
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
