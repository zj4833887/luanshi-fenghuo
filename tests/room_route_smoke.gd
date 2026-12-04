extends Node

## End-to-end acceptance for branching room exploration: actually play a level
## from the entry room to the boss room by killing every wave and walking
## through gates, and assert the route really branched (two different doors were
## available at some point) instead of being a single corridor.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    Progression.unlocked_chapters = ["chapter1", "chapter2", "chapter3", "chapter4",
        "chapter5", "hidden_nazhong", "hidden_beimang"]
    Progression.chapter_layer_progress.clear()
    GameState.selected_character = "guanyu"
    if GameState.run_seed == 0:
        GameState.begin_run()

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
    for _i in 3:
        await get_tree().physics_frame

    var player: Node = scene.get("player")
    var director: Node = scene.get_node_or_null("WaveDirector")
    var rooms: Node = scene.get("room_manager")
    _check("player_present", player != null)
    _check("director_present", director != null)
    _check("room_manager_present", rooms != null)
    if player == null or director == null or rooms == null:
        _finish()
        return

    player.set("maximum_health", 99999)
    player.set("current_health", 99999)

    var route: Array = [int(rooms.get("current_node_id"))]
    var doors_seen: Array = []
    var branched := false
    var guard := 0
    while guard < 8000:
        guard += 1
        if bool(scene.get("_finished")):
            break

        for enemy in get_tree().get_nodes_in_group("enemies"):
            if enemy == null or not is_instance_valid(enemy):
                continue
            if int(enemy.get("current_health")) <= 0:
                continue
            if enemy.has_method("receive_authority_damage"):
                enemy.call("receive_authority_damage", 100000, player.global_position)
        if str(director.call("get_phase")) == "boss":
            var boss: Node = scene.get("_boss_node")
            if boss != null and is_instance_valid(boss):
                boss.call("receive_authority_damage", 100000, player.global_position)

        if not bool(rooms.get("is_transitioning")):
            var targets: Array = rooms.call("door_targets")
            if not targets.is_empty():
                doors_seen.append(targets.size())
                if targets.size() >= 2:
                    branched = true
                # Walk the furthest-indexed door so the route actually varies.
                var chosen := int(targets[targets.size() - 1])
                rooms.call("enter_node", chosen)
                var settle := 0
                while settle < 120 and bool(rooms.get("is_transitioning")):
                    await get_tree().physics_frame
                    settle += 1
                var now_id := int(rooms.get("current_node_id"))
                if route.is_empty() or int(route[route.size() - 1]) != now_id:
                    route.append(now_id)
                continue
        await get_tree().physics_frame

    _check("level_finished", bool(scene.get("_finished")))
    _check("route_has_multiple_rooms", route.size() >= 3)
    _check("route_visited_distinct_nodes", _distinct(route).size() == route.size())
    _check("player_had_a_branch_choice", branched)
    _check("reached_boss_or_exit", str(rooms.call("current_node")) != ""
        and bool(rooms.call("is_last_room")))

    var visited: Array = rooms.call("visited_nodes")
    _check("visited_matches_route", visited.size() == route.size())
    _check("wave_director_done", str(director.call("get_phase")) == "done")
    var result_screen: Node = scene.get("result_screen")
    _check("result_screen_shown", result_screen != null and bool(result_screen.get("visible")))

    print("INFO route=%s doors=%s guard=%d" % [str(route), str(doors_seen), guard])
    _finish()

func _distinct(values: Array) -> Array:
    var seen: Array = []
    for value in values:
        if not seen.has(value):
            seen.append(value)
    return seen

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
