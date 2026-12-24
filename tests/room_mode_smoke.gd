extends Node

## Verifies branching room exploration: the level is a graph, not a wave line.
## Clearing a room opens gates instead of auto-advancing, each gate leads to a
## different branch, and rooms sit on a 2D grid so the map is not one straight
## horizontal run.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const RoomGraph := preload("res://game/scripts/campaign/room_graph.gd")
const RoomMapPanel := preload("res://game/scripts/environment/room_map_panel.gd")

var checks: Array[String] = []
var failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    # --- graph shape, independent of the scene ---
    var graph: Dictionary = RoomGraph.build(5, true, 12345)
    _check("graph_has_nodes", graph["nodes"].size() >= 5)
    _check("graph_has_start", int(graph["start_id"]) == 0)
    _check("graph_start_kind", str(graph["nodes"][0]["kind"]) == RoomGraph.KIND_START)
    _check("graph_finale_is_boss", str(graph["nodes"][int(graph["finale_id"])]["kind"]) == RoomGraph.KIND_BOSS)
    _check("graph_start_has_two_branches", (graph["nodes"][0]["links"] as Array).size() >= 2)
    _check("graph_not_a_line", _has_multiple_columns(graph["nodes"]))
    _check("graph_all_layers_reach_finale", _all_paths_reach(graph))
    _check("graph_has_treasure_or_elite", _has_non_battle_choice(graph["nodes"]))
    _check("graph_deterministic", _same_shape(graph, RoomGraph.build(5, true, 12345)))
    _check("graph_seed_changes_layout", not _same_shape(graph, RoomGraph.build(5, true, 999)))

    # Map layout must fit the panel for every level size, not just the small one.
    _check("map_layout_fits_all_sizes", _map_layout_fits_every_size())

    # --- live scene uses the graph ---
    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    scene.set("run_seed", 4242)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().physics_frame

    var rooms: Node = scene.get("room_manager")
    _check("room_manager_created", rooms != null)
    if rooms == null:
        _finish()
        return

    var total: int = rooms.get("total_rooms")
    _check("multiple_rooms", total >= 2)
    _check("starts_at_start_node", int(rooms.get("current_node_id")) == 0)
    _check("walls_exist", scene.get_node_or_null("RoomWall_left") != null
        and scene.get_node_or_null("RoomWall_right") != null)
    _check("transition_overlay", scene.get_node_or_null("RoomTransitionLayer/Fade") != null)

    var left_wall: Node = scene.get_node_or_null("RoomWall_left")
    var palisade: Node = left_wall.get_node_or_null("Palisade") if left_wall != null else null
    _check("palisade_has_banner", palisade != null
        and palisade.get_node_or_null("Banner") != null)
    _check("palisade_has_torch", palisade != null
        and palisade.get_node_or_null("TorchLight") != null)
    _check("palisade_at_least_300px", _palisade_height(palisade) >= 300.0)

    var ground: Node = scene.get_node_or_null("Ground")
    var surface: Node = ground.get_node_or_null("SurfaceHighlight") if ground != null else null
    _check("floor_surface_highlight", surface is Polygon2D
        and (surface as Polygon2D).polygon.size() == 4)

    var player: Node = scene.get("player")
    _check("player_spawned", player != null)

    player.global_position = Vector2(700, 1200)
    await get_tree().physics_frame
    await get_tree().physics_frame
    _check("fall_rescued", player.global_position.y < 900.0)

    var bounds: Vector2 = rooms.call("current_bounds")
    var clamped: Vector2 = rooms.call("clamp_position", Vector2(bounds.y + 900.0, 500.0))
    _check("spawn_clamped_inside_room", clamped.x < bounds.y)
    _check_props_reachable(bounds)

    # --- clearing opens gates instead of teleporting the player ---
    var director: Node = scene.get("wave_director")
    _check("director_present", director != null)
    _check("director_in_manual_mode", bool(director.call("is_manual_mode")))
    _check("no_gates_before_clear", int(rooms.call("doors_open")) == 0)

    var start_node: Dictionary = rooms.call("current_node")
    var links: Array = start_node.get("links", [])
    director.wave_cleared.emit(0, total)
    await get_tree().process_frame
    await get_tree().create_timer(0.5).timeout
    _check("gates_open_after_clear", int(rooms.call("doors_open")) == links.size())
    _check("gate_count_matches_branches", int(rooms.call("doors_open")) >= 2)
    _check("player_stays_in_room_after_clear",
        player.global_position.x >= bounds.x and player.global_position.x <= bounds.y)

    var targets: Array = rooms.call("door_targets")
    _check("gates_target_branch_nodes", targets.size() >= 2 and targets.has(int(links[0])))

    # --- walking into a gate commits to that branch ---
    # Prefer the door into a lower room (column > 0). Those rooms sit 900px
    # below the entry room and used to trip the fixed-world-Y fall rescue on
    # every physics frame, which the player saw as endless up/down bouncing.
    var chosen: int = int(targets[0])
    var graph_nodes: Array = rooms.get("nodes")
    for target_id in targets:
        var target_node: Dictionary = RoomGraph.get_node(graph_nodes, int(target_id))
        if int(target_node.get("column", 0)) > 0:
            chosen = int(target_id)
            break
    rooms.call("enter_node", chosen)
    _check("transition_started", bool(rooms.get("is_transitioning")))
    await get_tree().create_timer(0.25).timeout
    var fade := scene.get_node_or_null("RoomTransitionLayer/Fade") as ColorRect
    _check("fade_covers_screen", fade != null and fade.visible and fade.color.a > 0.4)
    await get_tree().create_timer(0.7).timeout
    await get_tree().physics_frame
    _check("moved_to_chosen_branch", int(rooms.get("current_node_id")) == chosen)
    _check("gates_closed_after_enter", int(rooms.call("doors_open")) == 0)
    var new_bounds: Vector2 = rooms.call("current_bounds")
    _check("player_in_new_room", player.global_position.x >= new_bounds.x
        and player.global_position.x <= new_bounds.y)
    _check("visited_records_branch", (rooms.call("visited_nodes") as Array).has(chosen))
    _check("fade_cleared", fade != null and not fade.visible)

    # The hero has to stand on the new room's floor, not get teleported back to
    # the entry floor's height. Sample Y for a moment so a rescue loop (snap
    # up, fall, snap up again) cannot pass as a stable stand.
    var room_floor_y := float(rooms.call("current_room_y")) + 670.0
    var sampled_y: Array[float] = []
    for _i in 24:
        await get_tree().physics_frame
        sampled_y.append(player.global_position.y)
    var y_spread: float = sampled_y.max() - sampled_y.min()
    _check("player_lands_on_room_floor",
        absf(player.global_position.y - (room_floor_y - 60.0)) < 220.0)
    _check("no_fall_rescue_bounce", y_spread < 120.0)

    # Rooms can sit at different heights: the map is not one flat line.
    _check("rooms_have_vertical_spread", _room_vertical_spread(rooms) > 0.0)

    # --- branch map HUD ---
    var hud: Node = scene.get_node_or_null("HUD")
    _check("hud_present", hud != null)
    if hud != null:
        var map: Control = hud.get("room_map")
        _check("room_map_exists", map != null)
        if map != null:
            _check("room_map_visible", map.visible)
            _check("room_map_bound", map.get("rooms") == rooms)
            var layout: Dictionary = map.get("_layout")
            _check("room_map_has_layout", not layout.is_empty())
            var positions: Dictionary = layout.get("positions", {})
            _check("room_map_has_all_nodes", positions.size() == (rooms.get("nodes") as Array).size())
            # A braided map must occupy more than one horizontal slot.
            var distinct_x := {}
            for key in positions.keys():
                distinct_x[roundf((positions[key] as Vector2).x)] = true
            _check("room_map_spans_multiple_layers", distinct_x.size() >= 2)
        var chip: Panel = hud.get("room_chip")
        _check("hud_room_chip_visible", chip != null and chip.visible)

    _finish()

