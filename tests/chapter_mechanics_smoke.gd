extends Node

const PLAYER := preload("res://game/scenes/characters/player.tscn")
const ENEMY := preload("res://game/scenes/enemies/enemy.tscn")
const ARROW := preload("res://game/scenes/enemies/arrow.tscn")
const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const MANAGER := preload("res://game/scenes/objectives/objective_manager.tscn")
const FireSpread := preload("res://game/scripts/environment/fire_spread.gd")
const NightVision := preload("res://game/scripts/environment/night_vision.gd")
const WindZone := preload("res://game/scripts/environment/wind_zone.gd")
const PoisonZone := preload("res://game/scripts/environment/poison_zone.gd")
const SiegeBarrage := preload("res://game/scripts/environment/siege_barrage.gd")
const FrostField := preload("res://game/scripts/environment/frost_field.gd")
const ChapterMechanics := preload("res://game/scripts/environment/chapter_mechanics.gd")

const OWNER_ID := 41

var checks: Array[String] = []
var player: Node

func _ready() -> void:
    await get_tree().process_frame
    BattleAuthority.setup_host()
    player = PLAYER.instantiate()
    get_tree().root.add_child(player)
    player.setup_network_owner(OWNER_ID, true)
    await get_tree().process_frame
    await get_tree().physics_frame

    await _test_fire_spread()
    await _test_night_vision()
    await _test_wind_zone()
    await _test_poison_zone()
    await _test_siege_barrage()
    await _test_frost_field()
    await _test_tutorial_tips()
    await _test_level_combos()
    await _test_tutorial_hint_emission()
    await _test_objective_hint_channel()
    await _test_chapter_mounting()

    _finish()

func _test_fire_spread() -> void:
    var fire := FireSpread.new()
    fire.spread_interval = 0.1
    fire.damage_interval = 0.1
    fire.spread_radius = 200.0
    fire.max_fires = 4
    fire.fire_radius = 130.0
    fire.player_damage = 17
    fire.enemy_damage = 9
    fire.setup([Vector2(500, 600)], 99)
    get_tree().root.add_child(fire)
    player.global_position = Vector2(500, 600)
    var enemy := ENEMY.instantiate()
    get_tree().root.add_child(enemy)
    enemy.global_position = Vector2(510, 600)
    var start_health := int(player.current_health)
    var enemy_health := int(enemy.current_health)
    await _wait_physics(1.2)
    _check("fire_starts_from_source", fire.get_spread_count() >= 1)
    _check("fire_spreads_to_nearby", fire.get_spread_count() >= 2)
    _check("fire_respects_max", fire.get_spread_count() <= fire.max_fires)
    _check("fire_damages_player_via_authority", int(player.current_health) < start_health)
    _check("fire_damages_enemy_via_authority", int(enemy.current_health) < enemy_health)
    _check("fire_visuals_created", fire.get_node("FireVisuals").get_child_count() >= 1)
    enemy.queue_free()
    fire.queue_free()
    player.global_position = Vector2(480, 600)
    await get_tree().process_frame

func _test_night_vision() -> void:
    var night := NightVision.new()
    night.vision_radius = 260.0
    night.enemy_fade_radius = 60.0
    get_tree().root.add_child(night)
    night.set_vision_target(player)
    player.global_position = Vector2(800, 600)
    var near_enemy := ENEMY.instantiate()
    get_tree().root.add_child(near_enemy)
    near_enemy.global_position = Vector2(900, 600)
    var far_enemy := ENEMY.instantiate()
    get_tree().root.add_child(far_enemy)
    far_enemy.global_position = Vector2(1500, 600)
    await get_tree().process_frame
    await get_tree().process_frame
    _check("night_mask_created", night.get_node_or_null("NightMask/Darkness") != null)
    _check("night_radius_configurable", is_equal_approx(night.get_vision_radius(), 260.0))
    _check("night_near_enemy_visible", night.is_enemy_visible(near_enemy.global_position))
    _check("night_far_enemy_hidden", not night.is_enemy_visible(far_enemy.global_position))
    var near_alpha := (near_enemy.get_node("Sprite2D") as CanvasItem).modulate.a
    var far_alpha := (far_enemy.get_node("Sprite2D") as CanvasItem).modulate.a
    _check("night_near_alpha_full", near_alpha > 0.9)
    _check("night_far_alpha_dim", far_alpha < 0.35)
    near_enemy.queue_free()
    far_enemy.queue_free()
    night.queue_free()
    await get_tree().process_frame

