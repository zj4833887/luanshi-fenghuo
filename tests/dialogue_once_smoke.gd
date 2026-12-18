extends Node

## Closes the show_dialogue_once crash report:
## - first trigger plays,
## - the same trigger with once_per_run=true does not repeat in the same run,
## - a new run seed or once_per_run=false plays again,
## - unknown triggers are not remembered,
## - calling before HUD is ready / after the dialogue layer is gone / after a
##   scene switch does not crash,
## - the real test_plain controller intro path still plays once per run.

const GameHUDScript := preload("res://game/scripts/game_hud.gd")
const DialogueDatabaseScript := preload("res://game/scripts/story/dialogue_database.gd")
const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const RUN_SEED_A := 917318
const RUN_SEED_B := 917319
const RUN_SEED_C := 917320

var _total: int = 0
var _failed: int = 0


func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)
    GameHUDScript._seen_dialogue_triggers.clear()
    _check("database_loaded", DialogueDatabaseScript.load_database(true))
    _check("trigger_chapter1_intro_exists",
        DialogueDatabaseScript.has_trigger("chapter1_intro"))
    _check("trigger_boss_lvbu_exists", DialogueDatabaseScript.has_trigger("boss_lvbu"))

    await _check_not_ready_hud()
    await _check_first_and_once()
    await _check_new_run_and_force()
    await _check_unknown_trigger_not_remembered()
    await _check_missing_or_freed_layer()
    await _check_rebuilt_hud_keeps_guard()
    await _check_battle_controller_intro()

    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)


func _check(label: String, condition: bool) -> void:
    _total += 1
    if condition:
        print("PASS %s" % label)
    else:
        _failed += 1
        print("FAIL %s" % label)


func _make_hud() -> CanvasLayer:
    var hud: CanvasLayer = GameHUDScript.new()
    add_child(hud)
    return hud


func _layer(hud: CanvasLayer) -> Control:
    var layer = hud.get("dialogue_layer")
    if layer == null or not is_instance_valid(layer):
        return null
    return layer as Control


func _is_playing(hud: CanvasLayer) -> bool:
    var layer := _layer(hud)
    if layer == null or not layer.has_method("is_playing"):
        return false
    return bool(layer.call("is_playing"))


func _skip(hud: CanvasLayer) -> void:
    var layer := _layer(hud)
    if layer != null and layer.has_method("skip"):
        layer.call("skip")


func _check_not_ready_hud() -> void:
    var unready: CanvasLayer = GameHUDScript.new()
    unready.show_dialogue_once("chapter1_intro", true)
    _check("call_before_ready_no_crash", true)
    unready.show_dialogue("chapter1_intro")
    _check("show_dialogue_before_ready_no_crash", true)
    unready.free()


func _check_first_and_once() -> void:
    GameState.run_seed = RUN_SEED_A
    var hud := _make_hud()
    await get_tree().process_frame
    await get_tree().process_frame
    _check("layer_built", _layer(hud) != null)
    _check("idle_before_trigger", not _is_playing(hud))

    hud.show_dialogue_once("chapter1_intro", true)
    _check("first_trigger_plays", _is_playing(hud))
    _check("first_trigger_layer_visible", _layer(hud).visible)
    _skip(hud)
    _check("skip_ends_playback", not _is_playing(hud))

    hud.show_dialogue_once("chapter1_intro", true)
    _check("second_same_run_does_not_repeat", not _is_playing(hud))

    hud.show_dialogue_once("chapter2_intro", true)
    _check("different_trigger_still_plays", _is_playing(hud))
    _skip(hud)
    hud.queue_free()
    await get_tree().process_frame


func _check_new_run_and_force() -> void:
    GameState.run_seed = RUN_SEED_B
    var hud := _make_hud()
    await get_tree().process_frame
    await get_tree().process_frame
    hud.show_dialogue_once("chapter1_intro", true)
    _check("new_run_seed_plays_again", _is_playing(hud))
    _skip(hud)

    hud.show_dialogue_once("chapter1_intro", false)
    _check("once_per_run_false_plays_again", _is_playing(hud))
    _skip(hud)
    hud.show_dialogue_once("chapter1_intro", false)
    _check("once_per_run_false_repeats", _is_playing(hud))
    _skip(hud)
    hud.queue_free()
    await get_tree().process_frame


func _check_unknown_trigger_not_remembered() -> void:
    GameState.run_seed = RUN_SEED_A
    var hud := _make_hud()
    await get_tree().process_frame
    await get_tree().process_frame
    hud.show_dialogue_once("__missing_trigger__", true)
    _check("unknown_trigger_not_playing", not _is_playing(hud))
    var seen_key := "%d:__missing_trigger__" % RUN_SEED_A
    _check("unknown_trigger_not_marked_seen",
        not GameHUDScript._seen_dialogue_triggers.has(seen_key))
    hud.queue_free()
    await get_tree().process_frame


