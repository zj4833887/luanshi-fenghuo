extends Node

const INVENTORY_SCENE := "res://game/scenes/ui/inventory_panel.tscn"
const SHOP_SCENE := "res://game/scenes/ui/shop_panel.tscn"
const RESULT_SCENE := "res://game/scenes/ui/result_screen_v2.tscn"
const RESULT_CLASSIC_SCENE := "res://game/scenes/ui/result_screen.tscn"
const PAUSE_SCENE := "res://game/scenes/ui/pause_menu.tscn"
const SETTINGS_SCENE := "res://game/scenes/ui/settings_panel.tscn"

var _failed := 0
var _total := 0

func _ready() -> void:
    await get_tree().process_frame
    await _check_inventory()
    await _check_shop()
    await _check_pause()
    await _check_settings()
    await _check_result()
    await _check_result_classic()
    await _check_panel_hints()
    await _check_responsive()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_inventory() -> void:
    var panel := await _spawn(INVENTORY_SCENE, "InventoryPanel")
    if panel == null:
        return
    _check("inventory_root_control", panel is Control)

    var slots := panel.find_children("Slot*", "Panel", true, false)
    _check("inventory_slot_count_24", slots.size() == 24)
    var grid := panel.find_child("Grid", true, false)
    _check("inventory_grid_exists", grid is GridContainer)
    if grid is GridContainer:
        _check("inventory_grid_columns_6", (grid as GridContainer).columns == 6)

    var frame := panel.find_child("Frame", true, false) as Panel
    _check("inventory_frame_texture", _has_atlas_texture(frame))
    if slots.size() > 0:
        var first_slot := slots[0] as Panel
        _check("inventory_slot_texture", _has_atlas_texture(first_slot))
        var icon := first_slot.get_node_or_null("Icon") as TextureRect
        _check("inventory_slot_icon_texture", icon != null and icon.texture != null)
        var badge := first_slot.get_node_or_null("RarityBadge") as TextureRect
        _check("inventory_rarity_badge_texture", badge != null and badge.texture != null)

    var tooltip := panel.find_child("Tooltip", true, false) as Panel
    _check("inventory_tooltip_exists", tooltip != null)
    panel.call("_show_tooltip", 0)
    var tooltip_name := panel.find_child("TooltipName", true, false) as Label
    var tooltip_desc := panel.find_child("TooltipDesc", true, false) as Label
    var tooltip_rarity := panel.find_child("TooltipRarity", true, false) as Label
    _check("inventory_tooltip_visible", tooltip != null and tooltip.visible)
    _check("inventory_tooltip_text",
        tooltip_name != null and tooltip_name.text != ""
        and tooltip_desc != null and tooltip_desc.text != ""
        and tooltip_rarity != null and tooltip_rarity.text != "")

    var close_button := panel.find_child("CloseButton", true, false) as Button
    _check("inventory_back_text", close_button != null and close_button.text.contains("返"))
    var inventory_hint := _find_hint(panel)
    _check("inventory_control_hint", inventory_hint != null
        and inventory_hint.text.contains("确认"))
    _check("inventory_starts_closed", not panel.visible)
    var tab_event := InputEventKey.new()
    tab_event.keycode = KEY_TAB
    tab_event.physical_keycode = KEY_TAB
    tab_event.pressed = true
    panel.get_viewport().push_input(tab_event)
    await get_tree().process_frame
    _check("inventory_tab_opens", panel.visible)
    panel.get_viewport().push_input(tab_event)
    await get_tree().process_frame
    _check("inventory_tab_closes", not panel.visible)
    panel.queue_free()
    await get_tree().process_frame

