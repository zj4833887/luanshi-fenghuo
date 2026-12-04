extends Node

## Verifies room rewards actually differentiate the room kinds. Before this
## existed, clearing an elite room and clearing a battle room paid exactly the
## same (nothing), so the branch choice on the map was cosmetic.

const RoomRewards := preload("res://game/scripts/campaign/room_rewards.gd")
const RoomGraph := preload("res://game/scripts/campaign/room_graph.gd")
const ItemDatabase := preload("res://game/scripts/item_database.gd")
const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const LevelWaveDirector := preload("res://game/scripts/campaign/level_wave_director.gd")

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame

    # --- gold scales with kind and depth ---
    _check("battle_pays_gold", RoomRewards.gold_for("battle", 0) > 0)
    _check("elite_pays_more_than_battle",
        RoomRewards.gold_for("elite", 2) > RoomRewards.gold_for("battle", 2))
    _check("treasure_pays_most",
        RoomRewards.gold_for("treasure", 2) > RoomRewards.gold_for("elite", 2))
    _check("deeper_rooms_pay_more",
        RoomRewards.gold_for("battle", 4) > RoomRewards.gold_for("battle", 0))
    _check("boss_pays_nothing_here", RoomRewards.gold_for("boss", 5) == 0)
    _check("start_pays_nothing_here", RoomRewards.gold_for("start", 0) == 0)

    # --- item counts ---
    var rng := RandomNumberGenerator.new()
    rng.seed = 99
    _check("elite_always_drops_an_item", RoomRewards.item_count_for("elite", rng) == 1)
    _check("treasure_drops_two_items",
        RoomRewards.item_count_for("treasure", rng) == 2)

    # Battle rooms are probabilistic; over many rolls it must sometimes pay and
    # sometimes not, otherwise the "occasional drop" is a lie.
    var battle_drops := 0
    var battle_rolls := 400
    for _i in battle_rolls:
        battle_drops += RoomRewards.item_count_for("battle", rng)
    _check("battle_drops_sometimes", battle_drops > 0)
    _check("battle_does_not_always_drop", battle_drops < battle_rolls)

    # --- determinism: same seed and node must pay identically ---
    var a: Dictionary = RoomRewards.for_room("elite", 2, 12345, 7)
    var b: Dictionary = RoomRewards.for_room("elite", 2, 12345, 7)
    _check("reward_is_deterministic", a == b)
    var c: Dictionary = RoomRewards.for_room("elite", 2, 12345, 8)
    _check("different_node_differs", a.get("gold") != c.get("gold")
        or a.get("items") != c.get("items"))
    var d: Dictionary = RoomRewards.for_room("elite", 2, 999, 7)
    _check("different_seed_differs", a.get("items") != d.get("items")
        or a.get("gold") != d.get("gold"))

    # --- rarity bias: elite/treasure must actually roll better tiers ---
    var battle_rarities := _sample_rarities("battle", 600)
    var elite_rarities := _sample_rarities("elite", 600)
    var treasure_rarities := _sample_rarities("treasure", 600)
    var battle_red := float(battle_rarities.get("红", 0))
    var elite_red := float(elite_rarities.get("红", 0))
    var treasure_red := float(treasure_rarities.get("红", 0))
    _check("elite_rolls_more_red_than_battle", elite_red > battle_red)
    _check("treasure_rolls_more_red_than_elite", treasure_red >= elite_red)
    print("INFO red share battle=%.1f%% elite=%.1f%% treasure=%.1f%%"
        % [battle_red, elite_red, treasure_red])

    # --- every picked id must be a real, non-relic, non-talisman item ---
    var bad_ids: Array[String] = []
    var pick_rng := RandomNumberGenerator.new()
    pick_rng.seed = 4242
    for kind in ["battle", "elite", "treasure"]:
        for _i in 120:
            var item_id := RoomRewards.pick_item(kind, pick_rng)
            var item: Dictionary = ItemDatabase.get_item(item_id)
            if item.is_empty():
                bad_ids.append("%s:%s" % [kind, item_id])
                continue
            if ItemDatabase.is_relic(item) or bool(item.get("talisman", false)):
                bad_ids.append("%s:%s(relic/talisman)" % [kind, item_id])
    _check("picked_items_are_valid", bad_ids.is_empty())
    if not bad_ids.is_empty():
        print("BAD ITEMS: %s" % str(bad_ids.slice(0, 5)))

    # --- description is readable and empty when nothing is paid ---
    var sample: Dictionary = RoomRewards.for_room("treasure", 3, 7, 2)
    _check("description_mentions_gold", RoomRewards.describe(sample).find("金") >= 0)
    _check("boss_description_empty", RoomRewards.describe({"gold": 0, "items": []}) == "")

    # --- graph kinds map onto reward kinds ---
    var graph: Dictionary = RoomGraph.build(5, true, 2026)
    var kinds_seen := {}
    for node in graph["nodes"]:
        kinds_seen[str(node.get("kind", ""))] = true
    _check("graph_produces_elite_or_treasure",
        kinds_seen.has(RoomGraph.KIND_ELITE) or kinds_seen.has(RoomGraph.KIND_TREASURE))

    # --- elite rooms are mechanically harder, not just recoloured ---
    var director := LevelWaveDirector.new()
    add_child(director)
    _check("director_defaults_to_non_elite", not bool(director.call("is_elite_room")))
    director.call("set_elite_room", true)
    _check("director_accepts_elite_flag", bool(director.call("is_elite_room")))
    director.call("set_elite_room", false)
    _check("director_clears_elite_flag", not bool(director.call("is_elite_room")))
    director.queue_free()

    # --- treasure rooms must not spawn combat at all ---
    var treasure_node := {"kind": RoomGraph.KIND_TREASURE, "layer": 2, "wave": 2}
    var elite_node := {"kind": RoomGraph.KIND_ELITE, "layer": 2, "wave": 2}
    _check("treasure_has_no_combat", not RoomGraph.has_combat(treasure_node))
    _check("elite_has_combat", RoomGraph.has_combat(elite_node))

    # --- live scene: the trait host must actually be attached to the player ---
    var battle := BATTLE.instantiate()
    battle.set(chapter_id, chapter1)
    battle.set(level_id, c1_camp)
    battle.set(level_type, battle)
    battle.set(objective_type, survive)
    battle.set(is_boss_level, false)
    battle.set(difficulty, 1)
    battle.set(selected_character, guanyu)
    battle.set(run_seed, 2026)
    get_tree().root.add_child(battle)
    get_tree().current_scene = battle
    for _i in 4:
        await get_tree().physics_frame
    var live_player: Node = battle.get(player)
    _check(player_has_trait_host, live_player != null
        and live_player.get_node_or_null(HeroTraits) != null)
    if live_player != null:
        var host := live_player.get_node_or_null(HeroTraits)
        if host != null:
            _check(trait_host_reports_guanyu,
                str(host.call(describe).get(passive, ")) != ")
            _check(trait_host_variant_locked, not bool(host.call(variant_unlocked)))
            _check(trait_host_unlocks, bool(host.call(unlock_variant)))
            _check(trait_host_unlock_is_idempotent, not bool(host.call(unlock_variant)))
    battle.queue_free()
    await get_tree().process_frame

    _finish()

func _sample_rarities(kind: String, samples: int) -> Dictionary:
    var counts := {}
    var rng := RandomNumberGenerator.new()
    rng.seed = 777
    for _i in samples:
        var item_id := RoomRewards.pick_item(kind, rng)
        var item: Dictionary = ItemDatabase.get_item(item_id)
        if item.is_empty():
            continue
        var rarity := str(item.get("rarity", "?"))
        counts[rarity] = float(counts.get(rarity, 0)) + 1.0
    # Convert to percentages so the comparison is scale free.
    for key in counts.keys():
        counts[key] = float(counts[key]) / float(samples) * 100.0
    return counts

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
