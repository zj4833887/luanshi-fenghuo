extends Node

## Room-by-room exploration. Rooms are nodes of a branching graph (see
## campaign/room_graph.gd) laid out on a 2D grid, so a run snakes through the
## level instead of marching along one line. Clearing a room opens gates that
## lead to the linked rooms; walking into a gate commits to that branch.
##
## The director is driven in manual mode: this manager tells it which wave to
## play when a room is entered, instead of letting it advance on its own.

signal room_started(index: int, total: int)
signal room_cleared(index: int, total: int)
signal branch_chosen(from_node: int, to_node: int)
## Fires with a human-readable payout line ("获得 +26 金，青釭剑") so the HUD can
## show a toast without knowing anything about reward tables.
signal reward_granted(text: String)

const RoomGraph := preload("res://game/scripts/campaign/room_graph.gd")
const DoorScript := preload("res://game/scripts/environment/room_door.gd")
const LightingPipeline := preload("res://game/scripts/environment/lighting_pipeline.gd")
const LightOccluders := preload("res://game/scripts/environment/light_occluders.gd")
const RoomRewards := preload("res://game/scripts/campaign/room_rewards.gd")
const ItemDatabase := preload("res://game/scripts/item_database.gd")

const ROOM_WIDTH := 1400.0
const WALL_HEIGHT := 2600.0
const FLOOR_TOP := 670.0
const FLOOR_BOTTOM := 2400.0
const TRANSITION_TIME := 0.75
const FADE_LAYER := 128
const CAMERA_MARGIN := 170.0

var controller: Node
var graph: Dictionary = {}
var nodes: Array = []
var total_rooms: int = 0
var current_room: int = 0
var current_node_id: int = 0
var is_transitioning: bool = false

var _walls: Dictionary = {}
var _floor_shape: RectangleShape2D
var _transition_timer: float = 0.0
var _pending_shift: bool = false
var _shift_done: bool = false
var _pending_node: int = -1
var _connected: bool = false
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _doors: Array = []
var _visited: Array = []
var _cleared_rooms: Array = []
## Last room payout, kept so the HUD and tests can read it after the fact.
var last_reward: Dictionary = {}
var last_reward_text: String = ""

func setup(controller_value: Node, graph_value: Dictionary) -> void:
    controller = controller_value
    graph = graph_value
    nodes = graph.get("nodes", [])
    total_rooms = maxi(nodes.size(), 1)
    current_node_id = int(graph.get("start_id", 0))
    current_room = _index_of_node(current_node_id)
    _visited = [current_node_id]
    _cleared_rooms = []
    is_transitioning = false
    _transition_timer = 0.0
    _pending_shift = false
    _shift_done = false
    _pending_node = -1
    _setup_transition_overlay()
    _ensure_floor_shape()
    _place_room_geometry(current_node_id)
    _apply_camera_limits()
    _place_world_props()
    room_started.emit(current_room, total_rooms)
    _announce_room_start()

func _index_of_node(node_id: int) -> int:
    for index in nodes.size():
        if int(nodes[index].get("id", -1)) == node_id:
            return index
    return 0

func current_node() -> Dictionary:
    return RoomGraph.get_node(nodes, current_node_id)

func visited_nodes() -> Array:
    return _visited.duplicate()

func is_room_cleared(node_id: int) -> bool:
    return _cleared_rooms.has(node_id)

## True once the exit/boss room has been reached and cleared.
func is_last_room() -> bool:
    # The finale is identified by id, because a non-boss level's last room is a
    # normal battle room (it still plays the last authored wave).
    var finale_id := int(graph.get("finale_id", -1))
    if finale_id >= 0:
        return current_node_id == finale_id
    var node := current_node()
    var kind := str(node.get("kind", ""))
    return kind == RoomGraph.KIND_BOSS or kind == RoomGraph.KIND_EXIT

func room_origin(node_id: int) -> Vector2:
    return RoomGraph.room_origin(RoomGraph.get_node(nodes, node_id))