func _test_wind_zone() -> void:
    var wind := WindZone.new()
    wind.initial_angle_degrees = 0.0
    wind.strength = 120.0
    wind.change_interval = 99.0
    wind.setup(7)
    get_tree().root.add_child(wind)
    var offset := wind.get_wind_offset(0.5)
    _check("wind_offset_points_downwind", offset.x > 0.0 and absf(offset.y) < 0.5)
    _check("wind_offset_uses_strength", is_equal_approx(offset.x, 60.0))
    var arrow := ARROW.instantiate()
    arrow.speed = 0.0
    get_tree().root.add_child(arrow)
    arrow.global_position = Vector2(700, 600)
    arrow.add_to_group("projectiles")
    await _wait_physics(0.2)
    _check("wind_moves_projectile_group", arrow.global_position.x > 700.0)
    var state := wind.get_wind_state()
    _check("wind_state_exposed", state.has("angle") and state.has("strength"))
    var previous_angle := wind.wind_angle_degrees
    wind._roll_next_wind()
    _check("wind_can_shift_direction", wind._target_angle_degrees != previous_angle)
    arrow.queue_free()
    wind.queue_free()
    await get_tree().process_frame

func _test_poison_zone() -> void:
    var poison := PoisonZone.new()
    poison.zone_radius = 180.0
    poison.damage_interval = 0.1
    poison.damage_per_tick = 11
    poison.slow_ratio = 0.4
    poison.slow_duration = 0.6
    poison.setup([Vector2(1000, 600)])
    var entered := [false]
    poison.local_zone_entered.connect(func(_index): entered[0] = true)
    get_tree().root.add_child(poison)
    player.set_physics_process(false)
    player.velocity = Vector2.ZERO
    player.global_position = Vector2(1000, 600)
    # Earlier tests chip the player's health; reset it so poison damage is
    # measurable and the player is not already downed.
    player.set("current_health", int(player.get("maximum_health")))
    player.set("is_downed", false)
    player.set("invulnerable_time_left", 0.0)
    player.set("shield_points", 0)
    player.set("is_ultimate_active", false)
    var base_speed := float(player.move_speed)
    var start_health := int(player.current_health)
    await _wait_physics(0.6)
    _check("poison_damages_player_via_authority", int(player.current_health) < start_health)
    _check("poison_slows_player", float(player.move_speed) < base_speed)
    _check("poison_enter_signal", bool(entered[0]))
    var left := [false]
    poison.local_zone_exited.connect(func(_index): left[0] = true)
    player.global_position = Vector2(1500, 600)
    await _wait_physics(0.35)
    _check("poison_exit_signal", bool(left[0]))
    await _wait_physics(1.0)
    _check("poison_slow_restores", is_equal_approx(float(player.move_speed), base_speed))
    player.set_physics_process(true)
    poison.queue_free()
    await get_tree().process_frame

func _test_siege_barrage() -> void:
    var siege := SiegeBarrage.new()
    siege.volley_interval = 0.15
    siege.telegraph_time = 0.2
    siege.volley_radius = 200.0
    siege.arrows_per_volley = 4
    siege.player_damage = 21
    siege.enemy_damage = 9
    siege.max_pending = 6
    siege.lead_target = false
    siege.zone_min = Vector2(900.0, 560.0)
    siege.zone_max = Vector2(1100.0, 620.0)
    siege.setup(1234)
    get_tree().root.add_child(siege)
    player.set_physics_process(false)
    player.velocity = Vector2.ZERO
    player.global_position = Vector2(1000.0, 590.0)
    player.set("current_health", int(player.get("maximum_health")))
    player.set("is_downed", false)
    player.set("invulnerable_time_left", 0.0)
    player.set("shield_points", 0)
    var start_health := int(player.current_health)
    await _wait_physics(1.1)
    _check("siege_volleys_launch", siege.get_volley_count() >= 1)
    _check("siege_telegraphs_exist", siege.get_pending_count() >= 1 or siege.get_volley_count() >= 1)
    _check("siege_damages_player_via_authority", int(player.current_health) < start_health)
    _check("siege_visual_root_present", siege.get_node_or_null("SiegeVisuals") != null)
    player.set_physics_process(true)
    siege.queue_free()
    await get_tree().process_frame

