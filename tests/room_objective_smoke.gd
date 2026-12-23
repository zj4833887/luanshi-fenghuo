extends Node

## Regression for room-mode objective levels (斩将): the finale must still be a
## combat room that plays the last authored wave, and an open objective must not
## be skipped just because the room's wave is dead. The 斩将 general also has to
## follow the player between rooms instead of being stranded on the old floor.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter2")
    scene.set("level_id", "c2_hulao")
    scene.set("level_type", "battle")
    scene.set("objective_type", "kill_general")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 2)
    scene.set("selected_character", "guanyu")
    scene.set("run_seed", 4242)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    for _i in 5:
        await get_tree().physics_frame

    var player: Node = scene.get("player")
    var director: Node = scene.get("wave_director")
    var rooms: Node = scene.get("room_manager")
    _check("room_manager_present", rooms != null)
    if player == null or director == null or rooms == null:
        _finish()
        return
    player.set("maximum_health", 99999)
    player.set("current_health", 99999)

    var guard := 0
    var finale_entered := false
    var finale_started_wave := false
    var cleared_while_general_alive := false
    var general_in_finale := false
    while guard < 6000:
        guard += 1
        if bool(scene.get("_finished")):
            break
        _hurt_wave_enemies(scene, player)

        if not bool(rooms.get("is_transitioning")):
            var targets: Array = rooms.call("door_targets")
            if not targets.is_empty():
                rooms.call("enter_node", int(targets[targets.size() - 1]))
                var settle := 0
                while settle < 120 and bool(rooms.get("is_transitioning")):
                    await get_tree().physics_frame
                    settle += 1
                continue

        if bool(rooms.call("is_last_room")) and not finale_entered:
            finale_entered = true
            _check("finale_is_finale_node", int(rooms.get("current_node_id")) == 3)
            _check("finale_is_combat_room",
                str(rooms.call("current_node").get("kind")) == "battle")
            finale_started_wave = str(director.call("get_phase")) in ["delay", "spawning", "waiting"]
            _check("finale_starts_a_wave", finale_started_wave)

            var wait := 0
            while wait < 300 and str(director.call("get_phase")) != "waiting_room":
                _hurt_wave_enemies(scene, player)
                await get_tree().physics_frame
                wait += 1

            var general = scene.get("_general_node")
            general_in_finale = general != null and is_instance_valid(general)
            _check("general_survives_into_finale", general_in_finale)
            if general_in_finale:
                var bounds: Vector2 = rooms.call("current_bounds")
                var floor_y := float(rooms.call("current_room_y")) + 670.0
                _check("general_inside_finale_bounds",
                    general.global_position.x >= bounds.x and general.global_position.x <= bounds.y)
                _check("general_on_the_floor", absf(general.global_position.y - (floor_y - 60.0)) < 220.0)
                _check("general_objective_still_open", bool(scene.get("_general_alive")))

            cleared_while_general_alive = not bool(scene.get("_finished")) \
                and not bool(scene.get("result_screen").visible)
            _check("no_finish_before_general_dies", cleared_while_general_alive)

            if general_in_finale:
                general.call("receive_authority_damage", 100000, player.global_position)
            await get_tree().create_timer(0.6).timeout
            break
        await get_tree().physics_frame

    _check("reached_finale", finale_entered)
    _check("level_finished_after_kill", bool(scene.get("_finished")))
    _check("result_screen_shown", bool(scene.get("result_screen").visible))
    print("INFO guard=%d" % guard)
    _finish()

func _hurt_wave_enemies(scene: Node, player: Node) -> void:
    var general = scene.get("_general_node")
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if enemy == null or not is_instance_valid(enemy) or enemy == general:
            continue
        if int(enemy.get("current_health")) <= 0:
            continue
        enemy.call("receive_authority_damage", 100000, player.global_position)

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
