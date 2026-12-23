extends Node

const BossArenaScript := preload("res://game/scripts/environment/boss_arena.gd")
const BossDatabase := preload("res://game/scripts/campaign/boss_database.gd")
const BalanceConfig := preload("res://game/scripts/campaign/balance_config.gd")
const BossScript := preload("res://game/scripts/enemies/boss_generic.gd")
const BOSS_SCENE := preload("res://game/scenes/enemies/boss_generic.tscn")
const PLAYER := preload("res://game/scenes/characters/player.tscn")
const ENEMY := preload("res://game/scenes/enemies/enemy.tscn")
const EnemyAffix := preload("res://game/scripts/enemies/enemy_affix.gd")
const ShopPanel := preload("res://game/scripts/ui/shop_panel.gd")
const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const AudioDirectorScript := preload("res://game/scripts/audio/audio_director.gd")

const OWNER_ID := 43

var _total: int = 0
var _failed: int = 0
var player: Node

func _ready() -> void:
    await get_tree().process_frame
    BattleAuthority.setup_host()
    player = PLAYER.instantiate()
    get_tree().root.add_child(player)
    player.setup_network_owner(OWNER_ID, true)
    await get_tree().process_frame
    await get_tree().physics_frame

    _test_profiles()
    await _test_balance_curves()
    await _test_boss_scaling_uses_balance()
    await _test_arena_hazards_damage()
    await _test_boss_level_mounting()
    _test_audio_mapping()

    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _test_profiles() -> void:
    var kinds := {}
    for boss_id in BossDatabase.get_boss_ids():
        var id := str(boss_id)
        var profile: Dictionary = BossArenaScript.BOSS_PROFILES.get(id, {})
        _check("%s:arena_profile" % id, not profile.is_empty())
        if profile.is_empty():
            continue
        var kind := str(profile.get("kind", ""))
        kinds[kind] = true
        var has_radius := float(profile.get("radius", 0.0)) > 0.0
        var has_lane := float(profile.get("half_width", 0.0)) > 0.0
        _check("%s:arena_kind" % id, kind != "")
        _check("%s:arena_timing" % id,
            float(profile.get("interval", 0.0)) > 0.0
            and float(profile.get("telegraph", 0.0)) > 0.0)
        _check("%s:arena_damage" % id, int(profile.get("damage", 0)) > 0)
        _check("%s:arena_shape" % id, has_radius or has_lane)
        _check("%s:arena_color" % id, profile.has("color"))
    _check("distinct_boss_hazard_kinds", kinds.size() >= 6)

    var chapter_probe := BossArenaScript.new()
    chapter_probe.setup("", "chapter4", 1)
    _check("chapter_fallback_profile", chapter_probe.get_hazard_kind() == "fire_tide")
    chapter_probe.free()