func _test_frost_field() -> void:
    var frost := FrostField.new()
    frost.zone_count = 2
    frost.zone_radius = 260.0
    frost.damage_interval = 0.1
    frost.damage_per_tick = 10
    frost.slow_ratio = 0.4
    frost.slow_duration = 0.5
    frost.drift_speed = 0.0
    frost.zone_min = Vector2(1400.0, 560.0)
    frost.zone_max = Vector2(1800.0, 620.0)
    frost.setup(4321)
    get_tree().root.add_child(frost)
    player.set_physics_process(false)
    player.velocity = Vector2.ZERO
    player.global_position = frost.get_zones()[0]
    player.set("current_health", int(player.get("maximum_health")))
    player.set("is_downed", false)
    player.set("invulnerable_time_left", 0.0)
    player.set("shield_points", 0)
    var base_speed := float(player.move_speed)
    var start_health := int(player.current_health)
    await _wait_physics(0.5)
    _check("frost_damages_player_via_authority", int(player.current_health) < start_health)
    _check("frost_slows_player", float(player.move_speed) < base_speed)
    _check("frost_has_zones", frost.get_zone_count() == 2)
    player.global_position = Vector2(2600.0, 600.0)
    await _wait_physics(0.9)
    _check("frost_slow_restores", is_equal_approx(float(player.move_speed), base_speed))
    player.set_physics_process(true)
    frost.queue_free()
    await get_tree().process_frame

func _test_objective_hint_channel() -> void:
    var manager := MANAGER.instantiate()
    get_tree().root.add_child(manager)
    manager.objective_type = manager.ObjectiveType.SURVIVE
    manager.survive_duration = 999.0
    var texts: Array[String] = []
    manager.objective_progress.connect(func(text): texts.append(text))
    await get_tree().physics_frame
    manager.notify_mechanic_progress("瘴气！掉血还减速", 0.2)
    _check("hint_emits_objective_progress", "瘴气" in " ".join(texts))
    await _wait_physics(0.4)
    _check("hint_does_not_stop_objective", texts.size() >= 2)
    manager.queue_free()
    await get_tree().process_frame

func _test_tutorial_tips() -> void:
    var expected := {
        "fire": ["火起！别站在火里", "火会扩散，边打边挪"],
        "night": ["夜袭，视野受限", "靠近敌人才能看清"],
        "wind": ["风向变了，箭会飘", "瞄的时候留出偏移"],
        "siege": ["箭雨来袭，看红圈", "见圈就闪，落地再上"],
        "poison": ["瘴气！掉血还减速", "绕开绿雾，别久留"],
        "frost": ["冰雾伤身又冻箭", "避开冰区，留位移"],
    }
    for mechanic_id in expected.keys():
        var tip: Dictionary = ChapterMechanics.TUTORIAL_TIPS.get(mechanic_id, {})
        var trigger := str(tip.get("trigger", ""))
        var response := str(tip.get("response", ""))
        _check("tip_%s_trigger" % mechanic_id,
            trigger == expected[mechanic_id][0] and trigger.length() <= 20)
        _check("tip_%s_response" % mechanic_id,
            response == expected[mechanic_id][1] and response.length() <= 20)

func _test_level_combos() -> void:
    var fire_ship_ids := ChapterMechanics.get_mechanic_ids("chapter4", "c4_fire_ship")
    _check("c4_fire_ship_has_wind", fire_ship_ids.has("wind"))
    _check("c4_fire_ship_has_fire", fire_ship_ids.has("fire"))
    var chain_ids := ChapterMechanics.get_mechanic_ids("chapter4", "c4_chain")
    _check("c4_chain_has_wind", chain_ids.has("wind"))
    _check("c4_chain_has_fire", chain_ids.has("fire"))
    var final_ids := ChapterMechanics.get_mechanic_ids("chapter5", "c5_final")
    _check("c5_final_has_siege", final_ids.has("siege"))
    _check("c5_final_has_fire", final_ids.has("fire"))
    var night_ids := ChapterMechanics.get_mechanic_ids("chapter2", "c2_night")
    _check("c2_night_has_night", night_ids.has("night"))
    _check("c2_night_has_fire", night_ids.has("fire"))

    var night_config := ChapterMechanics.get_mechanic_config("chapter3", "c3_night", "night")
    _check("c3_night_vision_override",
        is_equal_approx(float(night_config.get("vision_radius", 0.0)), 360.0))
    var final_siege := ChapterMechanics.get_mechanic_config("chapter5", "c5_final", "siege")
    _check("c5_final_siege_override",
        int(final_siege.get("arrows_per_volley", 0)) == 10
            and is_equal_approx(float(final_siege.get("volley_interval", 0.0)), 3.4))

    var mechanics := ChapterMechanics.new()
    mechanics.name = "ComboProbe"
    get_tree().root.add_child(mechanics)
    mechanics.setup("chapter4", "c4_fire_ship", null, 77)
    _check("combo_probe_mounts_wind", mechanics.has_mechanic("wind"))
    _check("combo_probe_mounts_fire", mechanics.has_mechanic("fire"))
    var wind: Node = mechanics.get_mechanic("wind")
    var fire: Node = mechanics.get_mechanic("fire")
    if wind != null:
        _check("combo_probe_wind_override", is_equal_approx(float(wind.strength), 145.0))
    if fire != null:
        _check("combo_probe_fire_override",
            int(fire.max_fires) == 12 and is_equal_approx(float(fire.fire_radius), 104.0))
    mechanics.queue_free()
    await get_tree().process_frame