func current_bounds() -> Vector2:
    var origin := room_origin(current_node_id)
    return Vector2(origin.x, origin.x + ROOM_WIDTH)

## Y offset of the current room. Unlike the old linear layout, rooms can sit at
## different heights so the map genuinely branches.
func current_room_y() -> float:
    return room_origin(current_node_id).y

func clamp_position(pos: Vector2) -> Vector2:
    var bounds := current_bounds()
    return Vector2(clampf(pos.x, bounds.x + 60.0, bounds.y - 60.0), pos.y)

func parallax_anchor_x() -> float:
    var bounds := current_bounds()
    return bounds.x + ROOM_WIDTH * 0.5

func connect_director(director: Node) -> void:
    if director == null or _connected:
        return
    _connected = true
    if director.has_signal("wave_started"):
        director.wave_started.connect(_on_wave_started)
    if director.has_signal("wave_cleared"):
        director.wave_cleared.connect(_on_wave_cleared)

## Called by the controller once a room's wave has been told to start. Rooms
## without combat (treasure) clear immediately so the player can loot and move on.
func begin_current_room() -> void:
    var node := current_node()
    _sync_director_room_kind(node)
    if RoomGraph.has_combat(node):
        return
    _mark_cleared()

## Tells the wave director what kind of room it is about to fill, so an elite room
## spawns two marked elites rather than the ordinary one.
func _sync_director_room_kind(node: Dictionary) -> void:
    var director: Node = controller.get("wave_director")
    if director == null or not is_instance_valid(director):
        return
    if not director.has_method("set_elite_room"):
        return
    director.call("set_elite_room", str(node.get("kind", "")) == RoomGraph.KIND_ELITE)

func _mark_cleared() -> void:
    if _cleared_rooms.has(current_node_id):
        return
    _cleared_rooms.append(current_node_id)
    # Pay the room before announcing the clear, so anything listening to
    # room_cleared already sees the gold and items on the player.
    _grant_room_reward()
    room_cleared.emit(current_room, total_rooms)
    if is_last_room():
        # Some objectives (斩将/夺旗/护送…) only complete when their own actor
        # says so. Finishing the level here would set the director to "done"
        # while the objective is still open, leaving the player in an empty room
        # with no gates and no result screen. Keep the room open until the
        # objective is actually satisfied.
        if controller != null and is_instance_valid(controller) \
                and controller.has_method("can_complete_level") \
                and not bool(controller.call("can_complete_level")):
            return
        # Finale room: hand control back to the director so the normal level
        # completion path (reward, result screen, progression) runs.
        var director: Node = controller.get("wave_director")
        if director != null and is_instance_valid(director) and director.has_method("finish_level"):
            director.call("finish_level")
        return
    _open_doors()

## Room-kind payout. Without this the elite and treasure doors were decoration:
## both paid exactly what an ordinary battle room paid, i.e. nothing until the
## level ended. Deterministic in (seed, node) so host and clients agree without
## syncing anything.
func _grant_room_reward() -> void:
    var node := current_node()
    var kind := str(node.get("kind", RoomGraph.KIND_BATTLE))
    var depth := int(node.get("layer", 0))
    var seed_value := int(controller.get("run_seed"))
    var reward: Dictionary = RoomRewards.for_room(kind, depth, seed_value, current_node_id)
    last_reward = reward
    last_reward_text = RoomRewards.describe(reward)
    if last_reward_text != "":
        reward_granted.emit(last_reward_text)
    var gold := int(reward.get("gold", 0))
    var player: Node = controller.get("player")
    if gold > 0 and player != null and is_instance_valid(player):
        # `add_gold` is the player's own hook, so the HUD label, the run total and
        # any pickup feedback all fire through the normal path.
        if player.has_method("add_gold"):
            player.call("add_gold", gold)
        else:
            player.set("gold", int(player.get("gold")) + gold)
    for item_id in reward.get("items", []):
        var item: Dictionary = ItemDatabase.get_item(str(item_id))
        if item.is_empty():
            continue
        if player != null and is_instance_valid(player) and player.has_method("apply_item"):
            # Goes through the authority path, so in co-op the host validates the
            # drop instead of the client inventing one.
            player.call("apply_item", item)
    # Treasure rooms are the run's upgrade beat: they unlock the hero's authored
    # variant trait, which was dead data until now.
    if kind == RoomGraph.KIND_TREASURE and player != null and is_instance_valid(player):
        var trait_host: Node = player.get_node_or_null("HeroTraits")
        if trait_host != null and trait_host.has_method("unlock_variant"):
            if bool(trait_host.call("unlock_variant")):
                var variant_name := str(trait_host.call("variant_name"))
                if variant_name != "":
                    reward_granted.emit("解锁天赋 · %s" % variant_name)

