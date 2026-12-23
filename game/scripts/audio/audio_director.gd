extends Node

const POOL_SIZE := 18
const SPATIAL_POOL_SIZE := 12

## Every key that play() accepts. Keys marked generated are synthesized at
## runtime when no real sample exists under res://assets/audio/.
const SFX_NAMES := [
    # --- shipped samples ---
    "slash", "slash_heavy", "hit", "hit_crit", "hurt", "death", "enemy_die",
    "coin", "pickup", "chest", "jump", "dash", "ui_click", "ui_confirm",
    "boss_roar", "gate_hit", "victory", "defeat", "arrow",
    # --- combat detail (generated, shipped as wav) ---
    "hit_flesh", "hit_clang", "spear_thrust", "bow_release", "arrow_impact",
    "shield_block", "parry", "whiff", "telegraph",
    # --- magic / status ---
    "magic_cast", "heal", "buff_apply", "debuff", "poison_tick", "talisman",
    "skill_cast", "ultimate_cast", "ultimate_activate", "revive_sustain",
    # --- boss voice lines ---
    "boss_zhangjiao", "boss_lvbu", "boss_zhouyu", "boss_simayi", "boss_zuoci",
    "boss_menghuo", "boss_phase", "boss_death", "player_death",
    # --- pickups & economy ---
    "coin_1", "coin_2", "gold_pickup", "chest_open", "rare_pickup",
    # --- ui ---
    "ui_move", "ui_hover", "ui_open", "ui_close", "ui_back", "ui_locked",
    "ui_denied", "node_enter",
    # --- synthesized fallbacks ---
    "level_up", "revive",
    "combo", "guard", "land", "stagger", "low_health", "wave_clear",
]

const GENERATED_DIR := "res://assets/audio/generated/"
const SFX_DIR := "res://assets/audio/"
const MUSIC_DIR := "res://assets/audio/generated/"

## Music tracks that ship as real files. Keys are the short name passed to
## play_music(), values are the file basename under res://assets/audio/.
const MUSIC_TRACKS := {
    "battle": "music_battle",
    "menu": "music_menu",
    "boss": "music_boss",
    "results": "music_results",
}

## Boss-specific themes. Missing files fall back to the generic "boss" bed, so
## a partially delivered audio pack never breaks a fight.
const BOSS_MUSIC := {
    "zhangjiao": "music_boss_zhangjiao",
    "lvbu": "music_boss_lvbu",
    "yanliang_wenchou": "music_boss_yanliang_wenchou",
    "yanliang": "music_boss_yanliang_wenchou",
    "wenchou": "music_boss_yanliang_wenchou",
    "zhouyu": "music_boss_zhouyu",
    "simayi": "music_boss_simayi",
    "menghuo": "music_boss_menghuo",
    "zhurong": "music_boss_menghuo",
    "zuoci": "music_boss_zuoci",
}

const CHAPTER_BOSS_MUSIC := {
    "chapter1": "zhangjiao",
    "chapter2": "lvbu",
    "chapter3": "yanliang_wenchou",
    "chapter4": "zhouyu",
    "chapter5": "simayi",
    "hidden_nazhong": "menghuo",
    "hidden_beimang": "zuoci",
}

## Minimum gap between two plays of the same key, in milliseconds.
const RETRIGGER_GUARD_MS := 24

