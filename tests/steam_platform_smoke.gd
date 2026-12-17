extends Node

const SteamSessionScript := preload("res://game/scripts/network/steam_session.gd")

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
    await get_tree().process_frame
    _test_app_id_resolution()
    _test_achievement_constants()
    _test_platform_surface()
    _test_noop_without_steam()
    _test_cloud_helpers()
    _test_export_config()
    print("RESULT total=%d failed=%d" % [_passed + _failed, _failed])
    get_tree().quit(1 if _failed > 0 else 0)


func _check(label: String, condition: bool) -> void:
    if condition:
        _passed += 1
        print("PASS %s" % label)
    else:
        _failed += 1
        print("FAIL %s" % label)


func _test_app_id_resolution() -> void:
    _check("app_id_parse_plain", SteamSessionScript.parse_app_id("480") == 480)
    _check("app_id_parse_whitespace", SteamSessionScript.parse_app_id(" 123456\n") == 123456)
    _check("app_id_parse_empty", SteamSessionScript.parse_app_id("") == 0)
    _check("app_id_parse_invalid", SteamSessionScript.parse_app_id("abc") == 0)
    _check("app_id_parse_zero", SteamSessionScript.parse_app_id("0") == 0)
    _check("app_id_parse_negative", SteamSessionScript.parse_app_id("-42") == 0)
    _check(
        "app_id_prefers_env",
        SteamSessionScript.resolve_app_id_from("900001", "480", "900002") == 900001
    )
    _check(
        "app_id_prefers_primary_file",
        SteamSessionScript.resolve_app_id_from("", "480", "900002") == 480
    )
    _check(
        "app_id_uses_secondary_file",
        SteamSessionScript.resolve_app_id_from("", "bad", "900002") == 900002
    )
    _check(
        "app_id_fallback_480",
        SteamSessionScript.resolve_app_id_from("", "", "") == 480
    )
    var file_text := FileAccess.get_file_as_string("res://steam_appid.txt").strip_edges()
    _check("steam_appid_file_is_480", file_text == "480")
    var resolved := SteamSessionScript.resolve_app_id()
    _check("app_id_resolved_positive", resolved > 0)
    var env_raw := OS.get_environment(SteamSessionScript.APP_ID_ENV).strip_edges()
    if env_raw == "":
        _check("app_id_resolves_480_without_env", resolved == 480)


func _test_achievement_constants() -> void:
    _check("autoload_steam_platform", get_node_or_null("/root/SteamPlatform") != null)
    _check("ach_first_clear", SteamPlatform.ACH_FIRST_CLEAR == "first_clear")
    _check("ach_boss_slayer", SteamPlatform.ACH_BOSS_SLAYER == "boss_slayer")
    _check("ach_campaign_clear", SteamPlatform.ACH_CAMPAIGN_CLEAR == "campaign_clear")
    _check("ach_coop_4p", SteamPlatform.ACH_COOP_4P == "coop_4p")
    _check("ach_all_heroes", SteamPlatform.ACH_ALL_HEROES == "all_heroes")
    var required := ["first_clear", "boss_slayer", "campaign_clear", "coop_4p", "all_heroes"]
    var covers_required := true
    for achievement_id in required:
        if not SteamPlatform.ACHIEVEMENT_IDS.has(achievement_id):
            covers_required = false
    _check("ach_ids_cover_required", covers_required)
    var meta_ok := SteamPlatform.ACHIEVEMENT_META.size() == SteamPlatform.ACHIEVEMENT_IDS.size()
    for achievement_id in SteamPlatform.ACHIEVEMENT_IDS:
        var meta: Dictionary = SteamPlatform.ACHIEVEMENT_META.get(achievement_id, {})
        if str(meta.get("name", "")) == "" or str(meta.get("desc", "")) == "":
            meta_ok = false
    _check("ach_meta_complete", meta_ok)
    _check(
        "ach_known_lookup",
        SteamPlatform.is_known_achievement("first_clear")
        and not SteamPlatform.is_known_achievement("not_an_achievement")
    )


func _test_platform_surface() -> void:
    var methods := [
        "unlock_achievement", "is_achievement_unlocked",
        "save_cloud_file", "load_cloud_file", "cloud_file_exists",
        "set_rich_presence", "clear_rich_presence", "set_presence_state",
        "refresh_achievements", "sync_all_saves_to_cloud", "restore_all_saves_from_cloud",
    ]
    for method in methods:
        _check("platform_method_%s" % method, SteamPlatform.has_method(method))
    var platform_script: Script = load("res://game/scripts/meta/steam_platform.gd")
    _check("platform_script_loadable", platform_script != null)
    _check("network_manager_steam_exists", NetworkManager.steam != null)
    if NetworkManager.steam != null:
        var session := NetworkManager.steam
        _check(
            "session_has_platform_methods",
            session.has_method("unlock_achievement")
            and session.has_method("is_achievement_unlocked")
            and session.has_method("save_cloud_file")
            and session.has_method("load_cloud_file")
            and session.has_method("set_rich_presence")
            and session.has_method("clear_rich_presence")
        )


