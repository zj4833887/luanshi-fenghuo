extends Node

const CHAPTER_SELECT := preload("res://game/scenes/menus/chapter_select.tscn")
const DIFFICULTY_SELECT := preload("res://game/scenes/menus/difficulty_select.tscn")
const CHARACTER_SELECT := preload("res://game/scenes/menus/character_select.tscn")
const CAMPAIGN_MAP := preload("res://game/scenes/menus/campaign_map.tscn")
const PAUSE_MENU := preload("res://game/scenes/ui/pause_menu.tscn")
const RESULT_V2 := preload("res://game/scenes/ui/result_screen_v2.tscn")
const RESULT_CLASSIC := preload("res://game/scenes/ui/result_screen.tscn")
const Localization := preload("res://game/scripts/meta/localization.gd")
const DataStrings := preload("res://game/scripts/meta/localization_data.gd")
const CODEX_SCREEN := preload("res://game/scenes/menus/codex_screen.tscn")
const INVENTORY_PANEL := preload("res://game/scenes/ui/inventory_panel.tscn")
const SHOP_PANEL := preload("res://game/scenes/ui/shop_panel.tscn")
const DIALOGUE_BOX := preload("res://game/scenes/story/dialogue_box.tscn")

var _checks: Array[String] = []
var _failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    var original_language: String = str(GameSettings.language)
    var original_difficulty: int = Progression.unlocked_difficulty
    var original_chapters: Array = Progression.unlocked_chapters.duplicate()
    Progression.unlocked_chapters.assign(["chapter1", "chapter2"])
    Progression.unlocked_difficulty = 1
    GameSettings.set_language("en")
    await get_tree().process_frame

    await _check_chapter_select()
    await _check_difficulty_select()
    await _check_character_select()
    await _check_campaign_map()
    await _check_pause_menu()
    await _check_result_v2()
    await _check_result_classic()
    _check_data_tables()
    await _check_codex_en()
    await _check_inventory_en()
    await _check_shop_en()
    await _check_dialogue_en()
    await _check_map_level_names()
    await _check_zh_data_spots()

    GameSettings.set_language(original_language)
    Progression.unlocked_difficulty = original_difficulty
    Progression.unlocked_chapters.assign(original_chapters)
    await get_tree().process_frame
    _finish()

func _check_chapter_select() -> void:
    var screen := CHAPTER_SELECT.instantiate()
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    await get_tree().process_frame
    var title := screen.get_node_or_null("Title") as Label
    var subtitle := screen.get_node_or_null("Subtitle") as Label
    var back := screen.get_node_or_null("BackButton") as Button
    var status := screen.get_node_or_null("StatusLabel") as Label
    var preview_text := screen.get_node_or_null("PreviewText") as Label
    var buttons := _find_buttons(screen.get_node_or_null("OptionsBox"))
    _check("chapter_title_en", title != null and title.text == "Select Chapter")
    _check("chapter_subtitle_en", subtitle != null and subtitle.text.contains("Choose Your Path"))
    _check("chapter_back_en", back != null and back.text == "Back to Heroes")
    _check("chapter_status_en", status != null and status.text == "Select a chapter to enter the campaign map")
    _check("chapter_button_en", not buttons.is_empty() and buttons[0].text.contains("Yellow Turban Rebellion"))
    _check("chapter_preview_en", preview_text != null and preview_text.text.contains("Yellow Turbans")
        and preview_text.text.contains("Stages:"))
    await _free_scene(screen)

func _check_difficulty_select() -> void:
    var screen := DIFFICULTY_SELECT.instantiate()
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    await get_tree().process_frame
    var back := screen.get_node_or_null("BackButton") as Button
    var options := screen.get_node_or_null("OptionsBox")
    var buttons := _find_buttons(options)
    _check("difficulty_back_en", back != null and back.text == "Back to Main Menu")
    _check("difficulty_easy_name", _labels_contain(options, "Easy"))
    _check("difficulty_easy_desc", _labels_contain(options, "Lower enemy damage"))
    _check("difficulty_stats_en", _labels_contain(options, "Enemy HP"))
    _check("difficulty_enter_en", not buttons.is_empty() and buttons[0].text == "Enter Battle")
    await _free_scene(screen)