func _check_shop() -> void:
    var panel := await _spawn(SHOP_SCENE, "ShopPanel")
    if panel == null:
        return
    _check("shop_root_control", panel is Control)

    var cards := panel.find_children("ShopCard*", "Panel", true, false)
    _check("shop_card_count_3", cards.size() == 3)
    var buy_buttons := panel.find_children("BuyButton", "Button", true, false)
    _check("shop_buy_buttons_3", buy_buttons.size() == 3)
    for index in cards.size():
        var card := cards[index] as Panel
        _check("shop_card%d_texture" % index, _has_atlas_texture(card))
        var icon := card.find_child("ItemIcon", true, false) as TextureRect
        _check("shop_card%d_icon" % index, icon != null and icon.texture != null)
        var price := card.find_child("PriceLabel", true, false) as Label
        _check("shop_card%d_price" % index, price != null and price.text.is_valid_int())
        var name_label := card.find_child("ItemName", true, false) as Label
        _check("shop_card%d_name" % index, name_label != null and name_label.text != "")

    var gold_label := panel.find_child("GoldLabel", true, false) as Label
    _check("shop_gold_label", gold_label != null and gold_label.text.is_valid_int())
    var shop_hint := _find_hint(panel)
    _check("shop_control_hint", shop_hint != null and shop_hint.text.contains("确认"))
    var shop_close := panel.find_child("CloseButton", true, false) as Button
    _check("shop_back_text", shop_close != null and shop_close.text.contains("返"))
    _check("shop_focus_chain", buy_buttons.size() > 0
        and (buy_buttons[0] as Button).focus_neighbor_bottom != NodePath())
    _check("shop_focus_ring", buy_buttons.size() > 0
        and (buy_buttons[0] as Button).get_theme_stylebox("focus") != null)
    var gold_before := int(panel.get("gold"))
    var catalog: Array = panel.get_script().get_script_constant_map()["CATALOG"]
    var first_price := int(catalog[0]["price"])
    var bought: bool = panel.call("purchase", 0)
    _check("shop_purchase_success", bought)
    var gold_after := int(panel.get("gold"))
    var owned: Array = panel.get("owned_item_ids")
    _check("shop_purchase_deducts_gold", gold_after == gold_before - first_price)
    _check("shop_purchase_adds_item", owned.size() == 1)
    var too_expensive: bool = panel.call("purchase", 2)
    _check("shop_purchase_blocks_broke", not too_expensive and int(panel.get("gold")) == gold_after)
    panel.queue_free()
    await get_tree().process_frame

func _check_pause() -> void:
    var panel := await _spawn(PAUSE_SCENE, "PauseMenu")
    if panel == null:
        return
    _check("pause_canvas_layer", panel is CanvasLayer)
    var frame := panel.find_child("PauseFrame", true, false) as Panel
    var box := panel.find_child("PauseBox", true, false) as VBoxContainer
    _check("pause_frame", frame != null)
    _check("pause_frame_texture", _has_atlas_texture(frame))
    if frame == null or box == null:
        panel.queue_free()
        return
    var buttons := box.find_children("*", "Button", true, false)
    _check("pause_button_count_5", buttons.size() == 5)
    var all_focusable := true
    for button in buttons:
        if (button as Button).focus_mode != Control.FOCUS_ALL:
            all_focusable = false
    _check("pause_buttons_focusable", all_focusable)
    var resume := panel.find_child("ResumeButton", true, false) as Button
    _check("pause_focus_chain", resume != null
        and resume.focus_neighbor_bottom != NodePath())
    _check("pause_focus_ring", resume != null
        and resume.get_theme_stylebox("focus") != null)
    var hint := _find_hint(panel)
    _check("pause_control_hint", hint != null and hint.text.contains("确认"))
    panel.queue_free()
    await get_tree().process_frame

func _check_settings() -> void:
    var panel := await _spawn(SETTINGS_SCENE, "SettingsPanel")
    if panel == null:
        return
    panel.call("open")
    await get_tree().process_frame
    var sliders := panel.find_children("Slider_*", "HSlider", true, false)
    var toggles := panel.find_children("Check_*", "CheckButton", true, false)
    # Assert the options that must exist rather than a hard-coded count, so adding
    # a setting does not break this test. The specific rows are checked by name.
    _check("settings_has_sliders", sliders.size() >= 3)
    _check("settings_has_toggles", toggles.size() >= 2)
    _check("settings_has_volume_rows",
        panel.find_child("Slider_Master", true, false) != null
        and panel.find_child("Slider_Music", true, false) != null
        and panel.find_child("Slider_SFX", true, false) != null)
    _check("settings_has_display_options",
        panel.find_child("Option_Resolution", true, false) != null
        and panel.find_child("Option_Quality", true, false) != null
        and panel.find_child("Option_FrameCap", true, false) != null)
    _check("settings_has_rebind_entry",
        panel.find_child("RebindButton", true, false) != null)
    var hint := _find_hint(panel)
    _check("settings_control_hint", hint != null and hint.text.contains("确认"))
    var master := panel.get("_master_slider") as HSlider
    _check("settings_focus_chain", master != null
        and master.focus_neighbor_bottom != NodePath())
    _check("settings_serif_theme", panel.theme != null
        and panel.theme.default_font is SystemFont)
    var back := panel.find_child("BackButton", true, false) as Button
    _check("settings_back_text", back != null and back.text.contains("返"))
    panel.call("close")
    panel.queue_free()
    await get_tree().process_frame