# ---------------------------------------------------------------- transition

func _setup_transition_overlay() -> void:
    if _fade_layer != null and is_instance_valid(_fade_layer):
        return
    _fade_layer = CanvasLayer.new()
    _fade_layer.name = "RoomTransitionLayer"
    _fade_layer.layer = FADE_LAYER
    controller.add_child(_fade_layer)
    _fade_rect = ColorRect.new()
    _fade_rect.name = "Fade"
    _fade_rect.color = Color(0.015, 0.012, 0.01, 0.0)
    _fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _fade_rect.anchor_right = 1.0
    _fade_rect.anchor_bottom = 1.0
    _fade_rect.visible = false
    _fade_layer.add_child(_fade_rect)

func _set_fade_alpha(alpha: float) -> void:
    if _fade_rect == null or not is_instance_valid(_fade_rect):
        return
    var clamped := clampf(alpha, 0.0, 1.0)
    _fade_rect.visible = clamped > 0.002
    _fade_rect.color = Color(0.015, 0.012, 0.01, clamped)

func _announce_room_start() -> void:
    var node := current_node()
    var label: String = RoomGraph.kind_label(str(node.get("kind", "")))
    var manager: Node = controller.get("objective_manager")
    if manager != null and manager.has_method("notify_mechanic_progress"):
        manager.call("notify_mechanic_progress", "%s · 第 %d 层" % [label, int(node.get("layer", 0)) + 1], 2.5)

## Walking into a gate. Commits to that branch and starts the fade.
func enter_node(node_id: int) -> void:
    if is_transitioning or node_id == current_node_id:
        return
    var node: Dictionary = RoomGraph.get_node(nodes, node_id)
    if node.is_empty():
        return
    _close_doors()
    _pending_node = node_id
    _pending_shift = true
    _shift_done = false
    is_transitioning = true
    _transition_timer = TRANSITION_TIME
    branch_chosen.emit(current_node_id, node_id)

func _physics_process(delta: float) -> void:
    if not is_transitioning:
        return
    _transition_timer = maxf(_transition_timer - delta, 0.0)
    var elapsed := TRANSITION_TIME - _transition_timer
    var half := TRANSITION_TIME * 0.5
    if _pending_shift and not _shift_done and elapsed >= half:
        _shift_done = true
        _pending_shift = false
        _move_to_pending_room()
    var fade := clampf(1.0 - absf(elapsed - half) / half, 0.0, 1.0)
    _set_fade_alpha(fade * fade * (3.0 - 2.0 * fade))
    if _transition_timer > 0.0:
        return
    is_transitioning = false
    _set_fade_alpha(0.0)

func _move_to_pending_room() -> void:
    if _pending_node < 0:
        return
    current_node_id = _pending_node
    _pending_node = -1
    current_room = _index_of_node(current_node_id)
    if not _visited.has(current_node_id):
        _visited.append(current_node_id)
    _place_room_geometry(current_node_id)
    _place_world_props()
    _apply_camera_limits()
    room_started.emit(current_room, total_rooms)
    _announce_room_start()
    if not RoomGraph.has_combat(current_node()):
        _mark_cleared()

# ------------------------------------------------------------------- doors

