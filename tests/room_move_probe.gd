extends Node

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

func _ready() -> void:
    print("STEP ready entered")
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)
    print("STEP reparented")
    if DisplayServer.get_name() == "headless":
        print("RESULT skipped_headless=1")
        get_tree().quit(0)
        return

    GameState.selected_character = "guanyu"
    if GameState.run_seed == 0:
        GameState.begin_run()
    print("STEP state ready")
    var scene := BATTLE.instantiate()
    print("STEP instantiated")
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    print("STEP scene added")
    await get_tree().physics_frame
    await get_tree().physics_frame

    var player: Node = scene.get("player")
    print("STEP player=", player)
    print("DIAG start pos=", player.global_position, " floor=", player.is_on_floor())
    var start: Vector2 = player.global_position

    _hold(KEY_D, true)
    await _wait_axis("move_left", "move_right", 0.5, 0.5)
    for i in range(30):
        await get_tree().physics_frame
    _hold(KEY_D, false)
    await get_tree().physics_frame
    print("DIAG after D dx=", player.global_position.x - start.x, " floor=", player.is_on_floor(), " pos=", player.global_position)

    var before_y: float = player.global_position.y
    _hold(KEY_W, true)
    await get_tree().physics_frame
    await get_tree().physics_frame
    for i in range(30):
        await get_tree().physics_frame
    _hold(KEY_W, false)
    await get_tree().physics_frame
    print("DIAG after W depth=", player.get("depth_offset"), " dy=", player.global_position.y - before_y)

    var failed := 0
    if absf(player.global_position.x - start.x) < 24.0:
        failed += 1
        print("FAIL move_right")
    if absf(float(player.get("depth_offset"))) < 5.0:
        failed += 1
        print("FAIL move_up_depth")
    print("RESULT failed=%d" % failed)
    get_tree().quit(0 if failed == 0 else 1)

func _hold(key: int, pressed: bool) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = key
    event.keycode = key
    event.pressed = pressed
    Input.parse_input_event(event)

func _wait_axis(neg: String, pos: String, target: float, timeout: float) -> void:
    var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
    while Time.get_ticks_msec() < deadline:
        if Input.get_axis(neg, pos) >= target:
            return
        await get_tree().physics_frame
