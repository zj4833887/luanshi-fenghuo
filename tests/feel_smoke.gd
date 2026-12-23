extends Node

## Smoke test for the "game feel" lane: audio key coverage, keyboard +
## gamepad input bindings, and impact VFX lifecycle.

const VfxDirector := preload("res://game/scripts/vfx/vfx_director.gd")

const VFX_SCENES := {
    "hit_flash": "res://game/scenes/vfx/hit_flash.tscn",
    "hit_stop_flash": "res://game/scenes/vfx/hit_stop_flash.tscn",
    "crit_shockwave": "res://game/scenes/vfx/crit_shockwave.tscn",
    "kill_smoke": "res://game/scenes/vfx/kill_smoke.tscn",
    "hit_effect": "res://game/scenes/vfx/hit_effect.tscn",
    "death_effect": "res://game/scenes/vfx/death_effect.tscn",
    "damage_number": "res://game/scenes/vfx/damage_number.tscn",
    "skill_slash": "res://game/scenes/vfx/skill_slash.tscn",
    "ultimate_slash": "res://game/scenes/vfx/ultimate_slash.tscn",
}

## Every gameplay action must work on keyboard *and* on a gamepad.
const REQUIRED_ACTIONS := [
    "move_left", "move_right", "jump", "attack", "dash", "skill", "ultimate",
    "talisman", "revive", "move_up", "move_down",
    "skill_1", "skill_2", "skill_3", "skill_4",
]

const CLEANUP_WINDOW := 0.6

var checks: Array[String] = []
var failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    _test_audio_keys()
    _test_input_bindings()
    await _test_vfx_lifecycle()
    _test_vfx_director()
    _finish()

## --- audio ----------------------------------------------------------------

func _test_audio_keys() -> void:
    var declared: Array = AudioDirector.get_declared_names()
    _check("audio_declared_nonempty", declared.size() > 0)
    print("AUDIO_DECLARED=%d" % declared.size())

    var resolved := 0
    var generated := 0
    var shipped := 0
    for key in declared:
        var name := str(key)
        var loaded := _load_stream(name)
        _check("audio_key:%s" % name, loaded != null and _stream_has_data(loaded))
        if loaded != null:
            resolved += 1
            if AudioDirector.is_generated(name):
                generated += 1
            else:
                shipped += 1
    print("AUDIO_RESOLVED=%d SHIPPED=%d GENERATED=%d" % [resolved, shipped, generated])
    _check("audio_all_resolved", resolved == declared.size())

    # Every key the game actually calls must exist in the director.
    for key in _referenced_sound_keys():
        _check("audio_referenced:%s" % key, AudioDirector.has_sound(key))

    # play() must never fail silently, even for an unknown key.
    AudioDirector.play("__unknown_feel_smoke__")
    _check("audio_unknown_key_no_crash", AudioDirector.has_sound("__unknown_feel_smoke__"))
    for key in declared:
        AudioDirector.play(str(key))
    _check("audio_play_all_keys_no_crash", true)

func _load_stream(name: String) -> AudioStream:
    var from_director := AudioDirector.get_stream(name)
    if from_director != null:
        return from_director
    var path := "res://assets/audio/%s.wav" % name
    if ResourceLoader.exists(path):
        var direct := load(path) as AudioStream
        if direct != null:
            return direct
    var generated_path := "res://assets/audio/generated/%s.wav" % name
    if ResourceLoader.exists(generated_path):
        return load(generated_path) as AudioStream
    return null

func _stream_has_data(stream: AudioStream) -> bool:
    if stream == null:
        return false
    if stream is AudioStreamWAV:
        var wav := stream as AudioStreamWAV
        return wav.data.size() > 0
    if stream is AudioStreamGenerator:
        return true
    return true

## Sound keys referenced from gameplay code. Scanned from the script sources so
## that keys added by other lanes are covered automatically.
func _referenced_sound_keys() -> Array:
    var keys := {}
    for script_path in _gameplay_scripts():
        var file := FileAccess.open(script_path, FileAccess.READ)
        if file == null:
            continue
        var text := file.get_as_text()
        var regex := RegEx.new()
        regex.compile("AudioDirector\\.(?:play|play_varied)\\(\\s*\"([A-Za-z0-9_]+)\"")
        for result in regex.search_all(text):
            keys[result.get_string(1)] = true
    return keys.keys()

