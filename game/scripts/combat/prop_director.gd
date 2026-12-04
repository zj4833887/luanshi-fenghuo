extends RefCounted

const CHEST_COST := 8.0
const SHRINE_COST := 6.0
const BLOOD_ALTAR_COST := 9.0
const WAR_DRUM_COST := 11.0
const FURNACE_COST := 12.0
const GAMBLING_COST := 7.0
const SHOP_COST := 10.0

const PROP_SCENES := {
    "chest": "res://game/scenes/objects/chest.tscn",
    "shrine": "res://game/scenes/objects/shrine.tscn",
    "blood_altar": "res://game/scenes/objects/blood_altar.tscn",
    "war_drum": "res://game/scenes/objects/war_drum.tscn",
    "furnace": "res://game/scenes/objects/furnace.tscn",
    "gambling": "res://game/scenes/objects/gambling_den.tscn",
    "shop": "res://game/scenes/objects/shop.tscn"
}

static func generate_layout(total_budget: float, seed_value: int) -> Array:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_value
    var layout: Array = []
    var remaining := total_budget
    var candidates := [
        {"type": "chest", "cost": CHEST_COST, "weight": 38.0},
        {"type": "shrine", "cost": SHRINE_COST, "weight": 22.0},
        {"type": "blood_altar", "cost": BLOOD_ALTAR_COST, "weight": 14.0},
        {"type": "war_drum", "cost": WAR_DRUM_COST, "weight": 12.0},
        {"type": "furnace", "cost": FURNACE_COST, "weight": 8.0},
        {"type": "gambling", "cost": GAMBLING_COST, "weight": 10.0},
        {"type": "shop", "cost": SHOP_COST, "weight": 14.0}
    ]
    var attempts := 0
    while remaining >= SHRINE_COST and layout.size() < 6 and attempts < 20:
        attempts += 1
        var affordable: Array = []
        var total_weight := 0.0
        for candidate in candidates:
            if float(candidate["cost"]) <= remaining:
                affordable.append(candidate)
                total_weight += float(candidate["weight"])
        if affordable.is_empty():
            break
        var roll := rng.randf() * total_weight
        var chosen: Dictionary = affordable[affordable.size() - 1]
        for candidate in affordable:
            roll -= float(candidate["weight"])
            if roll <= 0.0:
                chosen = candidate
                break
        remaining -= float(chosen["cost"])
        layout.append({
            "type": chosen["type"],
            "position_x": rng.randf_range(0.18, 0.88),
            "position_y": rng.randf_range(0.55, 0.72)
        })
    return layout

static func instantiate_prop(prop_type: String) -> Node:
    var path: String = PROP_SCENES.get(prop_type, "")
    if path == "":
        return null
    var packed := load(path) as PackedScene
    if packed == null:
        return null
    return packed.instantiate()
