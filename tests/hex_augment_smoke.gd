extends Node

## Guards the hex augment layer: 30 data-driven hexes, 60/30/10 rarity weights,
## deterministic three-card offers, every silver/gold/prismatic mechanic, the
## RunState round trip, and the live stage-start + boss-trophy pick flow.

const HexDatabase := preload("res://game/scripts/combat/hex_database.gd")
const ItemDatabase := preload("res://game/scripts/item_database.gd")
const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const PLAYER := preload("res://game/scenes/characters/player.tscn")
const ENEMY := preload("res://game/scenes/enemies/enemy.tscn")
const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

class DummyEnemy extends Node2D:
    var current_health: int = 100000
    var maximum_health: int = 100000
    var damage_taken: int = 0
    var confused_for: float = 0.0

    func receive_authority_damage(amount: int, _source_position: Vector2) -> void:
        damage_taken += amount
        current_health = maxi(current_health - amount, 0)

    func take_damage(amount: int, source_position: Vector2 = global_position) -> void:
        receive_authority_damage(amount, source_position)

    func apply_confusion(duration: float) -> void:
        confused_for = maxf(confused_for, duration)

var _total: int = 0
var _failed: int = 0
var _arena: Node2D

func _ready() -> void:
    await get_tree().process_frame
    BattleAuthority.setup_host()
    _arena = Node2D.new()
    _arena.name = "HexTestArena"
    get_tree().root.add_child(_arena)
    _check_database()
    _check_offers()
    await _check_stat_hexes()
    await _check_gold_hexes()
    await _check_prismatic_hexes()
    _check_run_state()
    await _check_controller_flow()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

## ---------------------------------------------------------------- database

func _check_database() -> void:
    var hexes: Array = HexDatabase.all_hexes()
    _check("hex_count_30", hexes.size() == 30)
    var counts := {"silver": 0, "gold": 0, "prismatic": 0}
    var ids := {}
    var effects := {}
    var icons_ok := true
    var fields_ok := true
    for hex_entry in hexes:
        var rarity := str(hex_entry.get("rarity", ""))
        if counts.has(rarity):
            counts[rarity] = int(counts[rarity]) + 1
        ids[str(hex_entry.get("id", ""))] = true
        effects[str(hex_entry.get("effect", ""))] = true
        if str(hex_entry.get("name", "")) == "" or str(hex_entry.get("desc", "")) == "" \
                or str(hex_entry.get("name_en", "")) == "" or str(hex_entry.get("desc_en", "")) == "":
            fields_ok = false
        var icon_path := "res://assets/ui/icon/%s.png" % str(hex_entry.get("icon", ""))
        if not ResourceLoader.exists(icon_path):
            icons_ok = false
    _check("hex_unique_ids", ids.size() == 30)
    _check("hex_rarity_counts_12_10_8", int(counts["silver"]) == 12
        and int(counts["gold"]) == 10 and int(counts["prismatic"]) == 8)
    _check("hex_fields_bilingual", fields_ok)
    _check("hex_icons_exist", icons_ok)
    for effect in [
        "attack_speed", "move_speed", "crit_chance", "lifesteal", "armor",
        "kill_explosion", "dash_empower", "low_hp_rage", "double_cast",
        "summon_allies", "infinite_ult", "cheat_death", "item_double",
        "enemy_confusion",
    ]:
        _check("hex_effect_present:" + effect, effects.has(effect))
    _check("picks_per_run_3_layers", HexDatabase.picks_per_run(3) == 4)
    _check("picks_per_run_2_layers", HexDatabase.picks_per_run(2) == 3)

func _check_offers() -> void:
    var first := HexDatabase.roll_offers(12345, 3, [])
    var second := HexDatabase.roll_offers(12345, 3, [])
    _check("offers_deterministic", _ids_of(first) == _ids_of(second))
    _check("offers_three", first.size() == 3)
    _check("offers_distinct", _distinct(_ids_of(first)).size() == 3)
    var excluded := HexDatabase.roll_offers(12345, 3, ["H01", "H02", "H03"])
    var excluded_ids := _ids_of(excluded)
    _check("offers_exclude_owned", not excluded_ids.has("H01")
        and not excluded_ids.has("H02") and not excluded_ids.has("H03"))
    var sample := HexDatabase.sample_rarities(99, 3000)
    var silver_ratio := float(sample["silver"]) / 3000.0
    var gold_ratio := float(sample["gold"]) / 3000.0
    var prism_ratio := float(sample["prismatic"]) / 3000.0
    _check("rarity_silver_60pct", absf(silver_ratio - 0.60) < 0.04)
    _check("rarity_gold_30pct", absf(gold_ratio - 0.30) < 0.04)
    _check("rarity_prismatic_10pct", absf(prism_ratio - 0.10) < 0.03)
    var seen_rarities := {}
    for seed_value in range(40):
        for hex_entry in HexDatabase.roll_offers(seed_value, 3, []):
            seen_rarities[str(hex_entry.get("rarity", ""))] = true
    _check("offers_span_all_rarities", seen_rarities.size() == 3)

