extends Node

const BATTLE_SCENE := preload("res://game/scenes/environment/test_plain.tscn")
const SETTINGS_SCENE := preload("res://game/scenes/ui/settings_panel.tscn")
const SHOP_SCENE := preload("res://game/scenes/ui/shop_panel.tscn")
const SHOP_PROP := preload("res://game/scenes/objects/shop.tscn")
const PropDirector := preload("res://game/scripts/combat/prop_director.gd")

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
    await _test_settings()
    await _test_battle_panels()
    await _test_shop_prop()

func _test_settings() -> void:
    var panel := SETTINGS_SCENE.instantiate()
    add_child(panel)
    await get_tree().process_frame
    _check("settings_builds", panel.get_node_or_null("Center/Frame/Margin/Body/Rows") != null)
    _check("settings_hidden_by_default", not panel.visible)
    panel.open()
    _check("settings_opens", panel.visible)
    var master: HSlider = panel.get_node_or_null(
        "Center/Frame/Margin/Body/Rows/Row_Master/Slider_Master"
    )
    _check("settings_has_master", master != null)
    if master != null:
        master.value = 0.4
        _check("settings_applies_volume", absf(GameSettings.master_volume - 0.4) < 0.01)
    panel.close()
    _check("settings_closes", not panel.visible)
    GameSettings.set_master(0.85)
    panel.queue_free()
    await get_tree().process_frame

func _test_battle_panels() -> void:
    var battle := BATTLE_SCENE.instantiate()
    add_child(battle)
    await get_tree().process_frame
    await get_tree().process_frame
    _check("battle_inventory_panel", battle.get_node_or_null("HUD/InventoryPanel") != null)
    var inventory := battle.get_node_or_null("HUD/InventoryPanel")
    if inventory != null:
        _check("inventory_bound_to_player", inventory.player == battle.player)
        inventory.open()
        _check("inventory_opens", inventory.visible)
        _check("inventory_pauses_world", get_tree().paused)
        inventory.close()
        _check("inventory_closes", not inventory.visible)
        _check("inventory_resumes_world", not get_tree().paused)
    var pause := battle.get_node_or_null("PauseMenu")
    _check("pause_menu_present", pause != null)
    if pause != null:
        _check("pause_has_inventory", pause.get_node_or_null("CenterContainer/PauseBox/InventoryButton") != null)
        _check("pause_has_settings", pause.get_node_or_null("CenterContainer/PauseBox/SettingsButton") != null)
        _check("pause_has_abandon", pause.get_node_or_null("CenterContainer/PauseBox/AbandonButton") != null)
        if inventory != null:
            inventory.open()
            _check("pause_ignores_escape_with_inventory", bool(pause.call("_modal_panel_open")))
            inventory.close()
        var shop_panel := SHOP_SCENE.instantiate()
        battle.add_child(shop_panel)
        await get_tree().process_frame
        shop_panel.open()
        _check("pause_ignores_escape_with_shop", bool(pause.call("_modal_panel_open")))
        shop_panel.close()
        shop_panel.queue_free()
    battle.queue_free()
    await get_tree().process_frame

func _test_shop_prop() -> void:
    _check("shop_scene_loads", SHOP_PROP != null)
    _check("shop_in_prop_table", PropDirector.PROP_SCENES.has("shop"))
    var shop := PropDirector.instantiate_prop("shop")
    _check("shop_instantiates", shop != null)
    if shop != null:
        add_child(shop)
        await get_tree().process_frame
        _check("shop_has_collision", shop.get_node_or_null("CollisionShape2D") != null)
        _check("shop_has_label", shop.get_node_or_null("Label") != null)
        # 军需铺以前挂的是 assets/ui/icon/icon_tent.png（米色三角占位图），
        # 进关卡像个白三角。现在必须是程序化摊位，占位贴图保持隐藏。
        _check("shop_has_stall_art", shop.get_node_or_null("Stall") != null)
        var placeholder := shop.get_node_or_null("Visual") as Sprite2D
        _check("shop_placeholder_hidden", placeholder != null and not placeholder.visible)
        shop.queue_free()
    var panel := SHOP_SCENE.instantiate()
    add_child(panel)
    await get_tree().process_frame
    _check("shop_panel_has_close", panel.get_node_or_null("Center/Frame/Margin/Body/CloseButton") != null)
    panel.open()
    _check("shop_panel_opens", panel.visible)
    panel.close()
    _check("shop_panel_closes", not panel.visible)
    panel.queue_free()
    await get_tree().process_frame

func _dump(node: Node, depth: int) -> void:
    print("%s%s (%s)" % ["  ".repeat(depth), node.name, node.get_class()])
    for child in node.get_children():
        _dump(child, depth + 1)
