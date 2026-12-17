extends Node

const CHAPTER_SELECT := preload("res://game/scenes/menus/chapter_select.tscn")
const DIFFICULTY_SELECT := preload("res://game/scenes/menus/difficulty_select.tscn")
const CHARACTER_SELECT := preload("res://game/scenes/menus/character_select.tscn")
const CAMPAIGN_MAP := preload("res://game/scenes/menus/campaign_map.tscn")
const PAUSE_MENU := preload("res://game/scenes/ui/pause_menu.tscn")
const RESULT_V2 := preload("res://game/scenes/ui/result_screen_v2.tscn")
const RESULT_CLASSIC := preload("res://game/scenes/ui/result_screen.tscn")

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
    await _free_scene(screen)

func _free_scene(scene: Node) -> void:
    scene.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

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
