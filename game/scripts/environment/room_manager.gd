extends Node

## Room-by-room level mode: every wave becomes one enclosed arena. The player
## cannot leave until the room is cleared; then a short transition slides the
## whole battlefield to the next room. Boss rooms stay open-ended so the
## existing boss flow (point-general platform, duo fights, HUD) is untouched.

signal room_started(index: int, total: int)
signal room_cleared(index: int, total: int)

const ROOM_WIDTH := 1400.0
const WALL_HEIGHT := 2600.0
const FLOOR_TOP := 670.0
const FLOOR_BOTTOM := 2400.0
const ROOM_STEP := 2000.0
const TRANSITION_TIME := 0.9

var controller: Node
var total_rooms: int = 0
var current_room: int = 0
var is_transitioning: bool = false

var _walls: Dictionary = {}
var _floor_shape: RectangleShape2D
var _transition_timer: float = 0.0
var _pending_shift: bool = false
var _shift_x: float = 0.0
var _connected: bool = false

func setup(controller_value: Node, rooms: int) -> void:
    controller = controller_value
    total_rooms = maxi(rooms, 1)
    current_room = 0
    is_transitioning = false
    _transition_timer = 0.0
    _pending_shift = false
    _ensure_floor_shape()
    _build_room_walls(0)
    _apply_camera_limits()
    room_started.emit(current_room, total_rooms)
    _announce_room_start()

func _announce_room_start() -> void:
    var manager: Node = controller.get("objective_manager")
    if manager != null and manager.has_method("notify_mechanic_progress"):
        manager.call("notify_mechanic_progress",
            "第 %d / %d 间 · 肃清敌人" % [current_room + 1, total_rooms], 2.5)

## Keep the painted parallax anchored to the room the player currently stands
## in, so shifting to the next arena does not scroll the backdrop away.
func parallax_anchor_x() -> float:
    var bounds := current_bounds()
    return bounds.x + ROOM_WIDTH * 0.5

func room_bounds(room_index: int) -> Vector2:
    var left := float(room_index) * ROOM_STEP
    return Vector2(left, left + ROOM_WIDTH)

func current_bounds() -> Vector2:
    return room_bounds(current_room)

func clamp_position(pos: Vector2) -> Vector2:
    var bounds := current_bounds()
    return Vector2(clampf(pos.x, bounds.x + 60.0, bounds.y - 60.0), pos.y)

func is_last_room() -> bool:
    return current_room >= total_rooms - 1

func connect_director(director: Node) -> void:
    if director == null or _connected:
        return
    _connected = true
    if director.has_signal("wave_started"):
        director.wave_started.connect(_on_wave_started)
    if director.has_signal("wave_cleared"):
        director.wave_cleared.connect(_on_wave_cleared)

func _ensure_floor_shape() -> void:
    var ground := controller.get_node_or_null("Ground") as StaticBody2D
    if ground == null:
        return
    var shape_node := ground.get_node_or_null("CollisionShape2D") as CollisionShape2D
    if shape_node == null or not (shape_node.shape is RectangleShape2D):
        return
    _floor_shape = shape_node.shape as RectangleShape2D
    _floor_shape.size = Vector2(ROOM_WIDTH + 400.0, FLOOR_BOTTOM - FLOOR_TOP)
    ground.position = Vector2(
        ROOM_WIDTH * 0.5, (FLOOR_TOP + FLOOR_BOTTOM) * 0.5
    )
    var visual := ground.get_node_or_null("Visual") as Polygon2D
    if visual != null:
        var half_w := _floor_shape.size.x * 0.5
        var half_h := _floor_shape.size.y * 0.5
        visual.polygon = PackedVector2Array([
            Vector2(-half_w, -half_h), Vector2(half_w, -half_h),
            Vector2(half_w, half_h), Vector2(-half_w, half_h),
        ])

func _build_room_walls(room_index: int) -> void:
    var bounds := room_bounds(room_index)
    var floor_body := controller.get_node_or_null("Ground") as StaticBody2D
    var wall_layer := floor_body.collision_layer if floor_body != null else 1
    var wall_mask := floor_body.collision_mask if floor_body != null else 1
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
            controller.add_child(wall)
            _walls[side] = wall
        var x := bounds.x - 40.0 if side == "left" else bounds.y + 40.0
        wall.global_position = Vector2(x, (FLOOR_TOP + FLOOR_BOTTOM) * 0.5)
        wall.collision_layer = wall_layer
        wall.collision_mask = wall_mask