var _streams: Dictionary = {}
## Named keys may ship several recorded takes (``hit_01.ogg`` ...). When a key
## has variants, play() picks one at random instead of retriggering the same
## sample, which is the cheapest way to stop combat sounding mechanical.
var _variants: Dictionary = {}
var _generated: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _index: int = 0
var _spatial_pool: Array[AudioStreamPlayer2D] = []
var _spatial_index: int = 0
var _music: AudioStreamPlayer
var master_volume_db: float = 0.0
var sfx_volume_db: float = -4.0
var music_volume_db: float = -18.0
## Per-category trims so the mix can be rebalanced without touching call sites.
var category_offset_db := {
    "combat": 0.0,
    "ui": -6.0,
    "pickup": -3.0,
    "voice": -2.0,
}
var _ready_done: bool = false
var _last_played: Dictionary = {}
var _track_muted: bool = false

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _load_streams()
    for slot in POOL_SIZE:
        var player := AudioStreamPlayer.new()
        player.name = "Sfx_%d" % slot
        player.bus = "Master"
        add_child(player)
        _pool.append(player)
    for slot in SPATIAL_POOL_SIZE:
        var spatial := AudioStreamPlayer2D.new()
        spatial.name = "SpatialSfx_%d" % slot
        spatial.bus = "Master"
        # Panning is driven by the world offset; distance attenuation is
        # disabled so a hit at the screen edge stays as loud as a centre hit.
        spatial.attenuation = 0.0
        spatial.max_distance = 10000.0
        spatial.panning_strength = 1.0
        add_child(spatial)
        _spatial_pool.append(spatial)
    _music = AudioStreamPlayer.new()
    _music.name = "Music"
    _music.bus = "Master"
    _music.volume_db = music_volume_db
    add_child(_music)
    _ready_done = true

func _load_streams() -> void:
    for sound_name in SFX_NAMES:
        var loaded := _load_recorded_variants(sound_name)
        if loaded != null:
            _streams[sound_name] = loaded
            continue
        var generated_path: String = GENERATED_DIR + sound_name + ".wav"
        if ResourceLoader.exists(generated_path):
            var generated := load(generated_path) as AudioStream
            if generated != null:
                _streams[sound_name] = generated
    # Any key still missing gets a runtime-synthesized placeholder so that
    # play() never fails silently.
    for sound_name in SFX_NAMES:
        if _streams.has(sound_name):
            continue
        var synthesized := _synthesize(sound_name)
        if synthesized != null:
            _streams[sound_name] = synthesized
            _generated[sound_name] = true
    for track_key in MUSIC_TRACKS:
        var basename: String = MUSIC_TRACKS[track_key]
        var music_stream := _load_music_stream(basename)
        if music_stream != null:
            _streams["music_" + track_key] = music_stream
    var loaded_boss_streams: Dictionary = {}
    for boss_key in BOSS_MUSIC.keys():
        var boss_basename: String = BOSS_MUSIC[boss_key]
        if not loaded_boss_streams.has(boss_basename):
            loaded_boss_streams[boss_basename] = _load_music_stream(boss_basename)
        var boss_stream = loaded_boss_streams[boss_basename]
        if boss_stream != null:
            _streams["boss_music:" + str(boss_key)] = boss_stream

## Prefer recorded takes. OGG is checked before WAV because the shipped CC0
## impact pack is OGG Vorbis; the synthesized fallbacks stay as WAV.
func _load_recorded_variants(sound_name: String) -> AudioStream:
    var takes: Array[AudioStream] = []
    for index in range(1, 7):
        var suffix := "_%02d" % index
        for extension in [".ogg", ".wav"]:
            var variant_path: String = SFX_DIR + sound_name + suffix + extension
            if not ResourceLoader.exists(variant_path):
                continue
            var variant := load(variant_path) as AudioStream
            if variant != null:
                takes.append(variant)
            break
    for extension in [".ogg", ".wav"]:
        var base_path: String = SFX_DIR + sound_name + extension
        if not ResourceLoader.exists(base_path):
            continue
        var base := load(base_path) as AudioStream
        if base == null:
            continue
        if takes.is_empty():
            return base
        _variants[sound_name] = takes
        return base
    if not takes.is_empty():
        _variants[sound_name] = takes
        return takes[0]
    return null

func _pick_stream(sound_name: String) -> AudioStream:
    if _variants.has(sound_name):
        var takes: Array = _variants[sound_name]
        if not takes.is_empty():
            return takes[randi() % takes.size()]
    return _streams.get(sound_name, null) as AudioStream

func _load_music_stream(basename: String) -> AudioStream:
    var path: String = SFX_DIR + basename + ".wav"
    if not ResourceLoader.exists(path):
        path = MUSIC_DIR + basename + ".wav"
        if not ResourceLoader.exists(path):
            return null
    var stream := load(path) as AudioStream
    if stream == null:
        return null
    if stream is AudioStreamWAV:
        var wav := stream as AudioStreamWAV
        var bytes_per_frame: int = 4 if wav.stereo else 2
        wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
        wav.loop_begin = 0
        wav.loop_end = int(wav.data.size() / bytes_per_frame)
    return stream

