extends Node

## Persistent player settings (audio mix, rumble, display) with an immediate
## apply path so the options panel can preview changes without a restart.

const SAVE_PATH := "user://settings.cfg"

var master_volume: float = 0.85
var music_volume: float = 0.70
var sfx_volume: float = 0.85
var vibration_enabled: bool = true
var fullscreen: bool = false
var keep_awake: bool = true

func _ready() -> void:
    load_settings()
    call_deferred("apply_all")

func load_settings() -> void:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) != OK:
        return
    master_volume = clampf(float(config.get_value("audio", "master", master_volume)), 0.0, 1.0)
    music_volume = clampf(float(config.get_value("audio", "music", music_volume)), 0.0, 1.0)
    sfx_volume = clampf(float(config.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
    vibration_enabled = bool(config.get_value("input", "vibration", vibration_enabled))
    fullscreen = bool(config.get_value("display", "fullscreen", fullscreen))
    keep_awake = bool(config.get_value("display", "keep_awake", keep_awake))

func save_settings() -> void:
    var config := ConfigFile.new()
    config.set_value("audio", "master", master_volume)
    config.set_value("audio", "music", music_volume)
    config.set_value("audio", "sfx", sfx_volume)
    config.set_value("input", "vibration", vibration_enabled)
    config.set_value("display", "fullscreen", fullscreen)
    config.set_value("display", "keep_awake", keep_awake)
    config.save(SAVE_PATH)

func apply_all() -> void:
    apply_master()
    apply_music()
    apply_sfx()
    apply_vibration()
    apply_display()
    apply_keep_awake()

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
    if DisplayServer.get_name() != "headless":
        DisplayServer.window_set_mode(
            DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
        )

func apply_keep_awake() -> void:
    if DisplayServer.get_name() == "headless":
        return
    DisplayServer.screen_set_keep_on(keep_awake)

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

func _exit_tree() -> void:
    if DisplayServer.get_name() != "headless":
        DisplayServer.screen_set_keep_on(false)

static func _to_db(value: float) -> float:
    if value <= 0.001:
        return -60.0
    return linear_to_db(value)