func _check_character_select() -> void:
    var screen := CHARACTER_SELECT.instantiate()
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    await get_tree().process_frame
    var back := screen.get_node_or_null("BackButton") as Button
    _check("character_back_en", back != null and back.text == "Back to Difficulty")
    _check("character_card_name_en", _labels_contain(screen, "Guan Yu"))
    _check("character_card_role_en", _labels_contain(screen, "Heavy Melee"))
    _check("character_element_en", _labels_contain(screen, "Element · Fire"))
    _check("character_stats_en", _labels_contain(screen, "Health")
        and _labels_contain(screen, "Mobility"))
    _check("character_skill_en", _labels_contain(screen, "[L] Green Dragon Slash"))
    _check("character_controls_en", _labels_contain(screen, "U Ultimate"))
    await _free_scene(screen)

func _check_campaign_map() -> void:
    var screen := CAMPAIGN_MAP.instantiate()
    screen.set("chapter_id", "chapter1")
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    await get_tree().process_frame
    var title := screen.get_node_or_null("Title") as Label
    var subtitle := screen.get_node_or_null("Subtitle") as Label
    var back := screen.get_node_or_null("BackButton") as Button
    var options := screen.get_node_or_null("OptionsBox")
    var cards := _find_level_cards(options)
    _check("map_title_en", title != null and title.text == "Campaign Map")
    _check("map_subtitle_en", subtitle != null and subtitle.text.contains("CAMPAIGN MAP"))
    _check("map_back_en", back != null and back.text == "Back to Chapters")
    _check("map_card_en", not cards.is_empty() and cards[0].text.contains("Difficulty"))
    if not cards.is_empty():
        cards[0].focus_entered.emit()
        await get_tree().process_frame
        var preview_text := screen.get_node_or_null("PreviewText") as Label
        _check("map_preview_en", preview_text != null and preview_text.text.contains("Type:")
            and preview_text.text.contains("Controls: WASD"))
    await _free_scene(screen)

func _check_pause_menu() -> void:
    var screen := PAUSE_MENU.instantiate()
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    await get_tree().process_frame
    var title := screen.get_node_or_null("CenterContainer/PauseBox/Title") as Label
    var resume := screen.get_node_or_null("CenterContainer/PauseBox/ResumeButton") as Button
    var inventory := screen.get_node_or_null("CenterContainer/PauseBox/InventoryButton") as Button
    var abandon := screen.get_node_or_null("CenterContainer/PauseBox/AbandonButton") as Button
    _check("pause_title_en", title != null and title.text == "PAUSED")
    _check("pause_resume_en", resume != null and resume.text == "Resume")
    _check("pause_inventory_en", inventory != null and inventory.text == "Inventory")
    _check("pause_abandon_en", abandon != null and abandon.text == "Abandon Run")
    GameSettings.set_language("zh")
    await get_tree().process_frame
    _check("pause_live_zh", resume != null and resume.text == "继续游戏")
    GameSettings.set_language("en")
    await get_tree().process_frame
    _check("pause_live_en", resume != null and resume.text == "Resume")
    await _free_scene(screen)

func _check_result_v2() -> void:
    var screen := RESULT_V2.instantiate()
    screen.set("auto_demo", false)
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    screen.call("show_result", true, 12, 340, [], 77, 61.0)
    await get_tree().process_frame
    var title := screen.find_child("TitleLabel", true, false) as Label
    var subtitle := screen.find_child("SubtitleLabel", true, false) as Label
    var again := screen.find_child("AgainButton", true, false) as Button
    var map_button := screen.find_child("MapButton", true, false) as Button
    var reward_title := screen.find_child("RewardTitle", true, false) as Label
    var empty := screen.find_child("RewardEmpty", true, false) as Label
    _check("result_v2_victory_en", title != null and title.text == "Victory")
    _check("result_v2_subtitle_en", subtitle != null and subtitle.text == "VICTORY · Battle Report")
    _check("result_v2_rewards_en", reward_title != null and reward_title.text == "SPOILS"
        and empty != null and empty.text == "No spoils earned this battle")
    _check("result_v2_stats_en", _labels_contain(screen, "Kills")
        and _labels_contain(screen, "Damage Taken"))
    _check("result_v2_buttons_en", again != null and again.text == "Retry"
        and map_button != null and map_button.text == "Back to Map")
    await _free_scene(screen)