## Runtime synthesis for placeholder SFX. Produces a short mono 22050Hz
## waveform with a decaying envelope so the key is audible instead of silent.
func _synthesize(sound_name: String) -> AudioStreamWAV:
    var spec: Dictionary = SYNTH_SPECS.get(sound_name, {})
    if spec.is_empty():
        # Generic blip so an unknown key still resolves to something audible.
        spec = {"duration": 0.18, "hz": 440.0, "end_hz": 330.0, "wave": "sine", "decay": 8.0}
    var sample_rate: int = 22050
    var duration: float = float(spec.get("duration", 0.2))
    var frames: int = int(sample_rate * duration)
    var data := PackedByteArray()
    data.resize(frames * 2)
    var base_hz: float = float(spec.get("hz", 440.0))
    var end_hz: float = float(spec.get("end_hz", base_hz))
    var noise_mix: float = float(spec.get("noise", 0.0))
    var wave: String = str(spec.get("wave", "sine"))
    var decay: float = float(spec.get("decay", 6.0))
    var phase := 0.0
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(sound_name)
    for index in range(frames):
        var progress := float(index) / maxf(float(frames - 1), 1.0)
        var freq: float = lerpf(base_hz, end_hz, progress)
        phase += TAU * freq / float(sample_rate)
        var value := 0.0
        match wave:
            "square":
                value = 1.0 if sin(phase) >= 0.0 else -1.0
            "saw":
                value = fposmod(phase / TAU, 1.0) * 2.0 - 1.0
            "triangle":
                value = asin(sin(phase)) * (2.0 / PI)
            _:
                value = sin(phase)
        if noise_mix > 0.0:
            value = lerpf(value, rng.randf_range(-1.0, 1.0), noise_mix)
        var envelope: float = exp(-decay * progress)
        var sample_value := int(clampf(value * envelope, -1.0, 1.0) * 32000.0)
        data.encode_s16(index * 2, sample_value)
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = data
    return stream

## Synthesis recipes per key. These are placeholders until real samples land.
const SYNTH_SPECS := {
    "level_up": {"duration": 0.55, "hz": 523.25, "end_hz": 1046.5, "wave": "triangle", "decay": 3.0},
    "revive": {"duration": 0.5, "hz": 392.0, "end_hz": 784.0, "wave": "sine", "decay": 4.0},
    "talisman": {"duration": 0.3, "hz": 880.0, "end_hz": 1320.0, "wave": "triangle", "decay": 7.0},
    "skill_cast": {"duration": 0.32, "hz": 320.0, "end_hz": 960.0, "wave": "saw", "decay": 6.0, "noise": 0.15},
    "ultimate_cast": {"duration": 0.7, "hz": 110.0, "end_hz": 880.0, "wave": "saw", "decay": 3.5, "noise": 0.25},
    "ui_denied": {"duration": 0.14, "hz": 196.0, "end_hz": 147.0, "wave": "square", "decay": 9.0},
    "combo": {"duration": 0.12, "hz": 1200.0, "end_hz": 1600.0, "wave": "square", "decay": 9.0},
    "guard": {"duration": 0.18, "hz": 220.0, "end_hz": 160.0, "wave": "square", "decay": 8.0, "noise": 0.3},
    "land": {"duration": 0.16, "hz": 140.0, "end_hz": 70.0, "wave": "sine", "decay": 8.0, "noise": 0.4},
    "stagger": {"duration": 0.28, "hz": 520.0, "end_hz": 180.0, "wave": "triangle", "decay": 6.0},
    "low_health": {"duration": 0.9, "hz": 160.0, "end_hz": 120.0, "wave": "square", "decay": 2.0},
    "wave_clear": {"duration": 0.8, "hz": 659.25, "end_hz": 987.77, "wave": "triangle", "decay": 2.6},
}