func _open_doors() -> void:
    _close_doors()
    var node := current_node()
    var links: Array = node.get("links", [])
    if links.is_empty():
        return
    var bounds := current_bounds()
    var origin_y := current_room_y()
    var usable := 0
    for link_id in links:
        var target: Dictionary = RoomGraph.get_node(nodes, int(link_id))
        if target.is_empty():
            continue
        usable += 1
    if usable == 0:
        return
    var index := 0
    for link_id in links:
        var target: Dictionary = RoomGraph.get_node(nodes, int(link_id))
        if target.is_empty():
            continue
        var slot := float(index + 1) / float(usable + 1)
        var door: Node2D = DoorScript.new()
        door.name = "Door_%d_to_%d" % [current_node_id, int(link_id)]
        door.set("target_node", int(link_id))
        door.set("label_text", RoomGraph.kind_label(str(target.get("kind", ""))))
        controller.add_child(door)
        door.global_position = Vector2(bounds.x + ROOM_WIDTH * slot, FLOOR_TOP + origin_y)
        if door.has_signal("entered"):
            door.entered.connect(_on_door_entered)
        _doors.append(door)
        index += 1

func _close_doors() -> void:
    for door in _doors:
        if door != null and is_instance_valid(door):
            door.queue_free()
    _doors.clear()

func doors_open() -> int:
    var count := 0
    for door in _doors:
        if door != null and is_instance_valid(door) and not door.is_queued_for_deletion():
            count += 1
    return count

func door_targets() -> Array:
    var targets: Array = []
    for door in _doors:
        if door != null and is_instance_valid(door):
            targets.append(int(door.get("target_node")))
    return targets

func _on_door_entered(target_node: int) -> void:
    enter_node(target_node)

func _on_wave_started(_index: int, _total: int) -> void:
    pass

func _on_wave_cleared(_index: int, _total: int) -> void:
    _mark_cleared()

# ---------------------------------------------------------------- geometry

func _ensure_floor_shape() -> void:
    var ground := controller.get_node_or_null("Ground") as StaticBody2D
    if ground == null:
        return
    var shape_node := ground.get_node_or_null("CollisionShape2D") as CollisionShape2D
    if shape_node == null or not (shape_node.shape is RectangleShape2D):
        return
    _floor_shape = shape_node.shape as RectangleShape2D
    _floor_shape.size = Vector2(ROOM_WIDTH + 400.0, FLOOR_BOTTOM - FLOOR_TOP)
    _ensure_floor_highlight()