func _check_result_classic() -> void:
    var screen := RESULT_CLASSIC.instantiate()
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    screen.call("show_result", true, "", {
        "kills": 3, "gold": 20, "damage_taken": 77, "duration_seconds": 65.0
    })
    await get_tree().process_frame
    var kicker := screen.find_child("KickerLabel", true, false) as Label
    var title := screen.find_child("TitleLabel", true, false) as Label
    var detail := screen.find_child("DetailLabel", true, false) as Label
    var restart := screen.find_child("RestartButton", true, false) as Button
    var map_button := screen.find_child("MapButton", true, false) as Button
    _check("result_classic_kicker_en", kicker != null and kicker.text == "VICTORY · TRIUMPH")
    _check("result_classic_title_en", title != null and title.text == "Victory!")
    _check("result_classic_detail_en", detail != null
        and detail.text == "The enemy is broken and the fires rest.")
    _check("result_classic_stats_en", _labels_contain(screen, "Kills")
        and _labels_contain(screen, "Damage Taken"))
    _check("result_classic_buttons_en", restart != null and restart.text == "Retry Battle"
        and map_button != null and map_button.text == "Back to Campaign Map")
    var summary_en := Localization.format("hud.result_summary", {
        "kills": 12, "gold": 340, "items": 3
    })
    _check("result_classic_summary_en_format", summary_en == "Kills 12 | Gold 340 | Items 3")
    screen.call("show_result", true, summary_en)
    await get_tree().process_frame
    var kill_value := screen.find_child("KillLabel", true, false) as Label
    var gold_value := screen.find_child("GoldLabel", true, false) as Label
    _check("result_classic_summary_en_parsed",
        kill_value != null and kill_value.text == "12"
        and gold_value != null and gold_value.text == "340")
    await _free_scene(screen)

func _free_scene(scene: Node) -> void:
    scene.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

## Every data-driven string (levels, items, bosses, enemies, dialogue, codex,
## objective text) must have both a zh and an en value, and the en value must
## not leak CJK characters.
func _check_data_tables() -> void:
    var keys: Array = DataStrings.DATA_STRINGS.keys()
    _check("data_key_count", keys.size() >= 440)
    var missing := 0
    var cjk_in_en := 0
    for key in keys:
        var pair: Array = DataStrings.DATA_STRINGS[key]
        if pair.size() < 2 or str(pair[0]).strip_edges() == "" or str(pair[1]).strip_edges() == "":
            missing += 1
            continue
        if _has_cjk(str(pair[1])):
            cjk_in_en += 1
            print("CJK_IN_EN %s => %s" % [str(key), str(pair[1])])
    _check("data_bilingual_non_empty", missing == 0)
    _check("data_en_no_cjk", cjk_in_en == 0)
    _check("level_spot_en", Localization.translate("level.c1_camp", "en") == "Yellow Turban Camp")
    _check("level_spot_zh", Localization.translate("level.c1_camp", "zh") == "黄巾营地")
    _check("item_spot_en", Localization.translate("item.G01.name", "en") == "Sharpened Arrowhead")
    _check("item_desc_spot_en", Localization.translate("item.G01.desc", "en").contains("80% ATK"))
    _check("enemy_spot_en", Localization.translate("enemy.spearman", "en") == "Yellow Turban Spearman")
    _check("boss_spot_en", Localization.translate("boss.lvbu.name", "en") == "Lü Bu")
    _check("dialogue_spot_en",
        Localization.translate("dialogue.chapter1_intro.0.text", "en").contains("Blue Heaven"))
    _check("objective_format_en",
        Localization.format("obj.survive_time", {"elapsed": 12, "total": 45}, "en") == "Survive 12 / 45s")