func _test_balance_curves() -> void:
    _check("difficulty5_health_matches_148",
        is_equal_approx(BalanceConfig.difficulty_health_multiplier(5), 1.48))
    _check("solo_squad_health_unchanged",
        is_equal_approx(BalanceConfig.squad_health_multiplier(1), 1.0))
    var duo_health := BalanceConfig.squad_health_multiplier(2)
    var quad_health := BalanceConfig.squad_health_multiplier(4)
    _check("quad_health_above_duo", quad_health > duo_health)
    _check("quad_health_within_cap",
        quad_health <= float(BalanceConfig.SQUAD_SCALING["max_health_multiplier"]))
    var quad_interval := BalanceConfig.squad_skill_interval_multiplier(4)
    _check("quad_cadence_floor",
        quad_interval >= float(BalanceConfig.SQUAD_SCALING["min_ability_multiplier"]) - 0.001)
    _check("elite_affix_chance_scales",
        BalanceConfig.elite_affix_chance(10) > BalanceConfig.elite_affix_chance(0))
    _check("elite_affix_chance_capped",
        BalanceConfig.elite_affix_chance(99)
            <= float(BalanceConfig.ELITE_SPAWN["max_affix_chance"]) + 0.001)
    _check("drop_curve_elite", int(BalanceConfig.DROPS["elite_item_count"]) == 2)
    _check("drop_curve_treasure", int(BalanceConfig.DROPS["treasure_item_count"]) == 3)
    _check("shop_prices_ascending",
        BalanceConfig.shop_price("G05") < BalanceConfig.shop_price("H05")
            and BalanceConfig.shop_price("H05") < BalanceConfig.shop_price("R06"))

    var catalog_matches := true
    for entry in ShopPanel.CATALOG:
        if BalanceConfig.shop_price(str(entry.get("id", ""))) != int(entry.get("price", -1)):
            catalog_matches = false
    _check("shop_catalog_matches_balance_config", catalog_matches)

    var enemy := ENEMY.instantiate()
    get_tree().root.add_child(enemy)
    await get_tree().process_frame
    var base_health := int(enemy.maximum_health)
    EnemyAffix.apply(enemy, {"id": "shielded", "name": "护盾"})
    _check("shielded_health_matches_balance",
        int(enemy.maximum_health) == int(float(base_health) * 1.6))
    enemy.queue_free()
    await get_tree().process_frame

    var frenzy_enemy := ENEMY.instantiate()
    get_tree().root.add_child(frenzy_enemy)
    await get_tree().process_frame
    var base_damage := int(frenzy_enemy.attack_damage)
    EnemyAffix.apply(frenzy_enemy, {"id": "frenzied", "name": "狂暴"})
    _check("frenzied_damage_matches_balance",
        int(frenzy_enemy.attack_damage) == int(float(base_damage) * 1.5))
    frenzy_enemy.queue_free()
    await get_tree().process_frame

func _test_boss_scaling_uses_balance() -> void:
    var boss = BOSS_SCENE.instantiate()
    add_child(boss)
    boss.configure("zhangjiao")
    await get_tree().process_frame
    var base_health := int(boss.maximum_health)
    boss.call("apply_run_difficulty", 5)
    _check("boss_difficulty_uses_balance_config",
        int(boss.maximum_health)
            == int(round(float(base_health) * BalanceConfig.difficulty_health_multiplier(5))))
    boss.queue_free()
    await get_tree().process_frame

    var squad_boss = BOSS_SCENE.instantiate()
    add_child(squad_boss)
    squad_boss.configure("zhangjiao")
    await get_tree().process_frame
    var solo_health := int(squad_boss.maximum_health)
    var solo_interval := float(squad_boss.call("get_skill_interval"))
    squad_boss.call("apply_squad_size", 4)
    _check("boss_squad_uses_balance_config",
        int(squad_boss.maximum_health)
            == int(round(float(solo_health) * BalanceConfig.squad_health_multiplier(4))))
    var expected_interval := solo_interval * BalanceConfig.squad_skill_interval_multiplier(4)
    _check("boss_squad_interval_uses_balance_config",
        absf(float(squad_boss.call("get_skill_interval")) - expected_interval) < 0.001)
    _check("boss_script_constants_match_balance",
        is_equal_approx(BossScript.MAX_BOSS_SQUAD_MULTIPLIER,
            float(BalanceConfig.SQUAD_SCALING["max_health_multiplier"]))
        and is_equal_approx(BossScript.MIN_ABILITY_RAMP_FLOOR,
            float(BalanceConfig.SQUAD_SCALING["min_ability_multiplier"])))
    squad_boss.queue_free()
    await get_tree().process_frame