func _ensure_floor_highlight() -> void:
    var ground := controller.get_node_or_null("Ground") as StaticBody2D
    if ground == null:
        return
    var top_local := FLOOR_TOP - (FLOOR_TOP + FLOOR_BOTTOM) * 0.5
    var half_w := ROOM_WIDTH * 0.5
    var glow := ground.get_node_or_null("SurfaceGlow") as Polygon2D
    if glow == null:
        glow = Polygon2D.new()
        glow.name = "SurfaceGlow"
        glow.z_index = 1
        ground.add_child(glow)
    glow.polygon = PackedVector2Array([
        Vector2(-half_w, top_local), Vector2(half_w, top_local),
        Vector2(half_w, top_local + 52.0), Vector2(-half_w, top_local + 52.0),
    ])
    # Warm dust kicked up along the walk line, not a glowing UI strip. Keep it
    # dim enough that the painted ground tile still reads as the surface.
    # Flat alpha on a 52px quad still starts on a hard row, which reads as a
    # ruled line the moment the camera looks at flat sky. Ramp it out instead.
    glow.color = Color.WHITE
    glow.texture = _make_vertical_fade_texture(
        Color(0.62, 0.47, 0.29, 0.11), Color(0.62, 0.47, 0.29, 0.0)
    )
    var highlight := ground.get_node_or_null("SurfaceHighlight") as Polygon2D
    if highlight == null:
        highlight = Polygon2D.new()
        highlight.name = "SurfaceHighlight"
        highlight.z_index = 2
        ground.add_child(highlight)
    highlight.polygon = PackedVector2Array([
        Vector2(-half_w, top_local), Vector2(half_w, top_local),
        Vector2(half_w, top_local + 2.5), Vector2(-half_w, top_local + 2.5),
    ])
    # A hairline of bounced light on the lip, not a gold band. Anything thicker
    # than a couple of pixels reads as a UI rule drawn over the art.
    # Even at 0.10 the top row of this quad was a straight 1400px line, which is
    # exactly what the eye reads as a seam. Fade it with a vertical gradient so
    # the bounce light has no edge at all.
    highlight.color = Color.WHITE
    highlight.texture = _make_vertical_fade_texture(
        Color(0.86, 0.72, 0.50, 0.13), Color(0.86, 0.72, 0.50, 0.0)
    )
    var lip := ground.get_node_or_null("SurfaceLip") as Polygon2D
    if lip == null:
        lip = Polygon2D.new()
        lip.name = "SurfaceLip"
        lip.z_index = 2
        ground.add_child(lip)
    lip.polygon = PackedVector2Array([
        Vector2(-half_w, top_local + 2.5), Vector2(half_w, top_local + 2.5),
        Vector2(half_w, top_local + 7.0), Vector2(-half_w, top_local + 7.0),
    ])
    # Contact shadow under the lip so the walkable edge stays legible without
    # being outlined in gold.
    lip.color = Color.WHITE
    lip.texture = _make_vertical_fade_texture(
        Color(0.12, 0.08, 0.05, 0.30), Color(0.12, 0.08, 0.05, 0.0)
    )
    # The ground slab blocks the key light from reaching the dirt below the walk
    # line, which is what makes the surface read as a lit plane.
    var ground_occluder := LightOccluders.ground(ROOM_WIDTH + 400.0, FLOOR_BOTTOM - FLOOR_TOP)
    LightOccluders.attach(ground, ground_occluder, "GroundOccluder",
        Vector2(0.0, top_local))

## One-pixel-wide vertical ramp used by the walk-line decorations. A flat quad
## of constant alpha has a hard first row; a ramp has none.
func _make_vertical_fade_texture(from: Color, to: Color) -> GradientTexture2D:
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 1.0])
    gradient.colors = PackedColorArray([from, to])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_LINEAR
    texture.fill_from = Vector2(0.0, 0.0)
    texture.fill_to = Vector2(0.0, 1.0)
    texture.width = 4
    texture.height = 64
    return texture

## Moves floor, walls, players, spawner and props onto the given room's origin.
func _place_room_geometry(node_id: int) -> void:
    var origin := room_origin(node_id)
    var ground := controller.get_node_or_null("Ground") as StaticBody2D
    if ground != null:
        ground.position = Vector2(
            origin.x + ROOM_WIDTH * 0.5, origin.y + (FLOOR_TOP + FLOOR_BOTTOM) * 0.5
        )
    _build_room_walls(node_id, origin)
    _shift_players(origin)
    _shift_spawner(origin)

func _build_room_walls(node_id: int, origin: Vector2) -> void:
    var floor_body := controller.get_node_or_null("Ground") as StaticBody2D
    var wall_layer := floor_body.collision_layer if floor_body != null else 1
    var wall_mask := floor_body.collision_mask if floor_body != null else 1
    var bounds := Vector2(origin.x, origin.x + ROOM_WIDTH)
    for side in ["left", "right"]:
        var wall := _walls.get(side) as StaticBody2D
        if wall == null:
            wall = StaticBody2D.new()
            wall.name = "RoomWall_%s" % side
            var shape := CollisionShape2D.new()
            shape.shape = RectangleShape2D.new()
            (shape.shape as RectangleShape2D).size = Vector2(80.0, WALL_HEIGHT)
            wall.add_child(shape)
            wall.add_child(_make_palisade())
            _add_wall_occluder(wall)
            controller.add_child(wall)
            _walls[side] = wall
        var x := bounds.x - 40.0 if side == "left" else bounds.y + 40.0
        wall.global_position = Vector2(x, origin.y + (FLOOR_TOP + FLOOR_BOTTOM) * 0.5)
        wall.collision_layer = wall_layer
        wall.collision_mask = wall_mask