## A readable wooden palisade so the player can see where the room ends.
func _make_palisade() -> Node2D:
    var root := Node2D.new()
    root.name = "Palisade"
    # Local to the wall node, whose origin sits at mid-height of the wall.
    var mid_y := (FLOOR_TOP + FLOOR_BOTTOM) * 0.5
    var top := FLOOR_TOP - 240.0 - mid_y
    var bottom := FLOOR_TOP + 60.0 - mid_y
    var plank_w := 14.0
    var x := -36.0
    var index := 0
    while x < 36.0:
        var plank := Polygon2D.new()
        var tip := top - (10.0 if index % 2 == 0 else 0.0)
        plank.polygon = PackedVector2Array([
            Vector2(x, tip + 12.0), Vector2(x + plank_w * 0.5, tip),
            Vector2(x + plank_w, tip + 12.0), Vector2(x + plank_w, bottom),
            Vector2(x, bottom),
        ])
        plank.color = Color(0.16, 0.12, 0.09).lightened(0.06 * float(index % 3))
        root.add_child(plank)
        x += plank_w + 3.0
        index += 1
    var rail := Polygon2D.new()
    rail.polygon = PackedVector2Array([
        Vector2(-40.0, FLOOR_TOP - 150.0 - mid_y), Vector2(40.0, FLOOR_TOP - 150.0 - mid_y),
        Vector2(40.0, FLOOR_TOP - 132.0 - mid_y), Vector2(-40.0, FLOOR_TOP - 132.0 - mid_y),
    ])
    rail.color = Color(0.13, 0.10, 0.07)
    root.add_child(rail)
    return root

func _on_wave_started(index: int, _total: int) -> void:
    # Boss waves keep the arena open; the room system only fences normal waves.
    if index >= total_rooms - 1:
        return

func _on_wave_cleared(index: int, _total: int) -> void:
    room_cleared.emit(index, total_rooms)
    if index >= total_rooms - 1:
        return
    _pending_shift = true
    _shift_x = ROOM_STEP
    is_transitioning = true
    _transition_timer = TRANSITION_TIME
    _announce_room_cleared(index)

func _announce_room_cleared(index: int) -> void:
    var manager: Node = controller.get("objective_manager")
    if manager != null and manager.has_method("notify_mechanic_progress"):
        manager.call("notify_mechanic_progress",
            "第 %d 间已肃清 · 进入下一间" % (index + 1), 2.0)

func _physics_process(delta: float) -> void:
    if not is_transitioning:
        return
    _transition_timer -= delta
    if _transition_timer > 0.0:
        return
    is_transitioning = false
    if _pending_shift:
        _pending_shift = false
        _advance_room()

func _advance_room() -> void:
    current_room += 1
    var bounds := current_bounds()
    _build_room_walls(current_room)
    _shift_floor()
    _shift_players()
    _shift_spawner()
    _shift_props()
    _apply_camera_limits()
    room_started.emit(current_room, total_rooms)
    var manager: Node = controller.get("objective_manager")
    if manager != null and manager.has_method("notify_mechanic_progress"):
        manager.call("notify_mechanic_progress",
            "第 %d / %d 间 · 肃清敌人" % [current_room + 1, total_rooms], 2.0)

func _shift_floor() -> void:
    var ground := controller.get_node_or_null("Ground") as StaticBody2D
    if ground == null:
        return
    var bounds := current_bounds()
    ground.position = Vector2(
        bounds.x + ROOM_WIDTH * 0.5, (FLOOR_TOP + FLOOR_BOTTOM) * 0.5
    )

func _shift_players() -> void:
    var bounds := current_bounds()
    for player_node in get_tree().get_nodes_in_group("players"):
        if not is_instance_valid(player_node):
            continue
        player_node.global_position = Vector2(
            bounds.x + 160.0, player_node.global_position.y
        )
        player_node.velocity = Vector2.ZERO

func _shift_spawner() -> void:
    var spawner := controller.get_node_or_null("EnemySpawner") as Node2D
    if spawner == null:
        return
    var bounds := current_bounds()
    spawner.global_position = Vector2(bounds.x + ROOM_WIDTH * 0.5, 400.0)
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

func _shift_props() -> void:
    var bounds := current_bounds()
    var chest := controller.get_node_or_null("Chest") as Node2D
    if chest != null:
        chest.global_position = Vector2(bounds.x + ROOM_WIDTH * 0.62, 640.0)
    var altar: Node2D = controller.get("_curse_altar")
    if altar != null:
        altar.global_position = Vector2(bounds.x + ROOM_WIDTH * 0.8, 620.0)

func _apply_camera_limits() -> void:
    var bounds := current_bounds()
    for player_node in get_tree().get_nodes_in_group("players"):
        var cam := player_node.get_node_or_null("Camera2D") as Camera2D
        if cam == null:
            continue
        cam.limit_left = int(bounds.x - 60.0)
        cam.limit_right = int(bounds.y + 60.0)
        cam.limit_top = -600
        cam.limit_bottom = int(FLOOR_TOP + 240.0)
