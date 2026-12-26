extends Node

signal language_changed(language: String)

## Persistent player settings with an immediate apply path, so the options panel
## can preview a change without restarting.
##
## Everything a shipped desktop game is expected to expose lives here: audio mix,
## display (resolution / fullscreen / frame cap), a quality tier that drives the
## lighting pipeline, rumble, and rebindable keys.
##
## Settings are versioned. `SETTINGS_VERSION` is written on save and checked on
## load, so a future schema change can migrate instead of silently resetting a
## player's configuration.

const SAVE_PATH := "user://settings.cfg"
const SETTINGS_VERSION := 4
const LANGUAGES := ["zh", "en"]
const LANGUAGE_LABELS := ["简体中文", "English"]
## Accessibility UI scale presets. 1.0 = authored 1920x1080 layout.
const UI_SCALES := [1.0, 1.25, 1.5]
const UI_SCALE_LABELS := ["100%", "125%", "150%"]

## Common desktop resolutions. Index 0 means "follow the desktop", which is the
## safe default on a machine whose native size we cannot guess.
const RESOLUTIONS := [
    Vector2i(0, 0),
    Vector2i(1280, 720),
    Vector2i(1600, 900),
    Vector2i(1920, 1080),
    Vector2i(2560, 1440),
    Vector2i(3840, 2160),
]
const RESOLUTION_LABELS := [
    "跟随桌面", "1280 × 720", "1600 × 900", "1920 × 1080", "2560 × 1440", "3840 × 2160",
]
const QUALITY_TIERS := ["low", "medium", "high"]
const QUALITY_LABELS := ["低（省电）", "中（均衡）", "高（最佳画面）"]
const FRAME_CAPS := [30, 60, 90, 120, 144, 240]
## Actions the player may rebind. Anything not listed here stays fixed.
const REBINDABLE_ACTIONS := [
    "move_left", "move_right", "move_up", "move_down",
    "jump", "attack", "dash", "skill", "ultimate", "talisman", "revive",
    "skill_1", "skill_2", "skill_3", "skill_4",
]

var master_volume: float = 0.85
var music_volume: float = 0.70
var sfx_volume: float = 0.85
var vibration_enabled: bool = true
var fullscreen: bool = false
## Keeps the OS display awake while the game is running.
var keep_awake: bool = true
## Index into RESOLUTIONS. 0 = follow the desktop.
var resolution_index: int = 3
var frame_cap: int = 60
## Index into QUALITY_TIERS. Drives the lighting pipeline.
var quality_index: int = 2
## action name -> physical keycode. Populated on load for every rebindable action.
var key_bindings: Dictionary = {}
## Screen shake scale, 0..1. Accessibility: some players cannot tolerate shake.
var screen_shake: float = 1.0
## Damage numbers on/off. Accessibility and a readability aid.
var damage_numbers: bool = true
## Interface language code: "zh" (default) or "en".
var language: String = "zh"
## Index into UI_SCALES. Drives Window.content_scale_factor (accessibility).
var ui_scale_index: int = 0
## Key event subtitles (boss phase, downed/revive, death). Accessibility.
var subtitles_enabled: bool = true

func _ready() -> void:
    load_settings()
    call_deferred("apply_all")

func quality_tier() -> String:
    return str(QUALITY_TIERS[clampi(quality_index, 0, QUALITY_TIERS.size() - 1)])

func ui_scale() -> float:
    return float(UI_SCALES[clampi(ui_scale_index, 0, UI_SCALES.size() - 1)])

func resolution() -> Vector2i:
    var index := clampi(resolution_index, 0, RESOLUTIONS.size() - 1)
    var chosen: Vector2i = RESOLUTIONS[index]
    if chosen == Vector2i.ZERO:
        return DisplayServer.window_get_size() if DisplayServer.get_name() != "headless" \
            else Vector2i(1920, 1080)
    return chosen