## The palisade is the main thing light should not pass through. One convex
## occluder per wall covers the planks plus the banner, so a torch on one side
## throws a real silhouette instead of washing over the fence.
func _add_wall_occluder(wall: StaticBody2D) -> void:
    if wall == null:
        return
    var mid_y := (FLOOR_TOP + FLOOR_BOTTOM) * 0.5
    # Local space of the wall: top of the palisade is FLOOR_TOP - 340 - mid_y.
    var top := FLOOR_TOP - 340.0 - mid_y
    var bottom := FLOOR_TOP + 55.0 - mid_y
    var height := bottom - top
    var occluder := LightOccluders.rect(Vector2(104.0, height), Vector2(0.0, top + height * 0.5))
    LightOccluders.attach(wall, occluder, "LightOccluder")

func _shift_players(origin: Vector2) -> void:
    var index := 0
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node):
            continue
        player_node.global_position = Vector2(
            origin.x + 160.0 + float(index) * 70.0, FLOOR_TOP - 60.0 + origin.y
        )
        player_node.velocity = Vector2.ZERO
        index += 1
    _reanchor_key_light()

## The key light follows the local player, so after a room swap it has to be
## re-pointed at whoever is local now.
func _reanchor_key_light() -> void:
    var pipeline: Node = controller.get("lighting_pipeline")
    if pipeline == null or not is_instance_valid(pipeline):
        return
    for player_node in get_tree().get_nodes_in_group("players"):
        if is_instance_valid(player_node) and bool(player_node.get("is_local_player")):
            pipeline.call("attach_key_light", player_node)
            return

func _shift_spawner(origin: Vector2) -> void:
    var spawner := controller.get_node_or_null("EnemySpawner") as Node2D
    if spawner == null:
        return
    spawner.global_position = Vector2(origin.x + ROOM_WIDTH * 0.5, origin.y + 400.0)
    var spawn_points := spawner.get_node_or_null("SpawnPoints") as Node2D
    if spawn_points == null:
        return
    var offsets := [-420.0, 0.0, 420.0]
    var index := 0
    for marker in spawn_points.get_children():
        if marker is Node2D:
            marker.position = Vector2(
                offsets[index % offsets.size()], -80.0 if index % 2 == 1 else 0.0
            )
            index += 1

## PropDirector scatters props across the whole level, but a room is only 1400px
## wide, so anything outside would sit behind a wall and never be reachable.
func _place_world_props() -> void:
    var bounds := current_bounds()
    var origin_y := current_room_y()
    var props: Array = []
    for node in get_tree().get_nodes_in_group("world_props"):
        if is_instance_valid(node) and node is Node2D:
            props.append(node)
    if props.is_empty():
        return
    props.sort_custom(func(a: Node2D, b: Node2D) -> bool:
        return a.global_position.x < b.global_position.x
    )
    var slot_width := ROOM_WIDTH * 0.58 / float(maxi(props.size(), 1))
    for index in props.size():
        var prop: Node2D = props[index]
        prop.global_position = Vector2(
            bounds.x + ROOM_WIDTH * 0.2 + slot_width * (float(index) + 0.5),
            FLOOR_TOP - 30.0 + origin_y
        )

func _apply_camera_limits() -> void:
    var bounds := current_bounds()
    var origin_y := current_room_y()
    for player_node in get_tree().get_nodes_in_group("players"):
        var cam := player_node.get_node_or_null("Camera2D") as Camera2D
        if cam == null:
            continue
        cam.limit_left = int(bounds.x - CAMERA_MARGIN)
        cam.limit_right = int(bounds.y + CAMERA_MARGIN)
        cam.limit_top = int(origin_y - 600.0)
        cam.limit_bottom = int(origin_y + FLOOR_TOP + 240.0)

# ------------------------------------------------------------- palisade art

