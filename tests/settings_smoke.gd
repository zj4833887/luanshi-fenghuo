extends Node

## Verifies the expanded settings layer: display options, quality tiers,
## accessibility toggles, and rebindable keys -- plus that they persist across a
## save/load round trip and that a rebind cannot silently steal another action's
## key.

const GameSettingsScript := preload("res://game/scripts/meta/game_settings.gd")

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame

    # --- display option tables ---
    _check("resolutions_listed", GameSettingsScript.RESOLUTIONS.size() >= 4)
    _check("resolution_labels_match",
        GameSettingsScript.RESOLUTION_LABELS.size() == GameSettingsScript.RESOLUTIONS.size())
    _check("follow_desktop_is_first",
        GameSettingsScript.RESOLUTIONS[0] == Vector2i.ZERO)
    _check("quality_tiers_three", GameSettingsScript.QUALITY_TIERS.size() == 3)
    _check("quality_labels_match",
        GameSettingsScript.QUALITY_LABELS.size() == GameSettingsScript.QUALITY_TIERS.size())
    _check("frame_caps_listed", GameSettingsScript.FRAME_CAPS.size() >= 4)

    # --- every quality tier is one the pipeline understands ---
    var pipeline_tiers := ["low", "medium", "high"]
    var unknown: Array[String] = []
    for tier in GameSettingsScript.QUALITY_TIERS:
        if not pipeline_tiers.has(str(tier)):
            unknown.append(str(tier))
    _check("quality_tiers_match_pipeline", unknown.is_empty())

    # --- rebindable actions all exist in the InputMap ---
    var missing_actions: Array[String] = []
    for action in GameSettingsScript.REBINDABLE_ACTIONS:
        if not InputMap.has_action(str(action)):
            missing_actions.append(str(action))
    _check("all_rebindable_actions_exist", missing_actions.is_empty())
    if not missing_actions.is_empty():
        print("MISSING ACTIONS: %s" % str(missing_actions))

    # --- default bindings resolve to real keycodes ---
    GameSettings.call("_seed_default_bindings")
    var unbound: Array[String] = []
    for action in GameSettingsScript.REBINDABLE_ACTIONS:
        if int(GameSettings.call("binding_for", str(action))) == 0:
            unbound.append(str(action))
    _check("defaults_resolve_for_every_action", unbound.is_empty())
    if not unbound.is_empty():
        print("UNBOUND: %s" % str(unbound))

    # --- a rebind round-trips through InputMap ---
    var original: int = int(GameSettings.call("binding_for", "dash"))
    var changed: bool = bool(GameSettings.call("set_binding", "dash", KEY_K))
    _check("rebind_accepted", bool(changed))
    _check("binding_value_updated",
        int(GameSettings.call("binding_for", "dash")) == KEY_K)
    var has_k := false
    for event in InputMap.action_get_events("dash"):
        if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_K:
            has_k = true
    _check("inputmap_got_the_key", has_k)

    # --- a duplicate key is refused, not silently stolen ---
    var attack_key: int = int(GameSettings.call("binding_for", "attack"))
    var stolen: bool = bool(GameSettings.call("set_binding", "jump", attack_key))
    _check("duplicate_binding_refused", not bool(stolen))
    _check("refused_binding_did_not_change",
        int(GameSettings.call("binding_for", "jump")) != attack_key)

    # --- non-key events survive a rebind (gamepad / mouse stay usable) ---
    var non_key_before := 0
    for event in InputMap.action_get_events("attack"):
        if not (event is InputEventKey):
            non_key_before += 1
    GameSettings.call("set_binding", "attack", KEY_L)
    var non_key_after := 0
    for event in InputMap.action_get_events("attack"):
        if not (event is InputEventKey):
            non_key_after += 1
    _check("non_key_events_preserved", non_key_after == non_key_before)

    # --- reset restores the authored defaults ---
    GameSettings.call("reset_bindings")
    _check("reset_restores_dash",
        int(GameSettings.call("binding_for", "dash")) == original)

    # --- persistence: save, mutate, load, expect the saved value back ---
    GameSettings.set("quality_index", 1)
    GameSettings.set("resolution_index", 2)
    GameSettings.set("screen_shake", 0.25)
    GameSettings.set("damage_numbers", false)
    GameSettings.call("save_settings")

    GameSettings.set("quality_index", 2)
    GameSettings.set("resolution_index", 5)
    GameSettings.set("screen_shake", 1.0)
    GameSettings.set("damage_numbers", true)
    GameSettings.call("load_settings")

    _check("quality_persisted", int(GameSettings.get("quality_index")) == 1)
    _check("resolution_persisted", int(GameSettings.get("resolution_index")) == 2)
    _check("shake_persisted", is_equal_approx(float(GameSettings.get("screen_shake")), 0.25))
    _check("damage_numbers_persisted", bool(GameSettings.get("damage_numbers")) == false)

    # --- settings file carries a version so future migrations are possible ---
    var config: ConfigFile = ConfigFile.new()
    _check("settings_file_written", config.load(GameSettingsScript.SAVE_PATH) == OK)
    _check("settings_version_stamped",
        int(config.get_value("meta", "version", 0)) == GameSettingsScript.SETTINGS_VERSION)

    # --- clamping guards against corrupt files ---
    GameSettings.set("quality_index", 99)
    GameSettings.call("set_quality_index", 99)
    _check("quality_index_clamped",
        int(GameSettings.get("quality_index")) < GameSettingsScript.QUALITY_TIERS.size())
    GameSettings.call("set_resolution_index", -5)
    _check("resolution_index_clamped", int(GameSettings.get("resolution_index")) >= 0)
    GameSettings.call("set_screen_shake", 5.0)
    _check("shake_clamped", float(GameSettings.get("screen_shake")) <= 1.0)

    # Restore defaults so the test leaves the profile clean.
    GameSettings.call("set_quality_index", 2)
    GameSettings.call("set_resolution_index", 3)
    GameSettings.call("set_screen_shake", 1.0)
    GameSettings.call("set_damage_numbers", true)

    _finish()

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