func play(sound_name: String, volume_offset: float = 0.0, pitch: float = 1.0) -> void:
    if not _ready_done:
        return
    if not _streams.has(sound_name):
        # Last-resort fallback: never fail silently.
        var fallback := _synthesize("hit")
        if fallback == null:
            return
        _streams[sound_name] = fallback
    var now := Time.get_ticks_msec()
    var last: int = int(_last_played.get(sound_name, -1000))
    if now - last < RETRIGGER_GUARD_MS:
        return
    _last_played[sound_name] = now
    var player := _pool[_index]
    _index = (_index + 1) % _pool.size()
    player.stream = _pick_stream(sound_name)
    player.volume_db = sfx_volume_db + volume_offset + float(category_offset_db.get(category_of(sound_name), 0.0))
    player.pitch_scale = clampf(pitch * randf_range(0.96, 1.05), 0.5, 2.0)
    player.play()

func play_varied(sound_name: String, volume_offset: float = 0.0) -> void:
    play(sound_name, volume_offset, randf_range(0.94, 1.08))

## Positional variant used by impact effects. The player is placed relative to
## the 2D camera centre so a hit on the left edge pans left and a hit on the
## right edge pans right, even though AudioDirector itself is a plain Node.
func play_at(
    sound_name: String,
    world_position: Vector2,
    volume_offset: float = 0.0,
    pitch: float = 1.0
) -> void:
    if not _ready_done or _spatial_pool.is_empty():
        play(sound_name, volume_offset, pitch)
        return
    if not _streams.has(sound_name):
        var fallback := _synthesize("hit")
        if fallback == null:
            return
        _streams[sound_name] = fallback
    var guard_key := "spatial:" + sound_name
    var now := Time.get_ticks_msec()
    var last: int = int(_last_played.get(guard_key, -1000))
    if now - last < RETRIGGER_GUARD_MS:
        return
    _last_played[guard_key] = now
    var player := _spatial_pool[_spatial_index]
    _spatial_index = (_spatial_index + 1) % _spatial_pool.size()
    player.stream = _pick_stream(sound_name)
    player.volume_db = sfx_volume_db + volume_offset + float(category_offset_db.get(category_of(sound_name), 0.0))
    player.pitch_scale = clampf(pitch * randf_range(0.95, 1.06), 0.4, 2.0)
    var listener := _listener_center()
    var offset := world_position - listener
    offset.x = clampf(offset.x, -1600.0, 1600.0)
    offset.y = clampf(offset.y, -900.0, 900.0)
    player.global_position = listener + offset
    player.play()

func _listener_center() -> Vector2:
    var viewport := get_viewport()
    if viewport == null:
        return Vector2.ZERO
    var camera := viewport.get_camera_2d()
    if camera != null:
        return camera.get_screen_center_position()
    return viewport.get_visible_rect().size * 0.5

## Exposed for smoke tests: the spatial pool must exist and stay bounded.
func get_spatial_player_count() -> int:
    return _spatial_pool.size()

## Sound keys are grouped so the mix can be trimmed per family.
func category_of(sound_name: String) -> String:
    if sound_name.begins_with("ui_") or sound_name == "node_enter":
        return "ui"
    if sound_name.begins_with("coin") or sound_name in ["gold_pickup", "pickup", "chest", "chest_open", "rare_pickup", "item"]:
        return "pickup"
    if sound_name.begins_with("boss_") or sound_name.begins_with("player_death") or sound_name == "death":
        return "voice"
    return "combat"

func set_category_offset(category: String, value_db: float) -> void:
    category_offset_db[category] = value_db

func play_music(track: String = "battle") -> void:
    if not _ready_done or _music == null:
        return
    if _track_muted:
        return
    if _music.playing and _music.get_meta("track", "") == track:
        return
    var key := "music_" + track
    if not _streams.has(key):
        var music_stream := _synthesize_music(track)
        if music_stream == null:
            return
        _streams[key] = music_stream
    _music.stream = _streams[key]
    _music.set_meta("track", track)
    _music.volume_db = music_volume_db
    _music.play()

