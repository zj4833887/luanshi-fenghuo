extends Node

const MAIN_MENU := preload("res://game/scenes/menus/main_menu.tscn")
const CAMPAIGN_MAP := preload("res://game/scenes/menus/campaign_map.tscn")

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
    await _run()
    print("RESULT total=%d failed=%d" % [_passed + _failed, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, condition: bool) -> void:
    if condition:
        _passed += 1
        print("PASS %s" % label)
    else:
        _failed += 1
        print("FAIL %s" % label)

func _run() -> void:
    RunState.clear_save()

    var menu := MAIN_MENU.instantiate()
    add_child(menu)
    await get_tree().process_frame
    var continue_button: Button = menu.get_node("LeftColumn/MenuBox/ContinueButton")
    _check("menu_has_continue_button", continue_button != null)
    _check("menu_hides_continue_without_save", not continue_button.visible)
    menu.queue_free()
    await get_tree().process_frame

    GameState.selected_chapter = "chapter2"
    GameState.selected_character = "zhaoyun"
    GameState.selected_difficulty = 2
    GameState.run_seed = 987654
    GameState.cycle_count = 0
    RunState.begin_run()
    RunState.gold = 512
    RunState.item_ids.append("G01")
    RunState.levels_cleared = 3
    RunState.save_run()
    _check("save_written", RunState.has_save())

    RunState.active = false
    RunState.gold = 0
    RunState.item_ids.clear()
    RunState.levels_cleared = 0
    GameState.selected_chapter = "chapter1"

    var menu2 := MAIN_MENU.instantiate()
    add_child(menu2)
    await get_tree().process_frame
    var button2: Button = menu2.get_node("LeftColumn/MenuBox/ContinueButton")
    _check("menu_shows_continue_with_save", button2.visible)
    _check("menu_continue_label_has_chapter", button2.text.contains("讨伐董卓"))
    _check("menu_continue_focus", button2.has_focus())

    button2.pressed.emit()
    await get_tree().process_frame
    await get_tree().process_frame
    _check("continue_restores_active", RunState.active)
    _check("continue_restores_gold", RunState.gold == 512)
    _check("continue_restores_chapter", GameState.selected_chapter == "chapter2")
    _check("continue_restores_character", GameState.selected_character == "zhaoyun")
    _check("continue_restores_seed", GameState.run_seed == 987654)

    var map := get_tree().current_scene
    _check("continue_opens_campaign_map", map != null and map.name == "CampaignMap")
    if map != null:
        _check("continue_map_chapter", str(map.get("chapter_id")) == "chapter2")
        _check("continue_map_keeps_run", RunState.active and RunState.gold == 512)
        _check("continue_map_layer", int(map.get("current_layer")) == Progression.get_chapter_layer("chapter2"))
        map.queue_free()
    await get_tree().process_frame
    RunState.clear_save()
    _check("save_cleared_after_test", not RunState.has_save())