func load_settings() -> void:
    _seed_default_bindings()
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) != OK:
        return
    var version := int(config.get_value("meta", "version", 1))
    master_volume = clampf(float(config.get_value("audio", "master", master_volume)), 0.0, 1.0)
    music_volume = clampf(float(config.get_value("audio", "music", music_volume)), 0.0, 1.0)
    sfx_volume = clampf(float(config.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
    vibration_enabled = bool(config.get_value("input", "vibration", vibration_enabled))
    fullscreen = bool(config.get_value("display", "fullscreen", fullscreen))
    keep_awake = bool(config.get_value("display", "keep_awake", keep_awake))
    frame_cap = clampi(int(config.get_value("display", "frame_cap", frame_cap)), 30, 240)
    screen_shake = clampf(float(config.get_value("access", "screen_shake", screen_shake)), 0.0, 1.0)
    damage_numbers = bool(config.get_value("access", "damage_numbers", damage_numbers))
    if version >= 4:
        ui_scale_index = clampi(
            int(config.get_value("access", "ui_scale_index", ui_scale_index)),
            0, UI_SCALES.size() - 1
        )
        subtitles_enabled = bool(config.get_value("access", "subtitles", subtitles_enabled))
    if version >= 3:
        var stored_language := str(config.get_value("ui", "language", language)).strip_edges().to_lower()
        language = stored_language if LANGUAGES.has(stored_language) else "zh"
    if version >= 2:
        resolution_index = clampi(
            int(config.get_value("display", "resolution_index", resolution_index)),
            0, RESOLUTIONS.size() - 1
        )
        quality_index = clampi(
            int(config.get_value("display", "quality_index", quality_index)),
            0, QUALITY_TIERS.size() - 1
        )
    # v1 had no bindings section; the seeded defaults stay in place, which is the
    # correct migration for an old save.
    if config.has_section("bindings"):
        for action in REBINDABLE_ACTIONS:
            var stored := int(config.get_value("bindings", str(action), 0))
            if stored != 0:
                key_bindings[str(action)] = stored

func save_settings() -> void:
    var config := ConfigFile.new()
    config.set_value("meta", "version", SETTINGS_VERSION)
    config.set_value("audio", "master", master_volume)
    config.set_value("audio", "music", music_volume)
    config.set_value("audio", "sfx", sfx_volume)
    config.set_value("input", "vibration", vibration_enabled)
    config.set_value("display", "fullscreen", fullscreen)
    config.set_value("display", "keep_awake", keep_awake)
    config.set_value("display", "frame_cap", frame_cap)
    config.set_value("display", "resolution_index", resolution_index)
    config.set_value("display", "quality_index", quality_index)
    config.set_value("access", "screen_shake", screen_shake)
    config.set_value("access", "damage_numbers", damage_numbers)
    config.set_value("access", "ui_scale_index", ui_scale_index)
    config.set_value("access", "subtitles", subtitles_enabled)
    config.set_value("ui", "language", language)
    for action in key_bindings.keys():
        config.set_value("bindings", str(action), int(key_bindings[action]))
    config.save(SAVE_PATH)

func apply_all() -> void:
    apply_master()
    apply_music()
    apply_sfx()
    apply_vibration()
    apply_display()
    apply_keep_awake()
    apply_frame_cap()
    apply_quality()
    apply_bindings()
    apply_ui_scale()

func apply_master() -> void:
    var bus := AudioServer.get_bus_index("Master")
    if bus < 0:
        return
    AudioServer.set_bus_mute(bus, master_volume <= 0.001)
    AudioServer.set_bus_volume_db(bus, _to_db(master_volume))

func apply_music() -> void:
    if AudioDirector != null:
        AudioDirector.set_music_volume(_to_db(music_volume) - 12.0)

func apply_sfx() -> void:
    if AudioDirector != null:
        AudioDirector.set_sfx_volume(_to_db(sfx_volume) - 4.0)

func apply_vibration() -> void:
    if InputSetup != null:
        InputSetup.vibration_enabled = vibration_enabled
        if not vibration_enabled:
            InputSetup.stop_vibration()

func apply_display() -> void:
    if DisplayServer.get_name() == "headless":
        return
    DisplayServer.window_set_mode(
        DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
    )
    # Windowed mode needs an explicit size; fullscreen ignores it and scales.
    if not fullscreen:
        var size := resolution()
        if size != Vector2i.ZERO:
            DisplayServer.window_set_size(size)

func apply_frame_cap() -> void:
    Engine.max_fps = frame_cap

## Keeps the display from sleeping while the game is running.
func apply_keep_awake() -> void:
    if DisplayServer.get_name() == "headless":
        return
    DisplayServer.screen_set_keep_on(keep_awake)

## Scales the whole canvas through the root Window so every Control (menus,
## panels, HUD) grows together instead of each screen re-implementing its own
## multiplier. Safe to call before the tree is ready (no-op until then).
func apply_ui_scale() -> void:
    if not is_inside_tree():
        return
    var root := get_tree().root
    if root == null:
        return
    root.content_scale_factor = ui_scale()

## Pushes the quality tier into the lighting pipeline. Runs on every scene change
## because each battle builds its own pipeline instance.
func apply_quality() -> void:
    var tier := quality_tier()
    for node in get_tree().get_nodes_in_group("lighting_pipeline"):
        if is_instance_valid(node) and node.has_method("set_quality_tier"):
            node.call("set_quality_tier", tier)

## Rewrites every rebindable action's key event from `key_bindings`.
func apply_bindings() -> void:
    for action in key_bindings.keys():
        var action_name := str(action)
        if not InputMap.has_action(action_name):
            continue
        # Erase only key events. Mouse buttons and gamepad axes must survive, or
        # rebinding a keyboard key would silently disable the controller.
        for event in InputMap.action_get_events(action_name):
            if event is InputEventKey:
                InputMap.action_erase_event(action_name, event)
        var key := InputEventKey.new()
        key.physical_keycode = int(key_bindings[action_name])
        InputMap.action_add_event(action_name, key)
    # Rewriting key events while joypad events already exist leaves Godot 4.4's
    # live action cache stale for the mixed attack action. Re-create those
    # actions immediately so X / RT work on the first boot, not only after a
    # manual restart or controller reconnect.
    if InputSetup != null and InputSetup.has_method("canonicalize_gamepad_actions"):
        InputSetup.canonicalize_gamepad_actions()

## Replaces one action's key. Returns false when the key is already taken by
## another rebindable action, so the UI can refuse the change instead of creating
## an ambiguous binding.
func set_binding(action: String, keycode: int) -> bool:
    if not REBINDABLE_ACTIONS.has(action):
        return false
    for other in key_bindings.keys():
        if str(other) != action and int(key_bindings[other]) == keycode:
            return false
    key_bindings[action] = keycode
    apply_bindings()
    save_settings()
    return true

func binding_for(action: String) -> int:
    return int(key_bindings.get(action, 0))

## Human-readable key name for the options UI.
func binding_label(action: String) -> String:
    var keycode := binding_for(action)
    if keycode == 0:
        return "—"
    return OS.get_keycode_string(keycode)

func reset_bindings() -> void:
    _seed_default_bindings()
    apply_bindings()
    save_settings()

## Reads the project's authored defaults so a fresh install matches project.godot.
func _seed_default_bindings() -> void:
    key_bindings.clear()
    for action in REBINDABLE_ACTIONS:
        var action_name := str(action)
        if not InputMap.has_action(action_name):
            continue
        for event in InputMap.action_get_events(action_name):
            if event is InputEventKey:
                var key_event := event as InputEventKey
                var code := key_event.physical_keycode
                if code == 0:
                    code = key_event.keycode
                if code != 0:
                    key_bindings[action_name] = code
                    break

func set_master(value: float) -> void:
    master_volume = clampf(value, 0.0, 1.0)
    apply_master()
    save_settings()

func set_music(value: float) -> void:
    music_volume = clampf(value, 0.0, 1.0)
    apply_music()
    save_settings()

func set_sfx(value: float) -> void:
    sfx_volume = clampf(value, 0.0, 1.0)
    apply_sfx()
    save_settings()

func set_vibration(enabled: bool) -> void:
    vibration_enabled = enabled
    apply_vibration()
    save_settings()

func set_fullscreen(enabled: bool) -> void:
    fullscreen = enabled
    apply_display()
    save_settings()

func set_keep_awake(enabled: bool) -> void:
    keep_awake = enabled
    apply_keep_awake()
    save_settings()

func set_resolution_index(index: int) -> void:
    resolution_index = clampi(index, 0, RESOLUTIONS.size() - 1)
    apply_display()
    save_settings()

func set_quality_index(index: int) -> void:
    quality_index = clampi(index, 0, QUALITY_TIERS.size() - 1)
    apply_quality()
    save_settings()

func set_frame_cap(value: int) -> void:
    frame_cap = clampi(value, 30, 240)
    apply_frame_cap()
    save_settings()

func set_screen_shake(value: float) -> void:
    screen_shake = clampf(value, 0.0, 1.0)
    save_settings()

func set_damage_numbers(enabled: bool) -> void:
    damage_numbers = enabled
    save_settings()

func set_ui_scale_index(index: int) -> void:
    ui_scale_index = clampi(index, 0, UI_SCALES.size() - 1)
    apply_ui_scale()
    save_settings()

func set_subtitles_enabled(enabled: bool) -> void:
    subtitles_enabled = enabled
    save_settings()

func set_language(code: String) -> void:
    var normalized := code.strip_edges().to_lower()
    if not LANGUAGES.has(normalized):
        normalized = "zh"
    language = normalized
    language_changed.emit(language)
    save_settings()

func language_index() -> int:
    return maxi(LANGUAGES.find(language), 0)

func _exit_tree() -> void:
    if DisplayServer.get_name() != "headless":
        DisplayServer.screen_set_keep_on(false)

static func _to_db(value: float) -> float:
    if value <= 0.001:
        return -60.0
    return linear_to_db(value)
