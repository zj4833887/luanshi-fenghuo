extends Node

const POOL_SIZE := 18
const SFX_NAMES := [
    "slash", "slash_heavy", "hit", "hit_crit", "hurt", "death", "enemy_die",
    "coin", "pickup", "chest", "jump", "dash", "ui_click", "ui_confirm",
    "boss_roar", "gate_hit", "victory", "defeat", "arrow"
]
const SFX_DIR := "res://assets/audio/"
const MUSIC_PATH := "res://assets/audio/music_battle.wav"

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _index: int = 0
var _music: AudioStreamPlayer
var master_volume_db: float = 0.0
var sfx_volume_db: float = -4.0
var music_volume_db: float = -18.0
var _ready_done: bool = false
var _last_played: Dictionary = {}

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _load_streams()
    for slot in POOL_SIZE:
        var player := AudioStreamPlayer.new()
        player.name = "Sfx_%d" % slot
        player.bus = "Master"
        add_child(player)
        _pool.append(player)
    _music = AudioStreamPlayer.new()
    _music.name = "Music"
    _music.bus = "Master"
    _music.volume_db = music_volume_db
    add_child(_music)
    _ready_done = true

func _load_streams() -> void:
    for sound_name in SFX_NAMES:
        var path: String = SFX_DIR + sound_name + ".wav"
        if ResourceLoader.exists(path):
            var stream := load(path) as AudioStream
            if stream != null:
                _streams[sound_name] = stream
    if ResourceLoader.exists(MUSIC_PATH):
        var music_stream := load(MUSIC_PATH) as AudioStreamWAV
        if music_stream != null:
            music_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
            music_stream.loop_begin = 0
            music_stream.loop_end = music_stream.data.size() / 2
            _streams["music_battle"] = music_stream

func play(sound_name: String, volume_offset: float = 0.0, pitch: float = 1.0) -> void:
    if not _ready_done or not _streams.has(sound_name):
        return
    var now := Time.get_ticks_msec()
    var last: int = int(_last_played.get(sound_name, -1000))
    if now - last < 24:
        return
    _last_played[sound_name] = now
    var player := _pool[_index]
    _index = (_index + 1) % _pool.size()
    player.stream = _streams[sound_name]
    player.volume_db = sfx_volume_db + volume_offset
    player.pitch_scale = clampf(pitch * randf_range(0.96, 1.05), 0.5, 2.0)
    player.play()

func play_varied(sound_name: String, volume_offset: float = 0.0) -> void:
    play(sound_name, volume_offset, randf_range(0.94, 1.08))

func play_music(track: String = "battle") -> void:
    if not _ready_done or _music == null:
        return
    if _music.playing and _music.get_meta("track", "") == track:
        return
    var key := "music_" + track
    if not _streams.has(key):
        return
    _music.stream = _streams[key]
    _music.set_meta("track", track)
    _music.volume_db = music_volume_db
    _music.play()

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

func get_sound_names() -> Array:
    return _streams.keys()
