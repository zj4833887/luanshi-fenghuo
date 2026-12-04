extends Node

## Room-by-room level mode: every wave becomes one enclosed arena. The player
## cannot leave until the room is cleared; then a short black fade hides the
## swap to the next arena. Boss rooms stay open-ended so the existing boss flow
## (point-general platform, duo fights, HUD) is untouched.

signal room_started(index: int, total: int)
signal room_cleared(index: int, total: int)

const ROOM_WIDTH := 1400.0
const WALL_HEIGHT := 2600.0
const FLOOR_TOP := 670.0
const FLOOR_BOTTOM := 2400.0
const ROOM_STEP := 2000.0
const TRANSITION_TIME := 0.9
const FADE_LAYER := 128
const CAMERA_MARGIN := 170.0

var controller: Node
var total_rooms: int = 0
var current_room: int = 0
var is_transitioning: bool = false

var _walls: Dictionary = {}
var _floor_shape: RectangleShape2D
var _transition_timer: float = 0.0
var _pending_shift: bool = false
var _shift_done: bool = false
var _shift_x: float = 0.0
var _connected: bool = false
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect

func setup(controller_value: Node, rooms: int) -> void:
    controller = controller_value
    total_rooms = maxi(rooms, 1)
    current_room = 0
    is_transitioning = false
    _transition_timer = 0.0
    _pending_shift = false
    _shift_done = false
    _setup_transition_overlay()
    _ensure_floor_shape()
    _build_room_walls(0)
    _apply_camera_limits()
    _place_world_props()
    room_started.emit(current_room, total_rooms)
    _announce_room_start()

## Full-screen black veil used by the room-change transition. It lives above
## the HUD so the swap of walls/floor/enemies is never visible as a hard cut.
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
    _fade_rect.offset_right = 0.0
    _fade_rect.offset_bottom = 0.0
    _fade_rect.visible = false
    _fade_layer.add_child(_fade_rect)

func _set_fade_alpha(alpha: float) -> void:
    if _fade_rect == null or not is_instance_valid(_fade_rect):
        return
    var clamped := clampf(alpha, 0.0, 1.0)
    _fade_rect.visible = clamped > 0.002
    _fade_rect.color = Color(0.015, 0.012, 0.01, clamped)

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
    _ensure_floor_highlight()

## A warm strip along FLOOR_TOP makes the walkable surface read as a stage
## instead of a bottomless pit. Children of Ground so they follow the room.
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
    glow.color = Color(0.98, 0.76, 0.40, 0.16)
    var highlight := ground.get_node_or_null("SurfaceHighlight") as Polygon2D
    if highlight == null:
        highlight = Polygon2D.new()
        highlight.name = "SurfaceHighlight"
        highlight.z_index = 2
        ground.add_child(highlight)
    highlight.polygon = PackedVector2Array([
        Vector2(-half_w, top_local), Vector2(half_w, top_local),
        Vector2(half_w, top_local + 9.0), Vector2(-half_w, top_local + 9.0),
    ])
    highlight.color = Color(0.98, 0.84, 0.56, 0.92)
    var lip := ground.get_node_or_null("SurfaceLip") as Polygon2D
    if lip == null:
        lip = Polygon2D.new()
        lip.name = "SurfaceLip"
        lip.z_index = 2
        ground.add_child(lip)
    lip.polygon = PackedVector2Array([
        Vector2(-half_w, top_local + 9.0), Vector2(half_w, top_local + 9.0),
        Vector2(half_w, top_local + 16.0), Vector2(-half_w, top_local + 16.0),
    ])
    lip.color = Color(0.33, 0.23, 0.15, 0.70)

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

## A tall, warmly lit palisade with a banner. The player should read the room
## boundary at a glance even against a dark backdrop.
func _make_palisade() -> Node2D:
    var root := Node2D.new()
    root.name = "Palisade"
    root.z_index = 3
    # Local to the wall node, whose origin sits at mid-height of the wall.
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
    banner.color = Color(0.60, 0.11, 0.09)
    root.add_child(banner)
    var rod := Polygon2D.new()
    rod.polygon = PackedVector2Array([
        Vector2(-30.0, 466.0 - mid_y), Vector2(30.0, 466.0 - mid_y),
        Vector2(30.0, 474.0 - mid_y), Vector2(-30.0, 474.0 - mid_y),
    ])
    rod.color = Color(0.94, 0.76, 0.34)
    root.add_child(rod)
    for side in [-1.0, 1.0]:
        var trim := Polygon2D.new()
        trim.polygon = PackedVector2Array([
            Vector2(float(side) * 24.0 - 2.0, 474.0 - mid_y),
            Vector2(float(side) * 24.0 + 2.0, 474.0 - mid_y),
            Vector2(float(side) * 24.0 + 2.0, 610.0 - mid_y),
            Vector2(float(side) * 24.0 - 2.0, 610.0 - mid_y),
        ])
        trim.color = Color(0.90, 0.72, 0.32, 0.85)
        root.add_child(trim)
    var emblem := Polygon2D.new()
    emblem.polygon = PackedVector2Array([
        Vector2(0.0, 526.0 - mid_y), Vector2(11.0, 546.0 - mid_y),
        Vector2(0.0, 566.0 - mid_y), Vector2(-11.0, 546.0 - mid_y),
    ])
    emblem.color = Color(0.96, 0.82, 0.42)
    root.add_child(emblem)