func _gameplay_scripts() -> Array:
    var paths := []
    var collected := _collect_scripts("res://game/scripts")
    for path in collected:
        paths.append(path)
    return paths

func _collect_scripts(directory_path: String) -> Array:
    var paths := []
    var dir := DirAccess.open(directory_path)
    if dir == null:
        return paths
    dir.list_dir_begin()
    var entry := dir.get_next()
    while entry != "":
        if entry.begins_with("."):
            entry = dir.get_next()
            continue
        var full := directory_path.path_join(entry)
        if dir.current_is_dir():
            paths.append_array(_collect_scripts(full))
        elif entry.ends_with(".gd"):
            paths.append(full)
        entry = dir.get_next()
    dir.list_dir_end()
    return paths

## --- input ----------------------------------------------------------------

func _test_input_bindings() -> void:
    var keyboard_ok := 0
    var gamepad_ok := 0
    for action in REQUIRED_ACTIONS:
        var exists := InputMap.has_action(action)
        _check("input_action_exists:%s" % action, exists)
        if not exists:
            continue
        var has_key := _has_key_event(action)
        var has_button := _has_joy_button_event(action)
        var has_axis := _has_joy_axis_event(action)
        _check("input_keyboard:%s" % action, has_key)
        _check("input_gamepad:%s" % action, has_button or has_axis)
        if has_key:
            keyboard_ok += 1
        if has_button or has_axis:
            gamepad_ok += 1
    print("INPUT_ACTIONS=%d KEYBOARD=%d GAMEPAD=%d" % [REQUIRED_ACTIONS.size(), keyboard_ok, gamepad_ok])
    _check("input_keyboard_complete", keyboard_ok == REQUIRED_ACTIONS.size())
    _check("input_gamepad_complete", gamepad_ok == REQUIRED_ACTIONS.size())

    # Deadzones must be sane (not zero, not fully blocking).
    for action in REQUIRED_ACTIONS:
        if not InputMap.has_action(action):
            continue
        var deadzone := InputMap.action_get_deadzone(action)
        _check("input_deadzone:%s" % action, deadzone > 0.0 and deadzone < 1.0)

    # Vibration profile must be configurable and clamped.
    _check("input_vibration_profile", InputSetup.vibration_weak >= 0.0 and InputSetup.vibration_strong <= 1.0)
    InputSetup.set_vibration(0.2, 0.4, 0.05)
    _check("input_vibration_settable", is_equal_approx(InputSetup.vibration_weak, 0.2) and is_equal_approx(InputSetup.vibration_strong, 0.4))
    InputSetup.vibrate(0.3, 0.6, 0.05)
    _check("input_vibration_call_safe", true)

    _test_button_conflicts()

## The core combat actions must not share a face button, otherwise one
## physical press would trigger two skills.
func _test_button_conflicts() -> void:
    var core := ["attack", "dash", "skill", "ultimate", "jump"]
    # Two deliberate aliases survive from the old layout:
    #   attack/jump  - A is context-sensitive out of combat
    #   skill/skill_1 - "skill" is legacy slot 1; player.gd checks it first and
    #                   only then falls through to the numbered slots, so a
    #                   single LB press can never cast twice.
    var allowed_overlap := {
        "attack": ["jump"], "jump": ["attack"],
        "skill": ["skill_1"], "skill_1": ["skill"],
    }
    var owner_of := {}
    var conflicts := 0
    for action in core:
        for button_index in _buttons_of(action):
            if owner_of.has(button_index):
                var previous: String = owner_of[button_index]
                var permitted: Array = allowed_overlap.get(action, [])
                if previous not in permitted:
                    conflicts += 1
            else:
                owner_of[button_index] = action
    _check("input_no_button_conflicts", conflicts == 0)
    # Every core action must be reachable on a pad button.
    for action in core:
        _check("input_pad_button:%s" % action, _buttons_of(action).size() > 0)