func _check_result() -> void:
    var panel := await _spawn(RESULT_SCENE, "ResultScreenV2")
    if panel == null:
        return
    _check("result_root_control", panel is Control)

    var again := panel.find_child("AgainButton", true, false) as Button
    var map_button := panel.find_child("MapButton", true, false) as Button
    _check("result_again_button", again != null and again.text != "")
    _check("result_map_button", map_button != null and map_button.text != "")
    var buttons := panel.find_children("*", "Button", true, false)
    _check("result_button_count_2", buttons.size() == 2)

    var frame := panel.find_child("Frame", true, false) as Panel
    _check("result_frame_texture", _has_atlas_texture(frame))
    var reward_panel := panel.find_child("RewardPanel", true, false) as Panel
    _check("result_reward_panel_texture", _has_atlas_texture(reward_panel))

    var title := panel.find_child("TitleLabel", true, false) as Label
    var kill_label := panel.find_child("KillLabel", true, false) as Label
    var gold_label := panel.find_child("GoldLabel", true, false) as Label
    var damage_label := panel.find_child("DamageLabel", true, false) as Label
    var time_label := panel.find_child("TimeLabel", true, false) as Label
    var reward_list := panel.find_child("RewardList", true, false) as HBoxContainer
    _check("result_title_default", title != null and title.text == "胜利")
    _check("result_kill_label", kill_label != null and kill_label.text == "12")
    _check("result_gold_label", gold_label != null and gold_label.text == "340")
    _check("result_damage_label", damage_label != null and damage_label.text == "860")
    _check("result_time_label", time_label != null and time_label.text == "05:07")
    _check("result_reward_rows_4", reward_list != null and reward_list.get_child_count() == 4)
    if reward_list != null and reward_list.get_child_count() > 0:
        var reward_card := reward_list.get_child(0) as Panel
        var reward_icon := reward_card.find_child("ItemIcon", true, false) as TextureRect
        _check("result_reward_icon", reward_icon != null and reward_icon.texture != null)

    var health_style := frame.get_theme_stylebox("panel") if frame != null else null
    _check("result_skin_stylebox", health_style is StyleBoxTexture and (health_style as StyleBoxTexture).texture != null)

    panel.call("show_result", false, 3, 120, [
        {"id": "W05", "name": "神农鼎", "element": "木", "rarity": "红"},
    ], 77, 125.0)
    _check("result_defeat_title", title != null and title.text == "失败")
    _check("result_defeat_kills", kill_label != null and kill_label.text == "3")
    _check("result_defeat_gold", gold_label != null and gold_label.text == "120")
    _check("result_defeat_damage", damage_label != null and damage_label.text == "77")
    _check("result_defeat_time", time_label != null and time_label.text == "02:05")
    _check("result_defeat_rewards", reward_list != null and reward_list.get_child_count() == 1)
    _check("result_buttons_still_2", panel.find_children("*", "Button", true, false).size() == 2)
    var result_hint := _find_hint(panel)
    _check("result_control_hint", result_hint != null and result_hint.text.contains("确认"))
    _check("result_focus_chain", again != null
        and again.focus_neighbor_right != NodePath())
    _check("result_focus_ring", again != null
        and again.get_theme_stylebox("focus") != null)
    panel.queue_free()
    await get_tree().process_frame

func _check_result_classic() -> void:
    var panel := await _spawn(RESULT_CLASSIC_SCENE, "ResultScreen")
    if panel == null:
        return
    _check("result_classic_canvas_layer", panel is CanvasLayer)

    var title := panel.find_child("TitleLabel", true, false) as Label
    var detail := panel.find_child("DetailLabel", true, false) as Label
    var restart := panel.find_child("RestartButton", true, false) as Button
    var map_button := panel.find_child("MapButton", true, false) as Button
    var stats_grid := panel.find_child("StatsGrid", true, false) as GridContainer
    _check("result_classic_title", title != null)
    _check("result_classic_detail", detail != null)
    _check("result_classic_restart_button", restart != null and restart.text != "")
    _check("result_classic_map_button", map_button != null and map_button.text != "")
    _check("result_classic_stats_grid", stats_grid != null
        and stats_grid.get_child_count() == 4)

    var restarted := [false]
    var mapped := [false]
    panel.connect("restart_requested", func(): restarted[0] = true)
    panel.connect("map_requested", func(): mapped[0] = true)

    panel.call("show_result", true, "击杀 3 | 金币 20", {
        "damage_taken": 77,
        "duration_seconds": 65.0,
    })
    _check("result_classic_victory_visible", panel.visible)
    _check("result_classic_victory_title", title != null and title.text.contains("胜利"))
    _check("result_classic_victory_detail", detail != null and detail.text == "击杀 3 | 金币 20")
    _check("result_classic_buttons_visible", restart.visible and map_button.visible)
    var kill_value := panel.find_child("KillLabel", true, false) as Label
    var gold_value := panel.find_child("GoldLabel", true, false) as Label
    var damage_value := panel.find_child("DamageLabel", true, false) as Label
    var time_value := panel.find_child("TimeLabel", true, false) as Label
    _check("result_classic_kills", kill_value != null and kill_value.text == "3")
    _check("result_classic_gold", gold_value != null and gold_value.text == "20")
    _check("result_classic_damage", damage_value != null and damage_value.text == "77")
    _check("result_classic_time", time_value != null and time_value.text == "01:05")
    var classic_hint := _find_hint(panel)
    _check("result_classic_hint", classic_hint != null
        and classic_hint.text.contains("确认"))

    restart.pressed.emit()
    await get_tree().process_frame
    _check("result_classic_restart_signal", restarted[0])
    map_button.pressed.emit()
    await get_tree().process_frame
    _check("result_classic_map_signal", mapped[0])

    panel.call("show_result", false)
    _check("result_classic_defeat_title", title != null and title.text.contains("失败"))
    _check("result_classic_default_detail", detail != null and detail.text != "")

    panel.call("show_connection_status", "连接中断", "正在自动重连房主…")
    _check("result_classic_connection_hides_buttons", not restart.visible and not map_button.visible)
    panel.queue_free()
    await get_tree().process_frame