func _add_palisade_torch(root: Node2D, mid_y: float) -> void:
    var flame_y := 408.0 - mid_y
    for glow_radius in [86.0, 58.0]:
        var glow := Polygon2D.new()
        var points := PackedVector2Array()
        for step in 18:
            var angle := TAU * float(step) / 18.0
            points.append(Vector2(cos(angle) * float(glow_radius),
                flame_y + sin(angle) * float(glow_radius)))
        glow.polygon = points
        glow.color = Color(1.0, 0.55, 0.16,
            0.07 if float(glow_radius) > 60.0 else 0.10)
        root.add_child(glow)
    var bracket := Polygon2D.new()
    bracket.polygon = PackedVector2Array([
        Vector2(-5.0, 430.0 - mid_y), Vector2(5.0, 430.0 - mid_y),
        Vector2(5.0, 470.0 - mid_y), Vector2(-5.0, 470.0 - mid_y),
    ])
    bracket.color = Color(0.24, 0.16, 0.09)
    root.add_child(bracket)
    var cup := Polygon2D.new()
    cup.polygon = PackedVector2Array([
        Vector2(-15.0, 410.0 - mid_y), Vector2(15.0, 410.0 - mid_y),
        Vector2(9.0, 430.0 - mid_y), Vector2(-9.0, 430.0 - mid_y),
    ])
    cup.color = Color(0.22, 0.15, 0.09)
    root.add_child(cup)
    var outer := Polygon2D.new()
    outer.polygon = PackedVector2Array([
        Vector2(0.0, 350.0 - mid_y), Vector2(16.0, 388.0 - mid_y),
        Vector2(11.0, 412.0 - mid_y), Vector2(-11.0, 412.0 - mid_y),
        Vector2(-16.0, 388.0 - mid_y),
    ])
    outer.color = Color(0.98, 0.46, 0.10, 0.92)
    root.add_child(outer)
    var inner := Polygon2D.new()
    inner.polygon = PackedVector2Array([
        Vector2(0.0, 370.0 - mid_y), Vector2(8.0, 394.0 - mid_y),
        Vector2(5.0, 410.0 - mid_y), Vector2(-5.0, 410.0 - mid_y),
        Vector2(-8.0, 394.0 - mid_y),
    ])
    inner.color = Color(1.0, 0.87, 0.42)
    root.add_child(inner)
    var light := PointLight2D.new()
    light.name = "TorchLight"
    light.position = Vector2(0.0, flame_y)
    light.color = Color(1.0, 0.74, 0.42)
    light.energy = 0.85
    light.texture_scale = 2.2
    light.texture = _make_torch_light_texture()
    root.add_child(light)

func _make_torch_light_texture() -> GradientTexture2D:
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
    gradient.colors = PackedColorArray([
        Color(1.0, 0.82, 0.52, 0.55),
        Color(1.0, 0.58, 0.22, 0.22),
        Color(1.0, 0.42, 0.12, 0.0),
    ])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5, 0.5)
    texture.fill_to = Vector2(0.5, 0.0)
    texture.width = 128
    texture.height = 128
    return texture

func _on_wave_started(index: int, _total: int) -> void:
    # Boss waves keep the arena open; the room system only fences normal waves.
    if index >= total_rooms - 1:
        return

func _on_wave_cleared(index: int, _total: int) -> void:
    room_cleared.emit(index, total_rooms)
    if index >= total_rooms - 1:
        return
    _pending_shift = true
    _shift_done = false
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
    _transition_timer = maxf(_transition_timer - delta, 0.0)
    var elapsed := TRANSITION_TIME - _transition_timer
    var half := TRANSITION_TIME * 0.5
    # Swap the battlefield exactly when the screen is fully black.
    if _pending_shift and not _shift_done and elapsed >= half:
        _shift_done = true
        _pending_shift = false
        _advance_room()
    var fade := clampf(1.0 - absf(elapsed - half) / half, 0.0, 1.0)
    _set_fade_alpha(fade * fade * (3.0 - 2.0 * fade))
    if _transition_timer > 0.0:
        return
    is_transitioning = false
    _set_fade_alpha(0.0)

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
    _announce_room_start()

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
    _place_world_props()

## PropDirector scatters props across the whole 3200px level, but a room is only
## 1400px wide, so anything past the first screen used to sit behind a wall and
## could never be touched. Re-pack the surviving props inside the live arena.
func _place_world_props() -> void:
    var bounds := current_bounds()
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
        var prop_y := 640.0
        if prop.global_position.y < 600.0 or prop.global_position.y > 680.0:
            prop_y = 640.0
        prop.global_position = Vector2(
            bounds.x + ROOM_WIDTH * 0.2 + slot_width * (float(index) + 0.5),
            prop_y
        )

func _apply_camera_limits() -> void:
    var bounds := current_bounds()
    for player_node in get_tree().get_nodes_in_group("players"):
        var cam := player_node.get_node_or_null("Camera2D") as Camera2D
        if cam == null:
            continue
        cam.limit_left = int(bounds.x - CAMERA_MARGIN)
        cam.limit_right = int(bounds.y + CAMERA_MARGIN)
        cam.limit_top = -600
        cam.limit_bottom = int(FLOOR_TOP + 240.0)