func _resolve_boss_music_id(chapter_or_boss: String, boss_id: String = "") -> String:
    if boss_id != "" and BOSS_MUSIC.has(boss_id):
        return boss_id
    if BOSS_MUSIC.has(chapter_or_boss):
        return chapter_or_boss
    if CHAPTER_BOSS_MUSIC.has(chapter_or_boss):
        return str(CHAPTER_BOSS_MUSIC[chapter_or_boss])
    return ""

## Plays a boss-specific bed. Pass a chapter id (resolved through the chapter
## table) or a boss id, optionally both. Falls back to the generic boss track.
func play_boss_music(chapter_or_boss: String = "", boss_id: String = "") -> void:
    if not _ready_done or _music == null:
        return
    if _track_muted:
        return
    var resolved := _resolve_boss_music_id(chapter_or_boss, boss_id)
    var track_key := "boss"
    var stream: AudioStream = null
    if resolved != "":
        var key := "boss_music:" + resolved
        if _streams.has(key):
            stream = _streams[key] as AudioStream
            track_key = "boss_" + resolved
    if stream == null:
        stream = _streams.get("music_boss", null) as AudioStream
    if stream == null:
        stream = _synthesize_music("boss")
        if stream == null:
            return
        _streams["music_boss"] = stream
    if _music.playing and str(_music.get_meta("track", "")) == track_key:
        return
    _music.stream = stream
    _music.set_meta("track", track_key)
    _music.volume_db = music_volume_db
    _music.play()

func get_current_music_track() -> String:
    if _music == null:
        return ""
    return str(_music.get_meta("track", ""))

func has_boss_music(boss_id: String) -> bool:
    return _streams.has("boss_music:" + boss_id)

## Mutes music without forgetting the current track, so the same bed can be
## resumed after a pause overlay.
func pause_music() -> void:
    _track_muted = true
    if _music != null:
        _music.stop()

func resume_music() -> void:
    _track_muted = false
    if _music == null or not _music.stream:
        return
    if not _music.playing:
        _music.play()

## Looping placeholder bed so play_music() always has something to play.
func _synthesize_music(track: String) -> AudioStreamWAV:
    var sample_rate: int = 22050
    var seconds: float = 4.0
    var frames: int = int(sample_rate * seconds)
    var data := PackedByteArray()
    data.resize(frames * 2)
    var root: float = 220.0 if track == "battle" else 174.61
    var phase := 0.0
    var rng := RandomNumberGenerator.new()
    rng.seed = hash(track)
    for index in range(frames):
        var progress := float(index) / maxf(float(frames - 1), 1.0)
        var freq: float = root * (1.0 + 0.01 * sin(progress * TAU * 2.0))
        phase += TAU * freq / float(sample_rate)
        var value := sin(phase) * 0.5 + sin(phase * 1.5) * 0.2 + rng.randf_range(-1.0, 1.0) * 0.06
        # Fade the loop seam so the placeholder bed does not click.
        var seam: float = minf(progress / 0.02, (1.0 - progress) / 0.02)
        var sample_value := int(clampf(value * clampf(seam, 0.0, 1.0), -1.0, 1.0) * 26000.0)
        data.encode_s16(index * 2, sample_value)
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    stream.loop_begin = 0
    stream.loop_end = frames
    stream.data = data
    return stream

func stop_music() -> void:
    if _music != null:
        _music.stop()

func set_music_volume(value_db: float) -> void:
    music_volume_db = value_db
    if _music != null:
        _music.volume_db = value_db

func set_sfx_volume(value_db: float) -> void:
    sfx_volume_db = value_db

func has_sound(sound_name: String) -> bool:
    return _streams.has(sound_name)

## Returns the resolved stream for a key, or null when unknown.
func get_stream(sound_name: String) -> AudioStream:
    if not _streams.has(sound_name):
        return null
    return _streams[sound_name] as AudioStream

func get_sound_names() -> Array:
    return _streams.keys()

## True when the key has no real sample and is backed by a synthesized
## placeholder. Used by the smoke test to report real coverage.
func is_generated(sound_name: String) -> bool:
    return _generated.has(sound_name)

## All keys the director promises to resolve.
func get_declared_names() -> Array:
    return SFX_NAMES.duplicate()