func _make_palisade() -> Node2D:
    var root := Node2D.new()
    root.name = "Palisade"
    root.z_index = 3
    var mid_y := (FLOOR_TOP + FLOOR_BOTTOM) * 0.5
    var top := FLOOR_TOP - 340.0 - mid_y
    var bottom := FLOOR_TOP + 55.0 - mid_y
    var plank_w := 12.0
    var x := -52.0
    var index := 0
    while x + plank_w <= 54.0:
        var tip := top - (13.0 if index % 2 == 0 else 6.0)
        var plank := Polygon2D.new()
        plank.polygon = PackedVector2Array([
            Vector2(x, tip + 15.0), Vector2(x + plank_w * 0.5, tip),
            Vector2(x + plank_w, tip + 15.0), Vector2(x + plank_w, bottom),
            Vector2(x, bottom),
        ])
        plank.color = Color(0.30, 0.20, 0.11).lightened(0.05 * float(index % 3))
        root.add_child(plank)
        var edge := Polygon2D.new()
        edge.polygon = PackedVector2Array([
            Vector2(x + 1.5, tip + 18.0), Vector2(x + 3.5, tip + 18.0),
            Vector2(x + 3.5, bottom - 6.0), Vector2(x + 1.5, bottom - 6.0),
        ])
        edge.color = Color(0.52, 0.36, 0.20, 0.55)
        root.add_child(edge)
        x += plank_w + 2.0
        index += 1
    for rail_world_y in [432.0, 568.0]:
        var rail_y: float = float(rail_world_y) - mid_y
        var rail := Polygon2D.new()
        rail.polygon = PackedVector2Array([
            Vector2(-56.0, rail_y), Vector2(56.0, rail_y),
            Vector2(56.0, rail_y + 19.0), Vector2(-56.0, rail_y + 19.0),
        ])
        rail.color = Color(0.40, 0.27, 0.15)
        root.add_child(rail)
        var rail_glint := Polygon2D.new()
        rail_glint.polygon = PackedVector2Array([
            Vector2(-56.0, rail_y + 1.0), Vector2(56.0, rail_y + 1.0),
            Vector2(56.0, rail_y + 4.0), Vector2(-56.0, rail_y + 4.0),
        ])
        rail_glint.color = Color(0.58, 0.41, 0.23, 0.7)
        root.add_child(rail_glint)
    _add_palisade_banner(root, mid_y)
    _add_palisade_torch(root, mid_y)
    return root