## ---------------------------------------------------------------- helpers

func _new_player() -> Node:
    var player_node := PLAYER.instantiate()
    _arena.add_child(player_node)
    player_node.global_position = Vector2(400, 500)
    player_node.set("gravity", 0.0)
    player_node.apply_character_data(CharacterDatabase.get_character("guanyu"))
    player_node.setup_network_owner(1, true)
    player_node.set_physics_process(false)
    return player_node

func _new_dummy(position_value: Vector2, health: int = 100000) -> DummyEnemy:
    var dummy := DummyEnemy.new()
    dummy.current_health = health
    dummy.maximum_health = health
    _arena.add_child(dummy)
    dummy.global_position = position_value
    dummy.add_to_group("enemies")
    return dummy

func _free_arena_children() -> void:
    for child in _arena.get_children():
        child.queue_free()

func _sum_damage(dummies: Array) -> int:
    var total := 0
    for dummy in dummies:
        if is_instance_valid(dummy):
            total += dummy.damage_taken
    return total

## ---------------------------------------------------------------- silver

func _check_stat_hexes() -> void:
    var player_node := _new_player()
    var base_hp: int = int(player_node.maximum_health)
    _check("hex_add_ok", player_node.receive_authority_hex("H01"))
    _check("hex_duplicate_rejected", not player_node.receive_authority_hex("H01"))
    _check("h01_attack_speed", absf(
        float(player_node._hex_runtime.attack_interval_multiplier()) - 1.0 / 1.15
    ) < 0.001)
    player_node.receive_authority_hex("H02")
    _check("h02_move_speed", absf(float(player_node._hex_move_multiplier()) - 1.10) < 0.001)
    player_node.receive_authority_hex("H03")
    _check("h03_crit_chance", absf(
        float(player_node._hex_runtime.bonus_crit_chance()) - 0.10
    ) < 0.001)
    player_node.receive_authority_hex("H04")
    _check("h04_lifesteal", absf(
        float(player_node._hex_runtime.lifesteal_ratio()) - 0.03
    ) < 0.001)
    player_node.receive_authority_hex("H05")
    _check("h05_armor", absf(float(player_node._hex_runtime.armor_flat()) - 20.0) < 0.001)
    player_node.receive_authority_hex("H06")
    _check("h06_attack_pct", absf(
        float(player_node._hex_runtime.damage_multiplier()) - 1.12
    ) < 0.001)
    player_node.receive_authority_hex("H07")
    _check("h07_max_health", int(player_node.maximum_health) == int(round(float(base_hp) * 1.15)))
    player_node.receive_authority_hex("H08")
    var rage_before: int = int(player_node.rage)
    player_node.add_rage(20)
    _check("h08_rage_gain", int(player_node.rage) - rage_before == 25)
    player_node.receive_authority_hex("H09")
    _check("h09_skill_pct", absf(float(player_node.hex_skill_multiplier()) - 1.15) < 0.001)
    player_node.receive_authority_hex("H10")
    _check("h10_cooldown", absf(float(player_node._hex_cooldown_multiplier()) - 0.90) < 0.001)
    player_node.receive_authority_hex("H11")
    _check("h11_damage_reduction", absf(
        float(player_node._hex_runtime.damage_taken_multiplier()) - 0.92
    ) < 0.001)
    player_node.receive_authority_hex("H12")
    _check("h12_gold_gain", absf(float(player_node._hex_gold_multiplier()) - 1.20) < 0.001)
    # Armor then 8% reduction: (100 - 20) * 0.92 = 73.6 -> 74.
    player_node.invulnerable_time_left = 0.0
    var hp_before: int = int(player_node.current_health)
    BattleAuthority.request_player_damage(1, 100, player_node.global_position)
    await get_tree().process_frame
    _check("h05_h11_mitigate_damage", hp_before - int(player_node.current_health) == 74)
    player_node.queue_free()
    await get_tree().process_frame