func _test_tutorial_hint_emission() -> void:
    var manager := MANAGER.instantiate()
    get_tree().root.add_child(manager)
    manager.objective_type = manager.ObjectiveType.SURVIVE
    manager.survive_duration = 999.0
    var texts: Array[String] = []
    manager.objective_progress.connect(func(text): texts.append(str(text)))
    await get_tree().physics_frame
    texts.clear()
    var mechanics := ChapterMechanics.new()
    mechanics.name = "TipProbe"
    get_tree().root.add_child(mechanics)
    mechanics.setup("chapter3", "c3_night", manager, 11)
    await get_tree().process_frame
    _check("tutorial_trigger_emitted",
        "夜袭，视野受限" in " ".join(texts))
    await _wait_physics(2.6)
    _check("tutorial_response_emitted",
        "靠近敌人才能看清" in " ".join(texts))
    mechanics.queue_free()
    manager.queue_free()
    await get_tree().process_frame

func _test_chapter_mounting() -> void:
    await _mount_chapter("chapter1", false, false, false, false, false, false)
    await _mount_chapter("chapter2", true, false, false, false, false, false)
    await _mount_chapter("chapter3", false, true, false, false, false, false)
    await _mount_chapter("chapter4", false, false, true, false, false, false)
    await _mount_chapter("chapter5", false, false, false, false, true, false)
    await _mount_chapter("hidden_nazhong", false, false, false, true, false, false)
    await _mount_chapter("hidden_beimang", false, false, false, false, false, true)

func _mount_chapter(
    chapter_value: String, fire_expected: bool, night_expected: bool,
    wind_expected: bool, poison_expected: bool, siege_expected: bool,
    frost_expected: bool
) -> void:
    var scene := BATTLE.instantiate()
    scene.set("chapter_id", chapter_value)
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("run_seed", 4242)
    get_tree().root.add_child(scene)
    await get_tree().process_frame
    await get_tree().physics_frame
    var mechanics: Node = scene.get("chapter_mechanics")
    var label := "mount_%s" % chapter_value
    var any_expected := fire_expected or night_expected or wind_expected \
        or poison_expected or siege_expected or frost_expected
    _check(label + "_exists", (mechanics != null) == any_expected)
    if mechanics != null:
        _check(label + "_fire", mechanics.has_mechanic("fire") == fire_expected)
        _check(label + "_night", mechanics.has_mechanic("night") == night_expected)
        _check(label + "_wind", mechanics.has_mechanic("wind") == wind_expected)
        _check(label + "_poison", mechanics.has_mechanic("poison") == poison_expected)
        _check(label + "_siege", mechanics.has_mechanic("siege") == siege_expected)
        _check(label + "_frost", mechanics.has_mechanic("frost") == frost_expected)
    if chapter_value == "chapter4" and mechanics != null:
        _check(label + "_wind_query", scene.get_wind_offset(0.5).length() > 0.0)
    scene.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

func _wait_physics(seconds: float) -> void:
    var end_time := Time.get_ticks_msec() + int(seconds * 1000.0)
    while Time.get_ticks_msec() < end_time:
        await get_tree().physics_frame

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    var summary := " ".join(checks)
    print("RESULT " + summary)
    get_tree().quit(0 if not "FAIL" in summary else 1)
