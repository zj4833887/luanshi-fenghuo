extends Node

## Guards the accessibility baseline: UI scale presets, settings persistence,
## gamepad focus chains on every menu screen, and event subtitles (boss phase,
## downed, revive) with their on/off toggle.

const MAIN_MENU := preload("res://game/scenes/menus/main_menu.tscn")
const DIFFICULTY_SELECT := preload("res://game/scenes/menus/difficulty_select.tscn")
const CHARACTER_SELECT := preload("res://game/scenes/menus/character_select.tscn")
const CHAPTER_SELECT := preload("res://game/scenes/menus/chapter_select.tscn")
const CAMPAIGN_MAP := preload("res://game/scenes/menus/campaign_map.tscn")
const SETTINGS_PANEL := preload("res://game/scenes/ui/settings_panel.tscn")
const PAUSE_MENU := preload("res://game/scenes/ui/pause_menu.tscn")
const RESULT_V2 := preload("res://game/scenes/ui/result_screen_v2.tscn")
const CODEX_SCREEN := preload("res://game/scenes/menus/codex_screen.tscn")
const HUD_SCRIPT := preload("res://game/scripts/game_hud.gd")
const Localization := preload("res://game/scripts/meta/localization.gd")

class FakePlayer extends Node:
    var is_downed: bool = false
    var downed_time_left: float = 30.0
    var revive_progress: float = 0.0
    var character_id: String = "guanyu"
    var character_name: String = "关羽"
    var rage: int = 0
    var _item_runtime: Variant = null

class FakeBoss extends Node:
    signal boss_phase_changed(phase: int)
    var boss_id: String = "lvbu"
    var boss_name: String = "吕布"
    var maximum_health: float = 1000.0
    var current_health: float = 1000.0
    var _config: Dictionary = {"title": "飞将"}

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
    await get_tree().process_frame
    var original_language: String = str(GameSettings.language)
    var original_ui_scale: int = int(GameSettings.ui_scale_index)
    var original_subtitles: bool = bool(GameSettings.subtitles_enabled)
    var original_difficulty: int = Progression.unlocked_difficulty
    var original_chapters: Array = Progression.unlocked_chapters.duplicate()

    await _test_ui_scale()
    await _test_settings_controls()
    await _test_persistence()

    Progression.unlocked_difficulty = 1
    Progression.unlocked_chapters.assign(["chapter1"])
    await get_tree().process_frame
    await _test_focus_screens()
    await _test_subtitles()

    GameSettings.set_language(original_language)
    GameSettings.set_ui_scale_index(original_ui_scale)
    GameSettings.set_subtitles_enabled(original_subtitles)
    Progression.unlocked_difficulty = original_difficulty
    Progression.unlocked_chapters.assign(original_chapters)
    await get_tree().process_frame
    print("RESULT total=%d failed=%d" % [_passed + _failed, _failed])
    get_tree().quit(1 if _failed > 0 else 0)


func _check(label: String, condition: bool) -> void:
    if condition:
        _passed += 1
        print("PASS %s" % label)
    else:
        _failed += 1
        print("FAIL %s" % label)


func _test_ui_scale() -> void:
    _check("ui_scale_presets_three", GameSettings.UI_SCALES.size() == 3)
    _check("ui_scale_values",
        is_equal_approx(float(GameSettings.UI_SCALES[0]), 1.0)
        and is_equal_approx(float(GameSettings.UI_SCALES[1]), 1.25)
        and is_equal_approx(float(GameSettings.UI_SCALES[2]), 1.5))
    _check("ui_scale_labels_match",
        GameSettings.UI_SCALE_LABELS.size() == GameSettings.UI_SCALES.size())

    GameSettings.set_ui_scale_index(0)
    _check("ui_scale_100_applies",
        is_equal_approx(get_tree().root.content_scale_factor, 1.0))
    GameSettings.set_ui_scale_index(1)
    _check("ui_scale_125_applies",
        is_equal_approx(get_tree().root.content_scale_factor, 1.25))
    GameSettings.set_ui_scale_index(2)
    _check("ui_scale_150_applies",
        is_equal_approx(get_tree().root.content_scale_factor, 1.5))
    GameSettings.set_ui_scale_index(99)
    _check("ui_scale_clamped",
        int(GameSettings.ui_scale_index) == GameSettings.UI_SCALES.size() - 1)
    GameSettings.set_ui_scale_index(0)