## ---------------------------------------------------------------- gold

func _check_gold_hexes() -> void:
    var player_node := _new_player()
    var attack_power: int = int(player_node.attack_damage)
    player_node.receive_authority_hex("H13")
    player_node.receive_authority_hex("H14")
    var source_dummy := _new_dummy(player_node.global_position + Vector2(60, 0), 1000)
    var splash_dummy := _new_dummy(player_node.global_position + Vector2(110, 0), 100000)
    CombatEventBus.emit_event("kill", player_node, {
        "target": source_dummy,
        "target_id": source_dummy.get_instance_id(),
        "position": source_dummy.global_position,
    })
    _check("h13_kill_explosion", splash_dummy.damage_taken == int(round(float(attack_power) * 0.6)))
    player_node.roll_finished.emit()
    _check("h14_dash_empower_ready", absf(
        float(player_node._hex_runtime.consume_dash_empower()) - 0.8
    ) < 0.001)
    _check("h14_dash_empower_consumed", absf(
        float(player_node._hex_runtime.consume_dash_empower())
    ) < 0.001)

    player_node.receive_authority_hex("H15")
    player_node.current_health = int(float(player_node.maximum_health) * 0.2)
    _check("h15_low_hp_damage", absf(
        float(player_node._hex_runtime.damage_multiplier()) - 1.35
    ) < 0.001)
    _check("h15_low_hp_attack_speed", absf(
        float(player_node._hex_runtime.attack_interval_multiplier()) - 1.0 / 1.2
    ) < 0.001)
    player_node.current_health = int(player_node.maximum_health)

    player_node.receive_authority_hex("H16")
    var cone_dummy := _new_dummy(player_node.global_position + Vector2(70, 0), 100000)
    var before_double: int = cone_dummy.damage_taken
    player_node._hex_runtime.schedule_double_cast(1)
    await get_tree().create_timer(0.7).timeout
    _check("h16_double_cast_recalls_skill", cone_dummy.damage_taken > before_double)

    player_node.receive_authority_hex("H17")
    player_node._hex_runtime._kill_counter = 9
    CombatEventBus.emit_event("kill", player_node, {
        "target": source_dummy,
        "target_id": source_dummy.get_instance_id(),
        "position": source_dummy.global_position,
    })
    await get_tree().process_frame
    var ally_count := 0
    for child in _arena.get_children():
        if str(child.name).begins_with("HexAlly_"):
            ally_count += 1
    _check("h17_summon_two_allies", ally_count == 2)

    player_node.receive_authority_hex("H18")
    var weak_dummy := _new_dummy(player_node.global_position + Vector2(40, 0), 1000)
    weak_dummy.current_health = 200
    _check("h18_execute_bonus", absf(
        float(player_node._hex_runtime.damage_multiplier(weak_dummy)) - 1.40
    ) < 0.001)
    weak_dummy.current_health = 900
    _check("h18_execute_not_on_healthy", absf(
        float(player_node._hex_runtime.damage_multiplier(weak_dummy)) - 1.0
    ) < 0.001)

    player_node.receive_authority_hex("H19")
    var wave_dummy := _new_dummy(player_node.global_position + Vector2(150, 0), 100000)
    var wave_before: int = wave_dummy.damage_taken
    player_node._hex_runtime.notify_combo_finisher(player_node.global_position, 1)
    _check("h19_combo_wave", wave_dummy.damage_taken - wave_before
        == int(round(float(attack_power) * 0.8)))

    player_node.receive_authority_hex("H20")
    var crit_dummy := _new_dummy(player_node.global_position + Vector2(30, 0), 100000)
    var crit_before: int = crit_dummy.damage_taken
    CombatEventBus.emit_event("crit", player_node, {
        "target": source_dummy,
        "target_id": source_dummy.get_instance_id(),
        "position": player_node.global_position,
    })
    _check("h20_crit_splash", crit_dummy.damage_taken - crit_before
        == int(round(float(attack_power) * 0.5)))

    player_node.receive_authority_hex("H22")
    player_node._slot_cooldowns[0] = 5.0
    CombatEventBus.emit_event("kill", player_node, {
        "target": source_dummy,
        "target_id": source_dummy.get_instance_id(),
        "position": source_dummy.global_position,
    })
    _check("h22_kill_cdr", absf(float(player_node._slot_cooldowns[0]) - 3.5) < 0.001)

    player_node.receive_authority_hex("H27")
    player_node.current_health = int(player_node.maximum_health) - 500
    var atk_before: int = int(player_node.attack_damage)
    var hp_snow_before: int = int(player_node.current_health)
    CombatEventBus.emit_event("kill", player_node, {
        "target": source_dummy,
        "target_id": source_dummy.get_instance_id(),
        "position": source_dummy.global_position,
    })
    _check("h27_snowball_attack", int(player_node.attack_damage) == atk_before + 2)
    _check("h27_snowball_heal", int(player_node.current_health) > hp_snow_before)

    player_node.receive_authority_hex("H28")
    var dummies: Array = []
    for dummy in _arena.get_children():
        if dummy is DummyEnemy and is_instance_valid(dummy):
            dummies.append(dummy)
    var thunder_before := _sum_damage(dummies)
    for _i in 4:
        player_node._hex_runtime.notify_basic_attack()
    _check("h28_no_thunder_before_fifth", _sum_damage(dummies) == thunder_before)
    player_node._hex_runtime.notify_basic_attack()
    _check("h28_fifth_attack_thunder", _sum_damage(dummies) > thunder_before)

    player_node.receive_authority_hex("H29")
    _check("h29_dash_cooldown", absf(
        float(player_node._hex_dash_cooldown_multiplier()) - 0.4
    ) < 0.001)
    var dash_before := _sum_damage(dummies)
    player_node.roll_started.emit(1)
    _check("h29_dash_damage", _sum_damage(dummies) > dash_before)

    player_node.receive_authority_hex("H30")
    _check("h30_damage_up", absf(
        float(player_node._hex_runtime.damage_multiplier()) - 1.25
    ) < 0.001)
    _check("h30_damage_taken_up", absf(
        float(player_node._hex_runtime.damage_taken_multiplier()) - 1.10
    ) < 0.001)

    _free_arena_children()
    await get_tree().process_frame