func _check_panel_hints() -> void:
    for entry in [
        [PAUSE_SCENE, "PauseFrame", "pause"],
        [SETTINGS_SCENE, "Frame", "settings"],
        [INVENTORY_SCENE, "Frame", "inventory"],
        [SHOP_SCENE, "Frame", "shop"],
        [RESULT_SCENE, "Frame", "result_v2"],
        [RESULT_CLASSIC_SCENE, "ResultFrame", "result_classic"],
    ]:
        var panel := await _spawn(str(entry[0]), "HintPanel_" + str(entry[2]))
        if panel == null:
            continue
        var hint := _find_hint(panel)
        _check("hint_%s" % str(entry[2]), hint != null
            and hint.text.contains("确认") and hint.text.contains("返回"))
        panel.queue_free()
        await get_tree().process_frame

func _check_responsive() -> void:
    var cases := [
        [PAUSE_SCENE, "PauseFrame", "pause"],
        [SETTINGS_SCENE, "Frame", "settings"],
        [INVENTORY_SCENE, "Frame", "inventory"],
        [SHOP_SCENE, "Frame", "shop"],
        [RESULT_SCENE, "Frame", "result_v2"],
        [RESULT_CLASSIC_SCENE, "ResultFrame", "result_classic"],
    ]
    for viewport_size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
        for entry in cases:
            await _check_fit(
                viewport_size, str(entry[0]), str(entry[1]),
                "%s_%dx%d" % [str(entry[2]), viewport_size.x, viewport_size.y]
            )

func _check_fit(viewport_size: Vector2i, scene_path: String, frame_name: String, label: String) -> void:
    var viewport := SubViewport.new()
    viewport.size = viewport_size
    viewport.disable_3d = true
    add_child(viewport)
    var packed := load(scene_path) as PackedScene
    if packed == null:
        _check(label + "_scene", false)
        viewport.queue_free()
        return
    var instance := packed.instantiate()
    viewport.add_child(instance)
    if instance is CanvasItem:
        (instance as CanvasItem).visible = true
    await get_tree().process_frame
    await get_tree().process_frame
    await get_tree().process_frame
    var frame := instance.find_child(frame_name, true, false) as Control
    var ok := false
    if frame != null:
        var transform := frame.get_global_transform()
        var visual := Rect2(transform.origin, frame.size * frame.scale)
        ok = visual.position.x >= -1.0 and visual.position.y >= -1.0 \
            and visual.end.x <= float(viewport_size.x) + 1.0 \
            and visual.end.y <= float(viewport_size.y) + 1.0
    _check("fits_" + label, ok)
    viewport.queue_free()
    await get_tree().process_frame

func _find_hint(panel: Node) -> Label:
    var hint := panel.find_child("ControlHint", true, false) as Label
    if hint == null:
        hint = panel.find_child("HintLabel", true, false) as Label
    return hint

func _spawn(path: String, expected_name: String) -> Node:
    _check(expected_name + "_scene_exists", ResourceLoader.exists(path))
    var packed := load(path) as PackedScene
    _check(expected_name + "_scene_loads", packed != null)
    if packed == null:
        return null
    var instance := packed.instantiate()
    _check(expected_name + "_root_present", instance != null)
    if instance == null:
        return null
    add_child(instance)
    await get_tree().process_frame
    _check(expected_name + "_in_tree", instance.is_inside_tree())
    return instance

func _has_atlas_texture(panel: Panel) -> bool:
    if panel == null:
        return false
    var style := panel.get_theme_stylebox("panel")
    return style is StyleBoxTexture and (style as StyleBoxTexture).texture != null

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