## Walks every authored wave count and a few seeds, asserting the map panel never
## draws outside its budget. A level with 5 waves and 3 columns per layer is the
## widest case in the shipped campaign.
func _map_layout_fits_every_size() -> bool:
    for wave_count in [2, 3, 4, 5, 6]:
        for seed_value in [1, 777, 4242]:
            var built: Dictionary = RoomGraph.build(wave_count, true, seed_value)
            var layout: Dictionary = RoomMapPanel.compute_layout(built["nodes"])
            var positions: Dictionary = layout.get("positions", {})
            if positions.size() != (built["nodes"] as Array).size():
                return false
            var cell: float = layout.get("cell", 0.0)
            if cell <= 0.0:
                return false
            for key in positions.keys():
                var p: Vector2 = positions[key]
                if not is_finite(p.x) or not is_finite(p.y):
                    return false
                if p.x - cell * 0.5 < 0.0 or p.y - cell * 0.5 < 0.0:
                    return false
                # Panel budget: 250 wide, 76 tall (see MAX_WIDTH / MAX_HEIGHT).
                if p.x + cell * 0.5 > 250.0 or p.y + cell * 0.5 > 76.0:
                    return false
    return true

func _has_multiple_columns(nodes: Array) -> bool:
    var columns := {}
    for node in nodes:
        columns[int(node.get("column", 0))] = true
    return columns.size() > 1