func _check_codex_en() -> void:
    var saved_items: Array = Progression.discovered_items.duplicate()
    var saved_enemies: Array = Progression.discovered_enemies.duplicate()
    Progression.discovered_items.assign(["G01"])
    Progression.discovered_enemies.assign(["spearman"])
    var screen := CODEX_SCREEN.instantiate()
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    await get_tree().process_frame
    var texts := _collect_label_texts(screen)
    var joined := "\n".join(texts)
    _check("codex_back_en", joined.contains("Back to Main Menu"))
    _check("codex_items_header_en", joined.contains("Item Codex:"))
    _check("codex_item_name_en", joined.contains("Sharpened Arrowhead"))
    _check("codex_item_element_en", joined.contains("[Metal]"))
    _check("codex_enemies_header_en", joined.contains("Enemy Codex:"))
    _check("codex_enemy_name_en", joined.contains("Yellow Turban Spearman"))
    _check("codex_undiscovered_en", joined.contains("??? (Not Encountered)"))
    _check("codex_challenges_en", joined.contains("Challenges & Records")
        and joined.contains("First Victory") and joined.contains("Century Slayer"))
    _check("codex_record_en", joined.contains("Highest Cycle:"))
    if _has_cjk(joined):
        for text in texts:
            if _has_cjk(text):
                print("CJK_CODEX %s" % text)
    _check("codex_no_cjk_in_en", not _has_cjk(joined))
    await _free_scene(screen)
    Progression.discovered_items.assign(saved_items)
    Progression.discovered_enemies.assign(saved_enemies)

func _check_inventory_en() -> void:
    var panel := INVENTORY_PANEL.instantiate()
    get_tree().root.add_child(panel)
    await get_tree().process_frame
    panel.call("set_item_ids", ["G01"])
    await get_tree().process_frame
    panel.call("open")
    await get_tree().process_frame
    panel.call("_show_tooltip", 0)
    await get_tree().process_frame
    var name_label := panel.get("_tooltip_name") as Label
    var desc_label := panel.get("_tooltip_desc") as Label
    var rarity_label := panel.get("_tooltip_rarity") as Label
    var title_label := panel.find_child("TitleLabel", true, false) as Label
    var subtitle_label := panel.find_child("SubtitleLabel", true, false) as Label
    var hint_label := panel.find_child("HintLabel", true, false) as Label
    var close_button := panel.find_child("CloseButton", true, false) as Button
    _check("inventory_item_name_en", name_label != null and name_label.text == "Sharpened Arrowhead")
    _check("inventory_item_desc_en", desc_label != null and desc_label.text.contains("80% ATK"))
    _check("inventory_item_rarity_en", rarity_label != null and rarity_label.text == "Rarity · Common")
    _check("inventory_item_en_no_cjk", name_label != null and not _has_cjk(name_label.text)
        and desc_label != null and not _has_cjk(desc_label.text))
    _check("inventory_title_en", title_label != null and title_label.text == "Inventory")
    _check("inventory_subtitle_en", subtitle_label != null and not _has_cjk(subtitle_label.text))
    _check("inventory_hint_en", hint_label != null and hint_label.text == "Tab Close Inventory")
    _check("inventory_close_en", close_button != null and close_button.text == "BACK")
    panel.call("close")
    await _free_scene(panel)

