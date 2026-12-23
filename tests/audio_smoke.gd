extends Node

## Guards the audio table: every key declared in AudioDirector.SFX_NAMES must
## resolve to a real file. Before this test existed, 11 keys were declared with no
## asset behind them, so those sounds failed silently at runtime and nobody
## noticed -- a missing hit sound just reads as "the game feels weightless".

const AudioDirectorScript := preload("res://game/scripts/audio/audio_director.gd")

const SFX_DIR := "res://assets/audio"
const MUSIC_KEYS := ["battle", "menu", "boss", "results"]

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame

    var declared: Array = AudioDirectorScript.SFX_NAMES
    _check("sfx_table_not_empty", declared.size() > 40)

    var missing: Array[String] = []
    for key in declared:
        var name := str(key)
        # AudioDirector falls back through extensions; accept any of them.
        var found := false
        for ext in [".wav", ".ogg", ".mp3"]:
            if ResourceLoader.exists("%s/%s%s" % [SFX_DIR, name, ext]):
                found = true
                break
        if not found:
            missing.append(name)

    _check("every_declared_sfx_has_a_file", missing.is_empty())
    if not missing.is_empty():
        print("MISSING SFX: %s" % str(missing))

    # Music beds are addressed by logical key, not by file name.
    var missing_music: Array[String] = []
    for key in MUSIC_KEYS:
        var file: String = "music_%s" % str(key)
        var found := false
        for ext in [".wav", ".ogg", ".mp3"]:
            if ResourceLoader.exists("%s/%s%s" % [SFX_DIR, file, ext]):
                found = true
                break
        if not found:
            missing_music.append(key)
    _check("every_music_key_has_a_file", missing_music.is_empty())
    if not missing_music.is_empty():
        print("MISSING MUSIC: %s" % str(missing_music))

    # No duplicates: a duplicated key means one of them silently shadows the other.
    var seen := {}
    var duplicates: Array[String] = []
    for key in declared:
        var name := str(key)
        if seen.has(name):
            duplicates.append(name)
        seen[name] = true
    _check("no_duplicate_sfx_keys", duplicates.is_empty())
    if not duplicates.is_empty():
        print("DUPLICATE SFX: %s" % str(duplicates))

    # The director must not crash when asked for a key that does not exist.
    var handled := true
    for key in ["__definitely_not_a_real_key__", ""]:
        AudioDirector.play(str(key))
        AudioDirector.play_varied(str(key))
    _check("unknown_key_is_safe", handled)

    # Spot-check that the previously-missing keys are loadable streams.
    for key in ["talisman", "skill_cast", "ultimate_cast", "ui_denied", "revive",
            "combo", "guard", "land", "stagger", "low_health", "wave_clear"]:
        var path := "%s/%s.wav" % [SFX_DIR, key]
        var stream := load(path) if ResourceLoader.exists(path) else null
        _check("stream_loads_%s" % key, stream != null and stream is AudioStream)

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