func _test_settings_controls() -> void:
    var panel := SETTINGS_PANEL.instantiate()
    add_child(panel)
    await get_tree().process_frame
    panel.call("open")
    await get_tree().process_frame
    var option := panel.find_child("Option_UIScale", true, false) as OptionButton
    var toggle := panel.find_child("Check_Subtitles", true, false) as CheckButton
    _check("settings_ui_scale_option", option != null)
    _check("settings_ui_scale_option_items", option != null and option.item_count == 3)
    _check("settings_subtitles_toggle", toggle != null)
    if option != null:
        option.select(1)
        option.item_selected.emit(1)
        await get_tree().process_frame
        _check("settings_ui_scale_option_applies",
            int(GameSettings.ui_scale_index) == 1
            and is_equal_approx(get_tree().root.content_scale_factor, 1.25))
        option.select(0)
        option.item_selected.emit(0)
        await get_tree().process_frame
    if toggle != null:
        toggle.button_pressed = false
        await get_tree().process_frame
        _check("settings_subtitles_toggle_off", not GameSettings.subtitles_enabled)
        toggle.button_pressed = true
        await get_tree().process_frame
        _check("settings_subtitles_toggle_on", GameSettings.subtitles_enabled)
    panel.call("close")
    panel.queue_free()
    await get_tree().process_frame


func _test_persistence() -> void:
    GameSettings.set_ui_scale_index(2)
    GameSettings.set_subtitles_enabled(false)
    var config := ConfigFile.new()
    var loaded := config.load(GameSettings.SAVE_PATH) == OK
    _check("settings_file_written", loaded)
    _check("settings_version_v4",
        loaded and int(config.get_value("meta", "version", 0)) == 4)
    _check("ui_scale_persisted_to_file",
        loaded and int(config.get_value("access", "ui_scale_index", -1)) == 2)
    _check("subtitles_persisted_to_file",
        loaded and bool(config.get_value("access", "subtitles", true)) == false)

    GameSettings.set("ui_scale_index", 0)
    GameSettings.set("subtitles_enabled", true)
    GameSettings.call("load_settings")
    _check("ui_scale_round_trip", int(GameSettings.ui_scale_index) == 2)
    _check("subtitles_round_trip", not GameSettings.subtitles_enabled)
    GameSettings.set_ui_scale_index(0)
    GameSettings.set_subtitles_enabled(true)


func _test_focus_screens() -> void:
    await _probe_scene("main_menu", MAIN_MENU, Callable(), Callable())
    await _probe_scene("difficulty", DIFFICULTY_SELECT, Callable(), Callable())
    await _probe_scene("character_select", CHARACTER_SELECT, Callable(), Callable())
    await _probe_scene("chapter_select", CHAPTER_SELECT, Callable(), Callable())
    await _probe_scene("campaign_map", CAMPAIGN_MAP, Callable(), Callable())
    await _probe_scene("settings", SETTINGS_PANEL, Callable(), Callable())
    await _probe_scene("pause", PAUSE_MENU, Callable(),
        func(screen: Node) -> void:
            screen.visible = true
            var resume := screen.get_node_or_null(
                "CenterContainer/PauseBox/ResumeButton"
            ) as Button
            if resume != null:
                resume.grab_focus()
    )
    await _probe_scene("result_v2", RESULT_V2, Callable(),
        func(screen: Node) -> void:
            screen.call("show_result", true, 1, 2, [], 3, 4.0)
    )
    await _probe_scene("codex", CODEX_SCREEN, Callable(), Callable())


func _probe_scene(
    label: String,
    packed: PackedScene,
    configure: Callable,
    after_add: Callable
) -> void:
    var screen := packed.instantiate()
    if label == "campaign_map":
        screen.set("chapter_id", "chapter1")
    if label == "result_v2":
        screen.set("auto_demo", false)
    if label == "settings":
        screen.visible = true
    if configure.is_valid():
        configure.call(screen)
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    if label == "settings":
        screen.call("open")
    if after_add.is_valid():
        after_add.call(screen)
    await get_tree().process_frame
    await get_tree().process_frame

    var focusables: Array[Control] = []
    _collect_focusables(screen, focusables)
    _check("%s_focusables" % label, focusables.size() >= 1)
    var owner := get_viewport().gui_get_focus_owner() as Control
    if label == "settings" and owner == null:
        var master := screen.find_child("Slider_Master", true, false) as Control
        if master != null:
            master.grab_focus()
            await get_tree().process_frame
            owner = get_viewport().gui_get_focus_owner() as Control
    _check("%s_initial_focus" % label, owner != null and _is_within(owner, screen))
    if owner == null and not focusables.is_empty():
        owner = focusables[0]
    if owner != null:
        var ring_ok := true
        if owner is BaseButton:
            ring_ok = owner.get_theme_stylebox("focus") != null
        _check("%s_focus_ring" % label, ring_ok)
        var visited := _walk_focus_graph(owner)
        _check("%s_focus_chain_complete" % label,
            visited.size() >= focusables.size()
            and (focusables.size() < 2 or visited.size() >= 2))
        if visited.size() < focusables.size():
            print("FOCUS DEBUG %s reachable=%d total=%d" % [
                label, visited.size(), focusables.size()
            ])

    screen.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame


