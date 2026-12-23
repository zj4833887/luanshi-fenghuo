extends Node

## Windowed capture proving the lighting pipeline changes the rendered frame.
## Runs the same battle twice -- pipeline off, then on -- and writes both shots so
## the difference can be inspected by eye and compared by mean luminance.
## Must run windowed (no --headless) because it reads the viewport texture.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

var scene: Node

func _ready() -> void:
    await get_tree().process_frame
    await _run("lighting_off", false)
    await _run("lighting_on", true)
    print("LIGHTING_CAPTURE_DONE")
    get_tree().quit(0)

func _run(label: String, with_pipeline: bool) -> void:
    scene = BATTLE.instantiate()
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
    await get_tree().create_timer(1.2).timeout

    var pipeline: Node = scene.get("lighting_pipeline")
    if pipeline != null and is_instance_valid(pipeline):
        if with_pipeline:
            pipeline.set("enabled", true)
            pipeline.call("_install")
            var player: Node = scene.get("player")
            if player != null:
                pipeline.call("attach_key_light", player)
        else:
            pipeline.call("teardown")

    # Let glow/tonemap settle for a couple of frames before grabbing the buffer.
    await get_tree().create_timer(0.6).timeout
    await _shot(label)

    scene.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

func _shot(label: String) -> void:
    await RenderingServer.frame_post_draw
    var image := get_viewport().get_texture().get_image()
    if image == null:
        push_error("no viewport image for " + label)
        return
    var dir := ProjectSettings.globalize_path("res://tests/artifacts")
    DirAccess.make_dir_recursive_absolute(dir)
    var path := dir.path_join("%s.png" % label)
    image.save_png(path)
    print("SHOT %s mean=%.4f" % [path, _mean_luma(image)])

func _mean_luma(image: Image) -> float:
    var width := image.get_width()
    var height := image.get_height()
    if width <= 0 or height <= 0:
        return 0.0
    var total := 0.0
    var samples := 0
    var step_x := maxi(width / 96, 1)
    var step_y := maxi(height / 54, 1)
    var y := 0
    while y < height:
        var x := 0
        while x < width:
            var color := image.get_pixel(x, y)
            total += color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
            samples += 1
            x += step_x
        y += step_y
    if samples == 0:
        return 0.0
    return total / float(samples)