## ---------------------------------------------------------------- prismatic

func _check_prismatic_hexes() -> void:
    var player_node := _new_player()
    player_node.receive_authority_hex("H25")
    _check("h25_item_multiplier", absf(float(player_node._hex_item_multiplier()) - 2.0) < 0.001)
    var damage_item := {}
    for item in ItemDatabase.ITEMS:
        if str(item.get("effect_type", "")) == "max_health" and not bool(item.get("talisman", false)) \
                and not ItemDatabase.is_relic(item):
            damage_item = item
            break
    _check("h25_found_stat_item", not damage_item.is_empty())
    if not damage_item.is_empty():
        var value = damage_item.get("value", 0)
        if value is float:
            value = int(value)
        var hp_before: int = int(player_node.maximum_health)
        player_node.receive_authority_item(damage_item)
        _check("h25_item_stat_doubled", int(player_node.maximum_health) - hp_before == int(value) * 2)
        var base_stack := float(damage_item.get("value", 0)) * float(player_node._item_runtime.stack_count(str(damage_item["id"])))
        _check("h25_item_stack_value_doubled", absf(
            float(player_node._item_runtime.get_stack_value(str(damage_item["id"]))) - base_stack * 2.0
        ) < 0.01)

    player_node.receive_authority_hex("H26")
    var dummy := _new_dummy(player_node.global_position + Vector2(60, 0), 100000)
    CombatEventBus.emit_event("hit", player_node, {
        "target": dummy,
        "target_id": dummy.get_instance_id(),
        "amount": 100,
        "attack_kind": "basic",
        "position": dummy.global_position,
    })
    _check("h26_hit_applies_confusion", absf(dummy.confused_for - 4.0) < 0.001)
    var enemy_a := ENEMY.instantiate()
    var enemy_b := ENEMY.instantiate()
    _arena.add_child(enemy_a)
    _arena.add_child(enemy_b)
    enemy_a.global_position = Vector2(700, 500)
    enemy_b.global_position = Vector2(760, 500)
    enemy_a.add_to_group("enemies")
    enemy_b.add_to_group("enemies")
    await get_tree().process_frame
    enemy_a.apply_confusion(4.0)
    _check("h26_enemy_confused_flag", enemy_a.is_confused())
    _check("h26_enemy_targets_other_enemy", enemy_a._find_nearest_player() == enemy_b)
    enemy_a.queue_free()
    enemy_b.queue_free()

    player_node.receive_authority_hex("H21")
    player_node.velocity = Vector2.ZERO
    player_node._hex_runtime._last_position = player_node.global_position
    player_node.shield_points = 0
    await get_tree().create_timer(1.9).timeout
    _check("h21_stand_shield", int(player_node.shield_points) > 0)

    player_node.receive_authority_hex("H23")
    _check("h23_ult_free", bool(player_node._hex_runtime.ult_is_free()))
    _check("h23_ult_cooldown_halved", absf(
        float(player_node._hex_ult_cooldown_multiplier()) - 0.5
    ) < 0.001)
    player_node.rage = 100
    player_node.current_health = int(player_node.maximum_health)
    player_node._use_ultimate()
    await get_tree().create_timer(1.0).timeout
    _check("h23_ult_keeps_rage", int(player_node.rage) == 100)
    _check("h23_ult_sets_cooldown", float(player_node._ult_cooldown_left) > 0.0)

    player_node.receive_authority_hex("H24")
    player_node.invulnerable_time_left = 0.0
    player_node.current_health = 10
    player_node.shield_points = 0
    BattleAuthority.request_player_damage(1, 99999, player_node.global_position)
    await get_tree().process_frame
    _check("h24_cheat_death_revives", int(player_node.current_health)
        == maxi(int(round(float(player_node.maximum_health) * 0.5)), 1)
        and not bool(player_node.is_downed))
    player_node.invulnerable_time_left = 0.0
    BattleAuthority.request_player_damage(1, 99999, player_node.global_position)
    await get_tree().process_frame
    _check("h24_cheat_death_once_only", bool(player_node.is_downed))

    _free_arena_children()
    await get_tree().process_frame

