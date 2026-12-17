extends Node

const Localization := preload("res://game/scripts/meta/localization.gd")
const SETTINGS_SCENE := preload("res://game/scenes/ui/settings_panel.tscn")
const MAIN_MENU_SCENE := preload("res://game/scenes/menus/main_menu.tscn")
const GameSettingsScript := preload("res://game/scripts/meta/game_settings.gd")

var _checks: Array[String] = []
var _failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    var original_language: String = str(GameSettings.language)

    var csv := FileAccess.open(Localization.CSV_PATH, FileAccess.READ)
    _check("i18n_csv_exists", csv != null)
    if csv != null:
        var header := csv.get_line().strip_edges()
        _check("i18n_csv_header", header == "key,zh,en")
        var rows := 0
        while not csv.eof_reached():
            var line := csv.get_line()
            if line.strip_edges() != "":
                rows += 1
        _check("i18n_csv_has_rows", rows >= 50)

    _check("table_loaded", Localization.key_count() >= 50)
    _check("zh_title", Localization.translate("menu.title", "zh") == "乱世烽火")
    _check("en_title", Localization.translate("menu.title", "en") == "Luanshi Fenghuo")
    _check("en_differs_from_zh",
        Localization.translate("menu.single", "en") != Localization.translate("menu.single", "zh"))
    _check("missing_key_falls_back", Localization.translate("__missing_key__", "en") == "__missing_key__")
    _check("format_zh", Localization.format("hud.gold", {"value": 42}, "zh") == "金币: 42")
    _check("format_en", Localization.format("hud.gold", {"value": 42}, "en") == "Gold: 42")
    _check("normalize_en_region", Localization.normalize_language("en-US") == "en")
    _check("normalize_zh_region", Localization.normalize_language("zh_CN") == "zh")
    _check("normalize_unknown", Localization.normalize_language("fr") == "zh")

    GameSettings.set_language("en")
    GameSettings.load_settings()
    _check("language_persisted_en", str(GameSettings.language) == "en")
    _check("language_current_en", Localization.current_language() == "en")
    _check("language_affects_t", Localization.t("menu.title") == "Luanshi Fenghuo")
    var config := ConfigFile.new()
    _check("settings_file_loaded", config.load(GameSettingsScript.SAVE_PATH) == OK)
    _check("settings_version_v3",
        int(config.get_value("meta", "version", 0)) == GameSettingsScript.SETTINGS_VERSION)
    _check("settings_language_saved", str(config.get_value("ui", "language", "")) == "en")

    var panel := SETTINGS_SCENE.instantiate()
    add_child(panel)
    await get_tree().process_frame
    panel.call("open")
    await get_tree().process_frame
    var language_option := panel.find_child("Option_Language", true, false) as OptionButton
    _check("settings_language_option_exists", language_option != null)
    _check("settings_language_two_choices",
        language_option != null and language_option.item_count == 2)
    if language_option != null:
        language_option.select(0)
        language_option.item_selected.emit(0)
        await get_tree().process_frame
        _check("settings_switch_to_zh", str(GameSettings.language) == "zh")
        var back := panel.find_child("BackButton", true, false) as Button
        _check("settings_back_localized_zh", back != null and back.text == "返 回")
        var title := panel.find_child("Title", true, false) as Label
        _check("settings_title_localized_zh", title != null and title.text == "设 置")
        language_option.select(1)
        language_option.item_selected.emit(1)
        await get_tree().process_frame
        _check("settings_switch_to_en", str(GameSettings.language) == "en")
        _check("settings_back_localized_en", back != null and back.text == "BACK")
        _check("settings_title_localized_en", title != null and title.text == "OPTIONS")
        var hint := panel.find_child("ControlHint", true, false) as Label
        _check("settings_hint_localized_en",
            hint != null and hint.text.contains("Confirm") and hint.text.contains("Back"))
    panel.call("close")
    panel.queue_free()
    await get_tree().process_frame

    GameSettings.set_language("zh")
    var menu := MAIN_MENU_SCENE.instantiate()
    add_child(menu)
    await get_tree().process_frame
    var menu_title := menu.get_node("LeftColumn/Title") as Label
    var quit_button := menu.get_node("LeftColumn/MenuBox/QuitButton") as Button
    var solo_button := menu.get_node("LeftColumn/MenuBox/SinglePlayerButton") as Button
    _check("menu_default_zh_title", menu_title != null and menu_title.text == "乱世烽火")
    GameSettings.set_language("en")
    await get_tree().process_frame
    _check("menu_en_title", menu_title != null and menu_title.text == "Luanshi Fenghuo")
    _check("menu_en_quit", quit_button != null and quit_button.text == "Quit Game")
    _check("menu_en_solo", solo_button != null and solo_button.text == "Solo Campaign")
    GameSettings.set_language("zh")
    await get_tree().process_frame
    _check("menu_returns_to_zh", menu_title != null and menu_title.text == "乱世烽火")
    menu.queue_free()
    await get_tree().process_frame

    GameSettings.set_language(original_language)
    _finish()

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT total=%d failed=%d" % [_checks.size(), _failed])
    get_tree().quit(0 if _failed == 0 else 1)
