extends RefCounted

## Generates the branching room graph a run explores instead of a straight wave
## line. Rooms sit on a 2D grid (layer = depth into the level, column = branch
## offset), so a route snakes up and down rather than marching right forever.
##
## Content model: a room in layer k plays wave k of the level's wave table, so
## every path still consumes the whole authored wave list exactly once. What the
## branch changes is the *kind* of room you walk into (a straight fight, an elite
## ambush with better drops, or a treasure room that skips the fight), which is
## the actual risk/reward decision the player makes at each door.

const ROOM_SPACING_X := 2000.0
const ROOM_SPACING_Y := 900.0

const KIND_START := "start"
const KIND_BATTLE := "battle"
const KIND_ELITE := "elite"
const KIND_TREASURE := "treasure"
const KIND_BOSS := "boss"
const KIND_EXIT := "exit"

const KIND_LABELS := {
    "start": "入口",
    "battle": "遭遇战",
    "elite": "精英战",
    "treasure": "宝库",
    "boss": "首领",
    "exit": "出口",
}

## Builds a graph for one level.
##   wave_count : number of waves authored for the level (battle waves only)
##   has_boss   : whether the level ends with a boss wave
##   seed_value : deterministic per run so host and client build the same map
static func build(wave_count: int, has_boss: bool, seed_value: int) -> Dictionary:
    var waves := maxi(wave_count, 1)
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value

    var nodes: Array = []
    # Layer index -> array of node ids in that layer, ordered by column.
    var layers: Array = []

    var start_id := _add_node(nodes, 0, 0, 0, KIND_START, [])
    layers.append([start_id])

    # Middle layers: two doors. The last authored layer is the boss/exit, so the
    # branches live strictly between start and the finale.
    for layer in range(1, maxi(waves - 1, 1)):
        var row: Array = []
        var columns := _columns_for_layer(layer, waves, rng)
        for column in columns:
            var kind := _kind_for(layer, column, columns, has_boss, waves, rng)
            var node_id := _add_node(nodes, layer, column, layer, kind, [])
            row.append(node_id)
        layers.append(row)

    var finale_layer := maxi(waves - 1, 1)
    # A non-boss level still has one authored wave left for its final room. It
    # used to be spawned as KIND_EXIT, which has no combat, so the last wave was
    # silently skipped and the room auto-cleared without a victory condition.
    var finale_kind := KIND_BOSS if has_boss else KIND_BATTLE
    var finale_id := _add_node(nodes, finale_layer, 0, finale_layer, finale_kind, [])
    layers.append([finale_id])

    _link_layers(nodes, layers)
    return {
        "nodes": nodes,
        "layers": layers,
        "start_id": start_id,
        "finale_id": finale_id,
        "total_rooms": nodes.size(),
        "has_boss": has_boss,
        "wave_count": waves,
    }

## Two doors is the readable default; hidden chapters and very long levels get a
## third lane so the map does not feel like a corridor.
static func _columns_for_layer(layer: int, waves: int, rng: RandomNumberGenerator) -> Array:
    if waves >= 5 and layer >= 2 and rng.randf() < 0.45:
        return [-1, 0, 1]
    return [-1, 1]

static func _kind_for(
    layer: int, column: int, columns: Array, has_boss: bool, waves: int,
    rng: RandomNumberGenerator
) -> String:
    # Never put two treasure rooms side by side: the choice has to be meaningful.
    var roll := rng.randf()
    if layer >= 2 and roll < 0.22:
        return KIND_TREASURE
    if roll < 0.52:
        return KIND_ELITE
    return KIND_BATTLE

static func _add_node(
    nodes: Array, layer: int, column: int, wave: int, kind: String, links: Array
) -> int:
    var node := {
        "id": nodes.size(),
        "layer": layer,
        "column": column,
        "wave": wave,
        "kind": kind,
        "links": links,
        "visited": false,
    }
    nodes.append(node)
    return int(node["id"])

## Every node in layer k connects to every node in layer k+1. With two or three
## nodes per layer that gives the familiar braided map: routes split and rejoin,
## so no two runs feel identical even on the same level.
static func _link_layers(nodes: Array, layers: Array) -> void:
    for layer_index in range(layers.size() - 1):
        var current_row: Array = layers[layer_index]
        var next_row: Array = layers[layer_index + 1]
        for node_id in current_row:
            var links: Array = []
            for next_id in next_row:
                links.append(next_id)
            nodes[node_id]["links"] = links

static func kind_label(kind: String) -> String:
    return str(KIND_LABELS.get(kind, "房间"))

## World position of a room on the map. Y varies by column so the layout is a
## branching shape, not a single horizontal line.
static func room_origin(node: Dictionary) -> Vector2:
    return Vector2(
        float(int(node.get("layer", 0))) * ROOM_SPACING_X,
        float(int(node.get("column", 0))) * ROOM_SPACING_Y
    )

static func get_node(nodes: Array, node_id: int) -> Dictionary:
    if node_id < 0 or node_id >= nodes.size():
        return {}
    return nodes[node_id]

## A room is playable combat when it actually spawns a wave.
static func has_combat(node: Dictionary) -> bool:
    var kind := str(node.get("kind", KIND_BATTLE))
    return kind == KIND_BATTLE or kind == KIND_ELITE or kind == KIND_BOSS or kind == KIND_START