func _buttons_of(action: String) -> Array:
    var buttons := {}
    if not InputMap.has_action(action):
        return []
    for event in InputMap.action_get_events(action):
        if event is InputEventJoypadButton:
            buttons[event.button_index] = true
    return buttons.keys()

func _has_key_event(action: String) -> bool:
    for event in InputMap.action_get_events(action):
        if event is InputEventKey:
            return true
    return false

func _has_joy_button_event(action: String) -> bool:
    for event in InputMap.action_get_events(action):
        if event is InputEventJoypadButton:
            return true
    return false

func _has_joy_axis_event(action: String) -> bool:
    for event in InputMap.action_get_events(action):
        if event is InputEventJoypadMotion:
            return true
    return false

## --- vfx ------------------------------------------------------------------

func _test_vfx_lifecycle() -> void:
    for scene_name in VFX_SCENES.keys():
        var path := str(VFX_SCENES[scene_name])
        _check("vfx_exists:%s" % scene_name, ResourceLoader.exists(path))
        if not ResourceLoader.exists(path):
            continue
        var packed := load(path) as PackedScene
        _check("vfx_loads:%s" % scene_name, packed != null)
        if packed == null:
            continue
        var instance := packed.instantiate()
        _check("vfx_instantiates:%s" % scene_name, instance != null)
        if instance == null:
            continue
        get_tree().root.add_child(instance)
        await get_tree().process_frame
        _check("vfx_in_tree:%s" % scene_name, instance.is_inside_tree())
        var freed := await _wait_until_freed(instance, CLEANUP_WINDOW)
        _check("vfx_self_frees:%s" % scene_name, freed)

func _wait_until_freed(node: Node, timeout: float) -> bool:
    var waited := 0.0
    while waited < timeout:
        if not is_instance_valid(node):
            return true
        await get_tree().process_frame
        waited += get_process_delta_time()
    return not is_instance_valid(node)

## The public API that player.gd can call without being modified.
func _test_vfx_director() -> void:
    var host := Node2D.new()
    get_tree().root.add_child(host)
    await get_tree().process_frame

    var spawned: Array[Node] = []
    spawned.append(VfxDirector.spawn_hit_flash(host, Vector2.ZERO))
    spawned.append(VfxDirector.spawn_hit_stop_flash(host, Vector2.ZERO))
    spawned.append(VfxDirector.spawn_crit_shockwave(host, Vector2.ZERO))
    spawned.append(VfxDirector.spawn_kill_smoke(host, Vector2.ZERO))
    spawned.append(VfxDirector.spawn_hit_effect(host, Vector2.ZERO))
    spawned.append(VfxDirector.spawn_damage_number(host, Vector2.ZERO, 42))
    var all_spawned := true
    for node in spawned:
        if node == null or not node.is_inside_tree():
            all_spawned = false
    _check("vfx_director_spawns", all_spawned)

    for node in spawned:
        var freed := await _wait_until_freed(node, CLEANUP_WINDOW + 0.3)
        _check("vfx_director_frees", freed)

    # The unified impact bundle must not crash and must clean up.
    var impact_nodes_before := host.get_child_count()
    VfxDirector.impact(host, Vector2.ZERO, "crit")
    VfxDirector.impact(host, Vector2.ZERO, "kill")
    VfxDirector.impact(host, Vector2.ZERO, "hit")
    await get_tree().process_frame
    _check("vfx_director_impact_spawns", host.get_child_count() > impact_nodes_before)
    var drained := await _wait_until_count(host, 0, CLEANUP_WINDOW + 0.5)
    _check("vfx_director_impact_frees", drained)

    host.queue_free()
    await get_tree().process_frame

func _wait_until_count(parent: Node, target: int, timeout: float) -> bool:
    var waited := 0.0
    while waited < timeout:
        if parent.get_child_count() <= target:
            return true
        await get_tree().process_frame
        waited += get_process_delta_time()
    return parent.get_child_count() <= target

## --- reporting ------------------------------------------------------------

func _check(label: String, ok: bool) -> void:
    if not ok:
        failed += 1
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    var summary := " ".join(checks)
    print("RESULT total=%d failed=%d" % [checks.size(), failed])
    print("RESULT " + summary)
    get_tree().quit(1 if failed > 0 else 0)