func _all_paths_reach(graph: Dictionary) -> bool:
    var nodes: Array = graph["nodes"]
    var finale := int(graph["finale_id"])
    for node in nodes:
        if int(node["id"]) == finale:
            continue
        if (node.get("links", []) as Array).is_empty():
            return false
    return true

func _has_non_battle_choice(nodes: Array) -> bool:
    for node in nodes:
        var kind := str(node.get("kind", ""))
        if kind == RoomGraph.KIND_TREASURE or kind == RoomGraph.KIND_ELITE:
            return true
    return false

func _same_shape(a: Dictionary, b: Dictionary) -> bool:
    var na: Array = a["nodes"]
    var nb: Array = b["nodes"]
    if na.size() != nb.size():
        return false
    for i in na.size():
        if int(na[i]["column"]) != int(nb[i]["column"]):
            return false
        if str(na[i]["kind"]) != str(nb[i]["kind"]):
            return false
    return true

func _room_vertical_spread(rooms: Node) -> float:
    var nodes: Array = rooms.get("nodes")
    var min_y := INF
    var max_y := -INF
    for node in nodes:
        var origin: Vector2 = RoomGraph.room_origin(node)
        min_y = minf(min_y, origin.y)
        max_y = maxf(max_y, origin.y)
    return max_y - min_y

func _check_props_reachable(bounds: Vector2) -> void:
    var total_props := 0
    var reachable := 0
    for node in get_tree().get_nodes_in_group("world_props"):
        if not is_instance_valid(node) or not node is Node2D:
            continue
        total_props += 1
        var pos: Vector2 = (node as Node2D).global_position
        if pos.x > bounds.x + 40.0 and pos.x < bounds.y - 40.0:
            reachable += 1
    _check("props_present", total_props > 0)
    _check("props_inside_room", total_props == reachable)

func _palisade_height(palisade: Node) -> float:
    if palisade == null:
        return 0.0
    var tallest := 0.0
    for child in palisade.get_children():
        if not (child is Polygon2D):
            continue
        var points: PackedVector2Array = (child as Polygon2D).polygon
        if points.is_empty():
            continue
        var min_y := INF
        var max_y := -INF
        for point in points:
            min_y = minf(min_y, point.y)
            max_y = maxf(max_y, point.y)
        tallest = maxf(tallest, max_y - min_y)
    return tallest

func _check(name: String, condition: bool) -> void:
    checks.append("%s:%s" % [name, "PASS" if condition else "FAIL"])
    if not condition:
        failed += 1
        push_error("CHECK FAILED: " + name)

func _finish() -> void:
    print("RESULT ", " ".join(checks))
    print("RESULT failed=%d" % failed)
    get_tree().quit(0 if failed == 0 else 1)
