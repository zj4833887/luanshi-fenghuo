extends Node

## Measures the cost of shadow-casting 2D lights so the default is chosen from
## data instead of a guess. Runs the same battle scene with key-light shadows off
## then on, and reports mean frame time over a fixed window.
##
## Windowed only (reads real frame timings); headless has no GPU work to measure.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

const WARMUP_FRAMES := 30
const SAMPLE_FRAMES := 120

func _ready() -> void:
    await get_tree().process_frame
    # VSync pins frame delivery to the monitor's refresh rate, so timing frames
    # measures the display, not the renderer -- the numbers become meaningless the
    # moment project.godot enables it. Turn it off for the measurement only.
    var previous_vsync := DisplayServer.window_get_vsync_mode()
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0
    await get_tree().process_frame

    var off := await _measure("shadows_off", false)
    var on := await _measure("shadows_on", true)

    DisplayServer.window_set_vsync_mode(previous_vsync)
    Engine.max_fps = 120

    if off <= 0.0 or on <= 0.0:
        print("BENCH invalid")
        get_tree().quit(1)
        return
    var overhead := (on - off) / off * 100.0
    print("BENCH shadows_off=%.3fms shadows_on=%.3fms overhead=%+.1f%%" % [off, on, overhead])
    # Keep shadows on by default unless they cost more than a frame's headroom at
    # 60fps (16.67ms). 2ms is the ceiling worth paying for the visual gain.
    print("BENCH verdict=%s" % ("keep" if (on - off) <= 2.0 else "disable"))
    get_tree().quit(0)

func _measure(label: String, shadows: bool) -> float:
    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    scene.set("run_seed", 2026)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().create_timer(1.0).timeout

    var pipeline: Node = scene.get("lighting_pipeline")
    if pipeline == null or not is_instance_valid(pipeline):
        scene.queue_free()
        await get_tree().process_frame
        return 0.0
    pipeline.set("key_light_shadows", shadows)
    # Rebuild the lights so the new shadow flag takes effect.
    pipeline.call("teardown")
    pipeline.call("_install")
    var player: Node = scene.get("player")
    if player != null:
        pipeline.call("attach_key_light", player)

    for _i in WARMUP_FRAMES:
        await get_tree().process_frame

    var start := Time.get_ticks_usec()
    for _i in SAMPLE_FRAMES:
        await get_tree().process_frame
    var elapsed_usec := Time.get_ticks_usec() - start
    var ms := float(elapsed_usec) / 1000.0 / float(SAMPLE_FRAMES)
    print("BENCH %s=%.3fms occluders=%d" % [label, ms, _count_occluders(scene)])

    scene.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame
    return ms

func _count_occluders(root: Node) -> int:
    var total := 0
    for child in root.get_children():
        if child is LightOccluder2D:
            total += 1
        total += _count_occluders(child)
    return total