func _check_shop_en() -> void:
    var panel := SHOP_PANEL.instantiate()
    get_tree().root.add_child(panel)
    await get_tree().process_frame
    panel.call("open")
    await get_tree().process_frame
    var title_label := panel.find_child("TitleLabel", true, false) as Label
    var subtitle_label := panel.find_child("SubtitleLabel", true, false) as Label
    var status_label := panel.find_child("StatusLabel", true, false) as Label
    var close_button := panel.find_child("CloseButton", true, false) as Button
    var buy_button := panel.find_child("BuyButton", true, false) as Button
    _check("shop_title_en", title_label != null and title_label.text == "Quartermaster")
    _check("shop_subtitle_en", subtitle_label != null and not _has_cjk(subtitle_label.text))
    _check("shop_status_en", status_label != null and not _has_cjk(status_label.text))
    _check("shop_close_en", close_button != null and close_button.text == "BACK")
    _check("shop_buy_en", buy_button != null and buy_button.text == "BUY")
    panel.call("close")
    await _free_scene(panel)

func _check_dialogue_en() -> void:
    var box := DIALOGUE_BOX.instantiate()
    get_tree().root.add_child(box)
    await get_tree().process_frame
    box.call("play", "chapter1_intro")
    await get_tree().process_frame
    var name_label := box.get_node_or_null("Box/NameLabel") as Label
    var hint_label := box.get_node_or_null("Box/HintLabel") as Label
    _check("dialogue_speaker_en", name_label != null and name_label.text == "Guan Yu")
    _check("dialogue_text_en", str(box.get("_wrapped_line")).contains("Blue Heaven"))
    _check("dialogue_hint_en", hint_label != null and hint_label.text == "A Continue / B Skip")
    box.call("skip")
    await _free_scene(box)

func _check_map_level_names() -> void:
    var screen := CAMPAIGN_MAP.instantiate()
    screen.set("chapter_id", "chapter1")
    get_tree().root.add_child(screen)
    await get_tree().process_frame
    await get_tree().process_frame
    var cards := _find_level_cards(screen.get_node_or_null("OptionsBox"))
    var joined := ""
    for card in cards:
        joined += card.text + "\n"
    _check("map_level_name_en", joined.contains("Yellow Turban Camp")
        or joined.contains("Camp Depths") or joined.contains("River Crossing"))
    _check("map_level_no_cjk_en", not _has_cjk(joined))
    await _free_scene(screen)

func _check_zh_data_spots() -> void:
    GameSettings.set_language("zh")
    await get_tree().process_frame
    _check("level_spot_back_zh", Localization.t("level.c1_camp") == "黄巾营地")
    _check("item_spot_back_zh", Localization.t("item.G01.name") == "磨砺箭镞")
    var box := DIALOGUE_BOX.instantiate()
    get_tree().root.add_child(box)
    await get_tree().process_frame
    box.call("play", "chapter1_intro")
    await get_tree().process_frame
    var name_label := box.get_node_or_null("Box/NameLabel") as Label
    _check("dialogue_speaker_zh", name_label != null and name_label.text == "关羽")
    box.call("skip")
    await _free_scene(box)
    GameSettings.set_language("en")
    await get_tree().process_frame

func _has_cjk(text: String) -> bool:
    for index in text.length():
        var code := text.unicode_at(index)
        if code >= 0x4E00 and code <= 0x9FFF:
            return true
    return false

func _collect_label_texts(root: Node) -> Array[String]:
    var result: Array[String] = []
    if root is Label:
        result.append((root as Label).text)
    elif root is Button:
        result.append((root as Button).text)
    for child in root.get_children():
        result.append_array(_collect_label_texts(child))
    return result

func _find_buttons(root: Node) -> Array[Button]:
    var result: Array[Button] = []
    if root == null:
        return result
    if root is Button:
        result.append(root)
    for child in root.get_children():
        result.append_array(_find_buttons(child))
    return result

func _find_level_cards(root: Node) -> Array[Button]:
    var result: Array[Button] = []
    for button in _find_buttons(root):
        if button.has_meta("level_type"):
            result.append(button)
    return result

func _labels_contain(root: Node, needle: String) -> bool:
    if root == null:
        return false
    if root is Label and (root as Label).text.contains(needle):
        return true
    for child in root.get_children():
        if _labels_contain(child, needle):
            return true
    return false

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT total=%d failed=%d" % [_checks.size(), _failed])
    get_tree().quit(0 if _failed == 0 else 1)
