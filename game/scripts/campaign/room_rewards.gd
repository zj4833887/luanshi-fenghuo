extends RefCounted

## Per-room rewards. Until now a room clear dropped nothing at all -- the only
## reward was the end-of-level payout -- which meant the branching map's elite and
## treasure rooms were pure decoration: the door choice carried no risk/reward.
##
## Reward by room kind:
##   battle   -- small gold, common item more often than it used to
##   elite    -- already harder from double affixes; pays guaranteed gold plus
##               two items rolled with a rare-tier bias
##   treasure -- no fight at all, pays the richest gold and three items
##   boss     -- handled by the existing boss relic path, not here
##
## Gold scales with the room's depth so late rooms are worth more, and the whole
## roll is deterministic in (run_seed, node_id) so host and client agree without
## syncing anything.

const ItemDatabase := preload("res://game/scripts/item_database.gd")

const BASE_GOLD := {
    "battle": 8,
    "elite": 18,
    "treasure": 26,
}
const GOLD_PER_DEPTH := {
    "battle": 3,
    "elite": 6,
    "treasure": 9,
}
## Chance an item drops, by kind. Elite and treasure pay a fixed count.
const ITEM_CHANCE := {
    "battle": 0.55,
}
const ELITE_ITEM_COUNT := 2
const TREASURE_ITEM_COUNT := 3

## Rarity weights per kind. Treasure and elite bias upward, which is exactly the
## payoff the player is choosing when they walk through that door.
const RARITY_WEIGHTS := {
    "battle": {"白": 55.0, "绿": 32.0, "红": 13.0},
    "elite": {"白": 15.0, "绿": 45.0, "红": 40.0},
    "treasure": {"白": 5.0, "绿": 35.0, "红": 60.0},
}

static func gold_for(kind: String, depth: int) -> int:
    var base := int(BASE_GOLD.get(kind, 0))
    if base <= 0:
        return 0
    var per := int(GOLD_PER_DEPTH.get(kind, 0))
    return base + per * maxi(depth, 0)

static func item_count_for(kind: String, rng: RandomNumberGenerator) -> int:
    if kind == "treasure":
        return TREASURE_ITEM_COUNT
    if kind == "elite":
        return ELITE_ITEM_COUNT
    var chance := float(ITEM_CHANCE.get(kind, 0.0))
    if chance <= 0.0:
        return 0
    if chance >= 1.0:
        return 1
    return 1 if rng.randf() < chance else 0

## All ordinary (non-relic, non-talisman) items of a rarity tier.
static func items_of_rarity(rarity: String) -> Array:
    var pool: Array = []
    for item in ItemDatabase.ITEMS:
        if str(item.get("rarity", "")) != rarity:
            continue
        if bool(item.get("talisman", false)) or ItemDatabase.is_relic(item):
            continue
        pool.append(item)
    return pool

## Picks an item honouring the kind's rarity weights. Falls back to the ordinary
## pool when the weighted pick lands on a tier with nothing in it, so a room never
## silently pays nothing.
static func pick_item(kind: String, rng: RandomNumberGenerator) -> String:
    var weights: Dictionary = RARITY_WEIGHTS.get(kind, RARITY_WEIGHTS["battle"])
    var usable: Array = []
    var total := 0.0
    for rarity in weights.keys():
        var pool := items_of_rarity(str(rarity))
        if pool.is_empty():
            continue
        usable.append({"rarity": str(rarity), "pool": pool, "weight": float(weights[rarity])})
        total += float(weights[rarity])
    if usable.is_empty() or total <= 0.0:
        return str(ItemDatabase.get_random_normal_item().get("id", ""))
    var roll := rng.randf() * total
    for entry in usable:
        roll -= float(entry["weight"])
        if roll <= 0.0:
            var pool: Array = entry["pool"]
            return str(pool[rng.randi() % pool.size()].get("id", ""))
    var last: Array = usable[usable.size() - 1]["pool"]
    return str(last[rng.randi() % last.size()].get("id", ""))

## Full reward for one room. Deterministic in (run_seed, node_id, kind), so the
## host and every client compute the same payout without a round trip.
static func for_room(kind: String, depth: int, run_seed: int, node_id: int) -> Dictionary:
    if kind == "boss" or kind == "exit" or kind == "start":
        return {"gold": 0, "items": [], "kind": kind}
    var rng := RandomNumberGenerator.new()
    rng.seed = run_seed * 7919 + node_id * 104729 + kind.hash()
    var gold := gold_for(kind, depth)
    var items: Array = []
    var count := item_count_for(kind, rng)
    for _i in count:
        var item_id := pick_item(kind, rng)
        if item_id != "" and not items.has(item_id):
            items.append(item_id)
    return {"gold": gold, "items": items, "kind": kind}

## One-line description shown when a room is cleared.
static func describe(reward: Dictionary) -> String:
    var gold := int(reward.get("gold", 0))
    var items: Array = reward.get("items", [])
    var parts: Array[String] = []
    if gold > 0:
        parts.append("+%d 金" % gold)
    if not items.is_empty():
        var names: Array[String] = []
        for item_id in items:
            var item: Dictionary = ItemDatabase.get_item(str(item_id))
            names.append(str(item.get("name", item_id)))
        parts.append("、".join(names))
    if parts.is_empty():
        return ""
    return "获得 " + "，".join(parts)