func _collect_focusables(node: Node, result: Array[Control]) -> void:
    if node is Control:
        var control := node as Control
        if control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
            if control is BaseButton and (control as BaseButton).disabled:
                pass
            else:
                result.append(control)
    for child in node.get_children():
        _collect_focusables(child, result)


func _walk_focus_graph(start: Control) -> Dictionary:
    var visited: Dictionary = {}
    var queue: Array[Control] = [start]
    while not queue.is_empty():
        var current: Control = queue.pop_front()
        if visited.has(current):
            continue
        visited[current] = true
        for path in [
            current.focus_neighbor_left,
            current.focus_neighbor_right,
            current.focus_neighbor_top,
            current.focus_neighbor_bottom,
            current.focus_next,
            current.focus_previous,
        ]:
            if path == NodePath():
                continue
            var next := current.get_node_or_null(path) as Control
            if next != null and not visited.has(next) \
                    and next.is_visible_in_tree() \
                    and next.focus_mode != Control.FOCUS_NONE:
                if next is BaseButton and (next as BaseButton).disabled:
                    continue
                queue.append(next)
    return visited


func _is_within(node: Node, root: Node) -> bool:
    if node == root:
        return true
    return node != null and root.is_ancestor_of(node)


func _test_subtitles() -> void:
    GameSettings.set_language("zh")
    GameSettings.set_subtitles_enabled(true)
    var hud := CanvasLayer.new()
    hud.name = "AccessibilityHud"
    hud.set_script(HUD_SCRIPT)
    add_child(hud)
    await get_tree().process_frame
    await get_tree().process_frame
    var panel := hud.get("subtitle_panel") as Panel
    var label := hud.get("subtitle_label") as Label
    _check("hud_subtitle_nodes", panel != null and label != null)
    if panel == null or label == null:
        hud.queue_free()
        return

    hud.call("show_subtitle", "测试字幕", 1.0)
    _check("subtitle_shown", panel.visible and label.text == "测试字幕")
    hud.call("_tick_subtitle", 2.0)
    _check("subtitle_auto_hides", not panel.visible)

    GameSettings.set_subtitles_enabled(false)
    hud.call("show_subtitle", "不应显示", 1.0)
    _check("subtitles_off_blocks_show", not panel.visible)
    GameSettings.set_subtitles_enabled(true)

    var player := FakePlayer.new()
    add_child(player)
    hud.set("player", player)
    player.set("is_downed", true)
    hud.call("_on_player_downed_state_changed", true, 30.0, 0.0, player)
    await get_tree().process_frame
    _check("subtitle_downed_solo",
        panel.visible and label.text == Localization.t("hud.subtitle_downed_solo"))
    hud.call("_on_player_revived", 300, player)
    _check("subtitle_revived",
        panel.visible and label.text == Localization.t("hud.subtitle_revived"))

    var boss := FakeBoss.new()
    add_child(boss)
    hud.call("show_boss_bar", boss)
    boss.boss_phase_changed.emit(2)
    await get_tree().process_frame
    var expected_zh := "%s  ·  %s" % [
        Localization.t("boss.lvbu.name"),
        Localization.t("hud.subtitle_boss_phase"),
    ]
    _check("subtitle_boss_phase_zh",
        panel.visible and label.text == expected_zh)

    GameSettings.set_language("en")
    boss.boss_phase_changed.emit(2)
    await get_tree().process_frame
    var expected_en := "%s  ·  %s" % [
        Localization.t("boss.lvbu.name"),
        Localization.t("hud.subtitle_boss_phase"),
    ]
    _check("subtitle_boss_phase_en",
        panel.visible and label.text == expected_en)
    _check("subtitle_boss_phase_english_text",
        label.text.contains("Lü Bu") and label.text.contains("enters phase two!"))

    GameSettings.set_subtitles_enabled(false)
    boss.boss_phase_changed.emit(2)
    await get_tree().process_frame
    _check("subtitles_off_hides_on_event", not panel.visible)

    GameSettings.set_subtitles_enabled(true)
    GameSettings.set_language("zh")
    hud.queue_free()
    player.queue_free()
    boss.queue_free()
    await get_tree().process_frame