func _check_missing_or_freed_layer() -> void:
    GameState.run_seed = RUN_SEED_C
    var hud := _make_hud()
    await get_tree().process_frame
    await get_tree().process_frame
    var layer := _layer(hud)
    _check("layer_present_for_freed_check", layer != null)
    if layer != null:
        layer.free()
    hud.set("dialogue_layer", null)
    hud.show_dialogue_once("chapter1_intro", true)
    hud.show_dialogue("chapter1_intro")
    _check("call_after_layer_freed_no_crash", not _is_playing(hud))
    _check("call_after_layer_freed_not_marked",
        not GameHUDScript._seen_dialogue_triggers.has("%d:chapter1_intro" % RUN_SEED_C))
    hud.queue_free()
    await get_tree().process_frame

    var hud2 := _make_hud()
    await get_tree().process_frame
    await get_tree().process_frame
    var stale_layer := _layer(hud2)
    hud2.set("dialogue_layer", null)
    _check("stale_layer_reference_ignored", stale_layer != null and not _is_playing(hud2))
    hud2.show_dialogue_once("chapter1_intro", true)
    _check("stale_layer_call_no_crash", true)
    hud2.queue_free()
    await get_tree().process_frame


func _check_rebuilt_hud_keeps_guard() -> void:
    GameState.run_seed = RUN_SEED_A
    GameHUDScript._seen_dialogue_triggers.clear()
    var first := _make_hud()
    await get_tree().process_frame
    await get_tree().process_frame
    first.show_dialogue_once("chapter1_intro", true)
    _check("rebuilt_first_hud_plays", _is_playing(first))
    _skip(first)
    first.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

    var second := _make_hud()
    await get_tree().process_frame
    await get_tree().process_frame
    second.show_dialogue_once("chapter1_intro", true)
    _check("rebuilt_second_hud_does_not_replay", not _is_playing(second))
    second.queue_free()
    await get_tree().process_frame


func _check_battle_controller_intro() -> void:
    GameHUDScript._seen_dialogue_triggers.clear()
    GameState.run_seed = RUN_SEED_A
    GameState.selected_character = "guanyu"
    Progression.unlocked_chapters = ["chapter1"]

    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().process_frame

    var spawner := scene.get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.set_physics_process(false)
        spawner.set_process(false)
    var intro_seen := GameHUDScript._seen_dialogue_triggers.has(
        "%d:chapter1_intro" % RUN_SEED_A)
    var hud: Node = scene.get_node_or_null("HUD")
    var intro_playing := false
    if hud != null:
        var layer = hud.get("dialogue_layer")
        if layer != null and is_instance_valid(layer):
            intro_playing = bool(layer.call("is_playing"))
            layer.call("skip")
    _check("controller_intro_triggered", intro_seen or intro_playing)
    _check("controller_hud_ready", hud != null and _layer(hud as CanvasLayer) != null)

    if hud != null:
        hud.call("show_dialogue_once", "chapter1_intro", true)
        var layer_after = hud.get("dialogue_layer")
        var playing_after := false
        if layer_after != null and is_instance_valid(layer_after):
            playing_after = bool(layer_after.call("is_playing"))
        _check("controller_repeat_suppressed", not playing_after)

    get_tree().current_scene = null
    scene.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

    # Reloading the same level in the same run must neither crash nor replay.
    GameState.run_seed = RUN_SEED_A
    var scene2 := BATTLE.instantiate()
    scene2.set("chapter_id", "chapter1")
    scene2.set("level_id", "c1_camp")
    scene2.set("level_type", "battle")
    scene2.set("objective_type", "survive")
    scene2.set("is_boss_level", false)
    scene2.set("difficulty", 1)
    scene2.set("selected_character", "guanyu")
    get_tree().root.add_child(scene2)
    get_tree().current_scene = scene2
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().process_frame
    var spawner2 := scene2.get_node_or_null("EnemySpawner")
    if spawner2 != null:
        spawner2.set_physics_process(false)
        spawner2.set_process(false)
    var hud2: Node = scene2.get_node_or_null("HUD")
    var replaying := false
    if hud2 != null:
        var layer2 = hud2.get("dialogue_layer")
        if layer2 != null and is_instance_valid(layer2):
            replaying = bool(layer2.call("is_playing"))
            layer2.call("skip")
    _check("controller_scene_switch_no_replay", not replaying)
    _check("controller_scene_switch_no_crash", hud2 != null)

    get_tree().current_scene = null
    scene2.queue_free()
    await get_tree().process_frame