func _test_noop_without_steam() -> void:
    _check("headless_environment", DisplayServer.get_name() == "headless")
    _check(
        "unlock_noop_offline",
        SteamPlatform.unlock_achievement(SteamPlatform.ACH_FIRST_CLEAR) == false
    )
    _check(
        "unlocked_noop_offline",
        SteamPlatform.is_achievement_unlocked(SteamPlatform.ACH_FIRST_CLEAR) == false
    )
    _check(
        "save_cloud_noop_offline",
        SteamPlatform.save_cloud_file("smoke.cfg", PackedByteArray([1, 2, 3])) == false
    )
    _check("load_cloud_noop_offline", SteamPlatform.load_cloud_file("smoke.cfg").is_empty())
    _check("cloud_exists_noop_offline", SteamPlatform.cloud_file_exists("smoke.cfg") == false)
    _check(
        "rich_presence_noop_offline",
        SteamPlatform.set_rich_presence("status", "smoke") == false
    )
    _check("presence_state_noop_offline", SteamPlatform.set_presence_state("menu") == false)
    _check("presence_state_tracks_desired", SteamPlatform.presence_state == "menu")
    _check(
        "presence_state_invalid_rejected",
        SteamPlatform.set_presence_state("unknown") == false
        and SteamPlatform.presence_state == "menu"
    )
    SteamPlatform.clear_rich_presence()
    _check("clear_presence_resets_state", SteamPlatform.presence_state == "")
    _check("refresh_achievements_noop_offline", SteamPlatform.refresh_achievements() == 0)

    if NetworkManager.steam != null:
        var session := NetworkManager.steam
        _check("session_unlock_empty_rejected", session.unlock_achievement("") == false)
        _check("session_unlocked_empty_rejected", session.is_achievement_unlocked("") == false)
        _check(
            "session_cloud_empty_name_rejected",
            session.save_cloud_file("", PackedByteArray([1])) == false
        )
        _check(
            "session_cloud_empty_bytes_rejected",
            session.save_cloud_file("smoke.cfg", PackedByteArray()) == false
        )
        _check(
            "session_cloud_traversal_rejected",
            session.load_cloud_file("../smoke.cfg").is_empty()
        )
        _check("session_presence_empty_key_rejected", session.set_rich_presence("", "x") == false)


func _test_cloud_helpers() -> void:
    _check("cloud_name_valid", SteamSessionScript.is_valid_cloud_file_name("settings.cfg"))
    _check("cloud_name_empty_invalid", not SteamSessionScript.is_valid_cloud_file_name(""))
    _check(
        "cloud_name_traversal_invalid",
        not SteamSessionScript.is_valid_cloud_file_name("../settings.cfg")
    )
    _check(
        "cloud_name_absolute_invalid",
        not SteamSessionScript.is_valid_cloud_file_name("/settings.cfg")
    )
    _check(
        "cloud_name_drive_invalid",
        not SteamSessionScript.is_valid_cloud_file_name("C:settings.cfg")
    )

    var tmp_path := "user://steam_platform_smoke_tmp.cfg"
    var file := FileAccess.open(tmp_path, FileAccess.WRITE)
    if file != null:
        file.store_string("smoke")
        file.close()
    _check("cloud_sync_file_noop", SteamPlatform.sync_save_file(tmp_path, "smoke.cfg") == false)
    _check("cloud_sync_all_noop", SteamPlatform.sync_all_saves_to_cloud() == 0)
    _check("cloud_restore_all_noop", SteamPlatform.restore_all_saves_from_cloud() == 0)
    _check(
        "cloud_restore_missing_local_noop",
        SteamPlatform.restore_save_file(
            "user://steam_platform_smoke_missing.cfg", "missing.cfg"
        ) == false
    )
    if FileAccess.file_exists(tmp_path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


func _test_export_config() -> void:
    _check(
        "project_version_060",
        str(ProjectSettings.get_setting("application/config/version", "")) == "0.6.0"
    )
    _check(
        "autoload_configured",
        str(ProjectSettings.get_setting("autoload/SteamPlatform", "")).contains(
            "steam_platform.gd"
        )
    )
    var config := ConfigFile.new()
    var load_err := config.load("res://export_presets.cfg")
    _check("export_presets_load", load_err == OK)
    if load_err != OK:
        return
    for index in [0, 1]:
        var preset_section := "preset.%d" % index
        var option_section := "preset.%d.options" % index
        _check(
            "preset_%d_company" % index,
            str(config.get_value(option_section, "application/company_name", "")) != ""
        )
        _check(
            "preset_%d_copyright" % index,
            str(config.get_value(option_section, "application/copyright", "")).contains("2026")
        )
        _check(
            "preset_%d_include_steam_appid" % index,
            str(config.get_value(preset_section, "include_filter", "")).contains("steam_appid.txt")
        )
        _check(
            "preset_%d_file_version" % index,
            str(config.get_value(option_section, "application/file_version", "")) == "0.6.0.0"
        )
        _check(
            "preset_%d_product_version" % index,
            str(config.get_value(option_section, "application/product_version", "")) == "0.6.0.0"
        )
