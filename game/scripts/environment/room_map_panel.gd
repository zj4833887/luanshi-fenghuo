extends Control

## Branch map for the room graph. Draws the level as the shape it actually is --
## a braided grid -- instead of a linear "3 / 7" counter. Visited rooms are
## solid, the current room pulses, rooms reachable through the open gates are
## hinted, and everything else stays as a faint outline so the player can see
## how much is still unexplored without being spoilered on room types.

const RoomGraph := preload("res://game/scripts/campaign/room_graph.gd")

const CELL := 22.0
const PAD := 8.0
## Panel budget. Must match the anchored rect in game_hud.gd (250 x 100), with
## room left at the bottom for the depth/explored caption. 250 is the chip's
## width above it, so the two panels read as one left-hand column.
const MAX_WIDTH := 250.0
const MAX_HEIGHT := 76.0

# The map sits on top of the painted palisade banner, and at 0.78 alpha the
# banner's gold trim bled through the graph and the caption, which made both
# look like rendering artefacts. Nearly opaque keeps the shape readable.
const COLOR_BG := Color(0.05, 0.045, 0.038, 0.94)
const COLOR_EDGE_FAINT := Color(0.62, 0.50, 0.30, 0.22)
const COLOR_EDGE_WALKED := Color(0.88, 0.71, 0.34, 0.85)
const COLOR_UNKNOWN := Color(0.42, 0.36, 0.26, 0.55)
const COLOR_VISITED := Color(0.76, 0.60, 0.30, 0.95)
const COLOR_CURRENT := Color(1.0, 0.90, 0.58, 1.0)
const COLOR_REACHABLE := Color(0.55, 0.86, 0.70, 0.95)
const COLOR_TREASURE := Color(0.42, 0.78, 0.88, 0.95)
const COLOR_ELITE := Color(0.86, 0.44, 0.30, 0.95)
const COLOR_BOSS := Color(0.88, 0.22, 0.20, 1.0)

var rooms: Node
var _pulse: float = 0.0
var _layout: Dictionary = {}

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    custom_minimum_size = Vector2(MAX_WIDTH, 96.0)
    set_process(true)

func bind(room_manager: Node) -> void:
    rooms = room_manager
    _layout.clear()
    _rebuild_layout()
    queue_redraw()

func _process(delta: float) -> void:
    if rooms == null or not is_instance_valid(rooms):
        return
    _pulse = fmod(_pulse + delta * 2.4, TAU)
    queue_redraw()

## Pure layout math, split out so tests can check every level size without
## spawning a scene. Returns {cell, step_x, step_y, origin, positions}.
## The spacing divides by the number of *gaps*, and every node stays inside
## MAX_WIDTH x MAX_HEIGHT, shrinking cells rather than overflowing the panel.
static func compute_layout(nodes: Array) -> Dictionary:
    var empty := {"cell": CELL, "step_x": 0.0, "step_y": 0.0,
        "origin": Vector2.ZERO, "positions": {}}
    if nodes.is_empty():
        return empty

    var min_layer := 1 << 30
    var max_layer := -1
    var min_column := 1 << 30
    var max_column := -1
    for node in nodes:
        var layer := int(node.get("layer", 0))
        var column := int(node.get("column", 0))
        min_layer = mini(min_layer, layer)
        max_layer = maxi(max_layer, layer)
        min_column = mini(min_column, column)
        max_column = maxi(max_column, column)

    var span_layers := maxi(max_layer - min_layer, 1)
    var span_columns := maxi(max_column - min_column, 1)
    var avail_w := MAX_WIDTH - PAD * 2.0 - CELL
    var avail_h := MAX_HEIGHT - PAD * 2.0 - CELL
    var step_x := maxf(avail_w / float(span_layers), CELL * 0.62)
    var step_y: float = 0.0
    if span_columns > 0:
        step_y = maxf(avail_h / float(span_columns), CELL * 0.62)
    # 格子按两个方向里更紧的那个等比缩小，保证深关卡也不会溢出
    var cell := minf(CELL, minf(step_x, step_y) * 0.78)
    cell = maxf(cell, 6.0)

    var positions: Dictionary = {}
    for node in nodes:
        var layer := int(node.get("layer", 0)) - min_layer
        var column := int(node.get("column", 0)) - min_column
        positions[int(node.get("id", 0))] = Vector2(
            PAD + cell * 0.5 + float(layer) * step_x,
            PAD + cell * 0.5 + float(column) * step_y
        )
    return {
        "cell": cell,
        "step_x": step_x,
        "step_y": step_y,
        "origin": Vector2(PAD + cell * 0.5, PAD + cell * 0.5),
        "positions": positions,
    }