## ---------------------------------------------------------------- run state

func _check_run_state() -> void:
    RunState.begin_run(50)
    RunState.hex_ids = ["H01", "H13"]
    RunState.hex_offer_keys = ["stage:c1_camp:0:0"]
    RunState.hex_choices_made = 2
    var data: Dictionary = RunState.to_dict()
    RunState.end_run()
    _check("run_state_hex_cleared", RunState.hex_ids.is_empty()
        and RunState.hex_choices_made == 0 and RunState.hex_offer_keys.is_empty())
    RunState.from_dict(data)
    _check("run_state_hex_roundtrip", RunState.hex_ids == ["H01", "H13"]
        and RunState.hex_offer_keys.has("stage:c1_camp:0:0")
        and RunState.hex_choices_made == 2)
    var player_node := _new_player()
    RunState.apply_to_player(player_node)
    _check("run_state_applies_hexes", player_node.hex_ids.size() == 2
        and player_node.hex_ids.has("H13"))
    _check("run_state_applied_effect", absf(
        float(player_node._hex_runtime.attack_interval_multiplier()) - 1.0 / 1.15
    ) < 0.001)
    RunState.end_run()
    player_node.queue_free()

## ---------------------------------------------------------------- controller

func _check_controller_flow() -> void:
    Progression.unlocked_chapters = [
        "chapter1", "chapter2", "chapter3", "chapter4", "chapter5",
        "hidden_nazhong", "hidden_beimang",
    ]
    Progression.chapter_layer_progress.clear()
    GameState.selected_character = "guanyu"
    GameState.selected_difficulty = 1
    RunState.begin_run()

    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    scene.set("run_seed", 4242)
    scene.set("map_layer", 0)
    scene.set("force_hex_choice_for_test", true)
    scene.set("force_pacing_for_test", true)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    for _i in 4:
        await get_tree().physics_frame

    var director: Node = scene.get("wave_director")
    var rooms: Node = scene.get("room_manager")
    var player_node: Node = scene.get("player")
    _check("ctrl_hex_offer_open", bool(scene.get("_hex_choice_pending")))
    var panel: Node = scene.get("_hex_panel")
    _check("ctrl_hex_panel_visible", panel != null and bool(panel.call("is_open")))
    var offers: Array = panel.call("get_offers") if panel != null else []
    _check("ctrl_hex_three_offers", offers.size() == 3)
    _check("ctrl_hex_three_distinct", _distinct(_ids_of(offers)).size() == 3)
    _check("ctrl_wave_paused_during_pick", director != null and not director.is_physics_processing())
    var plan: Dictionary = scene.get("_pacing_plan")
    var plan_waves: int = (plan.get("waves", []) as Array).size()
    _check("ctrl_pacing_plan_built", plan_waves >= 3)
    _check("ctrl_room_graph_uses_plan", rooms != null and director != null
        and int(director.call("total_waves")) == plan_waves
        and int(rooms.get("total_rooms")) >= plan_waves + 1)
    _check("ctrl_room_graph_has_branches", rooms != null
        and (rooms.get("nodes") as Array).size() > plan_waves)
    var pick_id := str(offers[0].get("id", ""))
    panel.call("choose_index", 0)
    await get_tree().process_frame
    await get_tree().process_frame
    _check("ctrl_hex_applied_to_player", player_node != null and player_node.hex_ids.has(pick_id))
    _check("ctrl_hex_recorded_in_run", RunState.hex_choices_made == 1
        and RunState.hex_ids.has(pick_id))
    _check("ctrl_wave_resumed", director != null and director.is_physics_processing())
    _check("ctrl_hex_panel_closed", panel != null and not bool(panel.call("is_open")))
    scene.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

    # Boss stage: stage-start pick, then the boss-trophy pick gates the result.
    var boss_scene := BATTLE.instantiate()
    boss_scene.set("chapter_id", "chapter1")
    boss_scene.set("level_id", "c1_boss")
    boss_scene.set("level_type", "boss")
    boss_scene.set("objective_type", "boss")
    boss_scene.set("is_boss_level", true)
    boss_scene.set("difficulty", 1)
    boss_scene.set("selected_character", "guanyu")
    boss_scene.set("run_seed", 4242)
    boss_scene.set("map_layer", 2)
    boss_scene.set("force_hex_choice_for_test", true)
    boss_scene.set("force_pacing_for_test", true)
    get_tree().root.add_child(boss_scene)
    get_tree().current_scene = boss_scene
    for _i in 4:
        await get_tree().physics_frame
    _check("boss_stage_offer_open", bool(boss_scene.get("_hex_choice_pending")))
    var boss_panel: Node = boss_scene.get("_hex_panel")
    var boss_offers: Array = boss_panel.call("get_offers") if boss_panel != null else []
    _check("boss_stage_offers_three", boss_offers.size() == 3)
    boss_panel.call("choose_index", 0)
    await get_tree().process_frame
    await get_tree().process_frame
    _check("boss_stage_pick_applied", int((boss_scene.get("player") as Node).hex_ids.size()) == 2)

    boss_scene.call("_on_boss_defeated")
    await get_tree().process_frame
    _check("boss_reward_offer_open", bool(boss_scene.get("_hex_choice_pending")))
    _check("boss_result_waits_for_pick", not bool(boss_scene.get("_result_shown")))
    var reward_offers: Array = boss_panel.call("get_offers") if boss_panel != null else []
    _check("boss_reward_offers_three", reward_offers.size() == 3)
    boss_panel.call("choose_index", 0)
    await get_tree().process_frame
    await get_tree().process_frame
    _check("boss_result_shown_after_pick", bool(boss_scene.get("_result_shown")))
    _check("boss_reward_applied", int((boss_scene.get("player") as Node).hex_ids.size()) == 3)
    _check("boss_run_three_picks_total", RunState.hex_choices_made == 3)
    var hud: Node = boss_scene.get_node_or_null("HUD")
    _check("hud_hex_bar_visible", hud != null and hud.get("hex_chip") != null
        and (hud.get("hex_chip") as Panel).visible)
    _check("hud_hex_icons_three", hud != null and (hud.get("_hex_icon_nodes") as Array).size() == 3)
    boss_scene.queue_free()
    await get_tree().process_frame
    RunState.end_run()

func _ids_of(entries: Array) -> Array:
    var ids: Array = []
    for entry in entries:
        ids.append(str(entry.get("id", "")))
    return ids

func _distinct(values: Array) -> Array:
    var seen: Array = []
    for value in values:
        if not seen.has(value):
            seen.append(value)
    return seen

func _check(label: String, condition: bool) -> void:
    _total += 1
    if not condition:
        _failed += 1
        print("FAIL " + label)