func _add_palisade_banner(root: Node2D, mid_y: float) -> void:
    var banner := Polygon2D.new()
    banner.name = "Banner"
    banner.polygon = PackedVector2Array([
        Vector2(-24.0, 474.0 - mid_y), Vector2(24.0, 474.0 - mid_y),
        Vector2(24.0, 610.0 - mid_y), Vector2(0.0, 632.0 - mid_y),
        Vector2(-24.0, 610.0 - mid_y),
    ])
    # A flat saturated red reads as a sticker next to the painted backdrop.
    # Cloth needs a value break, so the base is a dulled madder and the folds
    # below carry the highlight and the shadow side.
    banner.color = Color(0.42, 0.085, 0.070)
    root.add_child(banner)
    # Windward shadow: the right third sits in the lee of the fold.
    var shade := Polygon2D.new()
    shade.name = "BannerShade"
    shade.polygon = PackedVector2Array([
        Vector2(6.0, 476.0 - mid_y), Vector2(24.0, 474.0 - mid_y),
        Vector2(24.0, 610.0 - mid_y), Vector2(0.0, 632.0 - mid_y),
        Vector2(2.0, 600.0 - mid_y),
    ])
    shade.color = Color(0.20, 0.035, 0.030, 0.72)
    root.add_child(shade)
    # Pole-side catch light: the top-left corner faces the campfire.
    var catch := Polygon2D.new()
    catch.name = "BannerLight"
    catch.polygon = PackedVector2Array([
        Vector2(-24.0, 474.0 - mid_y), Vector2(-13.0, 474.0 - mid_y),
        Vector2(-13.0, 596.0 - mid_y), Vector2(-24.0, 604.0 - mid_y),
    ])
    catch.color = Color(0.62, 0.16, 0.12, 0.55)
    root.add_child(catch)
    # Two creases break the silhouette up so it is not one ruled rectangle.
    for crease_x in [-6.0, 11.0]:
        var crease := Polygon2D.new()
        crease.name = "BannerCrease"
        crease.polygon = PackedVector2Array([
            Vector2(crease_x, 476.0 - mid_y), Vector2(crease_x + 1.6, 476.0 - mid_y),
            Vector2(crease_x + 1.0, 612.0 - mid_y), Vector2(crease_x - 0.6, 606.0 - mid_y),
        ])
        crease.color = Color(0.16, 0.028, 0.024, 0.45)
        root.add_child(crease)
    # Tattered hem instead of a ruled bottom edge.
    var hem := Polygon2D.new()
    hem.name = "BannerHem"
    hem.polygon = PackedVector2Array([
        Vector2(-24.0, 596.0 - mid_y), Vector2(-16.0, 610.0 - mid_y),
        Vector2(-8.0, 600.0 - mid_y), Vector2(0.0, 632.0 - mid_y),
        Vector2(8.0, 604.0 - mid_y), Vector2(16.0, 614.0 - mid_y),
        Vector2(24.0, 600.0 - mid_y), Vector2(24.0, 610.0 - mid_y),
        Vector2(0.0, 632.0 - mid_y), Vector2(-24.0, 610.0 - mid_y),
    ])
    hem.color = Color(0.11, 0.020, 0.017, 0.55)
    root.add_child(hem)
    var rod := Polygon2D.new()
    rod.polygon = PackedVector2Array([
        Vector2(-30.0, 466.0 - mid_y), Vector2(30.0, 466.0 - mid_y),
        Vector2(30.0, 474.0 - mid_y), Vector2(-30.0, 474.0 - mid_y),
    ])
    rod.color = Color(0.66, 0.50, 0.22)
    root.add_child(rod)

func _add_palisade_torch(root: Node2D, mid_y: float) -> void:
    var flame_y := 408.0 - mid_y
    # The old 86/58px discs plus a 0.85-energy light blew the whole palisade
    # into a flat orange slab. A tight falloff keeps the torch a light source
    # instead of a wall-wide wash.
    for glow_radius in [52.0, 34.0]:
        var glow := Polygon2D.new()
        var points := PackedVector2Array()
        for step in 18:
            var angle := TAU * float(step) / 18.0
            points.append(Vector2(cos(angle) * float(glow_radius),
                flame_y + sin(angle) * float(glow_radius)))
        glow.polygon = points
        glow.name = "TorchGlow"
        glow.color = Color(1.0, 0.55, 0.16,
            0.055 if float(glow_radius) > 40.0 else 0.08)
        root.add_child(glow)
    var outer := Polygon2D.new()
    outer.name = "TorchFlameOuter"
    outer.polygon = PackedVector2Array([
        Vector2(0.0, 366.0 - mid_y), Vector2(12.0, 392.0 - mid_y),
        Vector2(8.0, 410.0 - mid_y), Vector2(-8.0, 410.0 - mid_y),
        Vector2(-12.0, 392.0 - mid_y),
    ])
    outer.color = Color(0.92, 0.40, 0.09, 0.80)
    root.add_child(outer)
    var inner := Polygon2D.new()
    inner.name = "TorchFlameInner"
    inner.polygon = PackedVector2Array([
        Vector2(0.0, 380.0 - mid_y), Vector2(6.0, 396.0 - mid_y),
        Vector2(4.0, 408.0 - mid_y), Vector2(-4.0, 408.0 - mid_y),
        Vector2(-6.0, 396.0 - mid_y),
    ])
    inner.color = Color(1.0, 0.82, 0.38, 0.88)
    root.add_child(inner)
    var light := PointLight2D.new()
    light.name = "TorchLight"
    light.position = Vector2(0.0, flame_y)
    light.color = Color(1.0, 0.74, 0.42)
    light.energy = 0.42
    light.texture_scale = 1.15
    light.texture = LightingPipeline.radial_texture()
    root.add_child(light)