func _rebuild_layout() -> void:
    _layout.clear()
    if rooms == null:
        return
    _layout = compute_layout(rooms.get("nodes") as Array)

func _node_position(node_id: int) -> Vector2:
    var positions: Dictionary = _layout.get("positions", {})
    return positions.get(node_id, Vector2.ZERO)

func _panel_size() -> Vector2:
    if _layout.is_empty():
        return Vector2(MAX_WIDTH, MAX_HEIGHT + 24.0)
    var positions: Dictionary = _layout.get("positions", {})
    var cell: float = _layout.get("cell", CELL)
    var max_x := 0.0
    var max_y := 0.0
    for key in positions.keys():
        var p: Vector2 = positions[key]
        max_x = maxf(max_x, p.x)
        max_y = maxf(max_y, p.y)
    return Vector2(max_x + PAD + cell * 0.6, max_y + PAD + cell * 0.6 + 16.0)

func _draw() -> void:
    if rooms == null or not is_instance_valid(rooms):
        return
    if _layout.is_empty():
        _rebuild_layout()
    if _layout.is_empty():
        return

    var size := _panel_size()
    var bg := Rect2(Vector2.ZERO, size)
    draw_rect(bg, COLOR_BG, true)
    draw_rect(bg, Color(0.62, 0.50, 0.28, 0.55), false, 1.0)

    var nodes: Array = rooms.get("nodes")
    var visited: Array = rooms.call("visited_nodes") if rooms.has_method("visited_nodes") else []
    var current_id := int(rooms.get("current_node_id"))
    var targets: Array = rooms.call("door_targets") if rooms.has_method("door_targets") else []
    var cell: float = _layout.get("cell", CELL)
    var half := cell * 0.5

    # Edges first so node squares sit on top.
    for node in nodes:
        var from_id := int(node.get("id", 0))
        var from_pos := _node_position(from_id)
        for link in node.get("links", []):
            var to_id := int(link)
            var to_pos := _node_position(to_id)
            if to_pos == Vector2.ZERO:
                continue
            var walked := visited.has(from_id) and visited.has(to_id)
            var color := COLOR_EDGE_WALKED if walked else COLOR_EDGE_FAINT
            draw_line(from_pos, to_pos, color, 1.6 if walked else 1.0, true)

    # Nodes.
    for node in nodes:
        var node_id := int(node.get("id", 0))
        var pos := _node_position(node_id)
        if pos == Vector2.ZERO:
            continue
        var kind := str(node.get("kind", ""))
        var is_current := node_id == current_id
        var is_visited := visited.has(node_id)
        var is_reachable := targets.has(node_id)
        var rect := Rect2(pos - Vector2(half, half), Vector2(cell, cell))

        if is_current:
            var glow := 1.0 + 0.22 * sin(_pulse)
            draw_rect(rect.grow(4.0 * glow), Color(1.0, 0.88, 0.50, 0.20), true)
            draw_rect(rect, COLOR_CURRENT, true)
            draw_rect(rect, Color(1.0, 1.0, 0.92, 0.95), false, 1.6)
        elif is_reachable and not is_visited:
            draw_rect(rect, COLOR_REACHABLE, true)
            draw_rect(rect.grow(2.0), Color(0.55, 0.86, 0.70, 0.30), false, 1.2)
        elif is_visited:
            draw_rect(rect, _kind_color(kind, COLOR_VISITED), true)
            draw_rect(rect, Color(0.10, 0.08, 0.06, 0.75), false, 1.0)
        else:
            # Unknown: hollow outline only, so shape is legible but content is not.
            draw_rect(rect, COLOR_UNKNOWN, false, 1.2)

        if kind == RoomGraph.KIND_BOSS or kind == RoomGraph.KIND_EXIT:
            draw_rect(rect.grow(3.0), Color(0.88, 0.22, 0.20, 0.85), false, 1.6)

    # Legend: current depth and exploration count.
    var layer := 1
    if rooms.has_method("current_node"):
        var node: Dictionary = rooms.call("current_node")
        layer = int(node.get("layer", 0)) + 1
    var font := ThemeDB.fallback_font
    var text := "第 %d 层 · 已探 %d / %d" % [layer, visited.size(), nodes.size()]
    draw_string(font, Vector2(PAD, size.y - 6.0), text,
        HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.92, 0.85, 0.68, 0.95))

func _kind_color(kind: String, fallback: Color) -> Color:
    match kind:
        RoomGraph.KIND_TREASURE:
            return COLOR_TREASURE
        RoomGraph.KIND_ELITE:
            return COLOR_ELITE
        RoomGraph.KIND_BOSS:
            return COLOR_BOSS
        _:
            return fallback