func _test_arena_hazards_damage() -> void:
    var index := 0
    for boss_id in BossDatabase.get_boss_ids():
        var id := str(boss_id)
        var arena := BossArenaScript.new()
        arena.telegraph_scale = 0.08
        arena.interval_scale = 10.0
        arena.setup(id, "", 800 + index)
        add_child(arena)
        await get_tree().process_frame
        _reset_player(Vector2(1000.0, 600.0))
        var start_health := int(player.current_health)
        var spawned := arena.force_spawn()
        _check("%s:arena_spawns" % id, spawned >= 1)
        await _wait_physics(0.18)
        _check("%s:arena_damages_player" % id, int(player.current_health) < start_health)
        _check("%s:arena_visuals" % id,
            arena.get_node_or_null("ArenaVisuals") != null
                and arena.get_node_or_null("ArenaVisuals/FloorSigil") != null)
        arena.stop_arena()
        arena.queue_free()
        await get_tree().process_frame
        index += 1
    player.set_physics_process(true)

func _test_boss_level_mounting() -> void:
    AudioDirector.play_music("menu")
    var boss_scene := BATTLE.instantiate()
    boss_scene.set("chapter_id", "chapter2")
    boss_scene.set("level_id", "c2_boss")
    boss_scene.set("level_type", "boss")
    boss_scene.set("is_boss_level", true)
    boss_scene.set("objective_type", "boss")
    boss_scene.set("difficulty", 4)
    boss_scene.set("run_seed", 20261217)
    add_child(boss_scene)
    await get_tree().process_frame
    await get_tree().physics_frame
    _check("boss_level_music_signature",
        AudioDirector.get_current_music_track() == "boss_lvbu")
    boss_scene.call("_spawn_boss")
    await get_tree().process_frame
    await get_tree().process_frame
    var arena: Node = boss_scene.get("boss_arena")
    _check("boss_level_arena_mounted", arena != null and is_instance_valid(arena))
    if arena != null:
        _check("boss_level_arena_matches_boss",
            arena.call("get_hazard_kind") == "charge_lane")
    boss_scene.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

    var normal_scene := BATTLE.instantiate()
    normal_scene.set("chapter_id", "chapter2")
    normal_scene.set("level_id", "c2_hulao")
    normal_scene.set("level_type", "battle")
    normal_scene.set("is_boss_level", false)
    normal_scene.set("objective_type", "kill_general")
    normal_scene.set("difficulty", 2)
    normal_scene.set("run_seed", 20261217)
    add_child(normal_scene)
    await get_tree().process_frame
    await get_tree().physics_frame
    _check("non_boss_level_has_no_arena", normal_scene.get("boss_arena") == null)
    normal_scene.queue_free()
    await get_tree().process_frame

func _test_audio_mapping() -> void:
    var all_mapped := true
    for boss_id in BossDatabase.get_boss_ids():
        if not AudioDirectorScript.BOSS_MUSIC.has(str(boss_id)):
            all_mapped = false
        if not AudioDirector.has_boss_music(str(boss_id)):
            all_mapped = false
    _check("every_boss_has_loaded_theme", all_mapped)
    var files_present := true
    for basename in AudioDirectorScript.BOSS_MUSIC.values():
        if not ResourceLoader.exists("res://assets/audio/%s.wav" % str(basename)):
            files_present = false
    _check("boss_theme_files_present", files_present)
    AudioDirector.play_boss_music("chapter4")
    _check("chapter_music_resolves_zhouyu",
        AudioDirector.get_current_music_track() == "boss_zhouyu")
    AudioDirector.play_boss_music("__unknown_boss__")
    _check("boss_music_falls_back_to_generic",
        AudioDirector.get_current_music_track() == "boss")

func _reset_player(position_value: Vector2) -> void:
    player.set_physics_process(false)
    player.velocity = Vector2.ZERO
    player.global_position = position_value
    player.set("current_health", int(player.get("maximum_health")))
    player.set("is_downed", false)
    player.set("invulnerable_time_left", 0.0)
    player.set("shield_points", 0)
    player.set("is_ultimate_active", false)

func _wait_physics(seconds: float) -> void:
    var end_time := Time.get_ticks_msec() + int(seconds * 1000.0)
    while Time.get_ticks_msec() < end_time:
        await get_tree().physics_frame

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
        print("FAIL %s" % label)
    else:
        print("PASS %s" % label)
