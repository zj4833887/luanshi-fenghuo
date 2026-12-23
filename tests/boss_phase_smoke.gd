extends Node

## 4.3 专属阶段机制：吕布二阶段「无双」三连冲锋→大范围横扫；
## 张角二阶段「雷法」六点顺序落雷→中心收尾。
## 断言：阶段阈值触发、开阶段技能、预警生成顺序/尺寸、伤害经
## BattleAuthority 结算、远端预警无伤害回调（客户端只表现）。

const BOSS_SCENE := preload("res://game/scenes/enemies/boss_generic.tscn")
const PLAYER := preload("res://game/scenes/characters/player.tscn")
const OWNER_ID := 77

var _total: int = 0
var _failed: int = 0
var player: Node

func _ready() -> void:
    await get_tree().process_frame
    BattleAuthority.setup_host()
    player = PLAYER.instantiate()
    get_tree().root.add_child(player)
    player.setup_network_owner(OWNER_ID, true)
    await get_tree().physics_frame
    await get_tree().process_frame
    await _check_lvbu_unrivaled()
    await _check_zhangjiao_ritual()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _telegraphs() -> Array:
    var result: Array = []
    for child in get_children():
        if child.has_method("get_danger") and child.has_method("get_progress"):
            result.append(child)
    return result

func _clear_telegraphs() -> void:
    for node in _telegraphs():
        if is_instance_valid(node):
            node.free()
    await get_tree().process_frame

func _new_telegraphs(before: Array) -> Array:
    var fresh: Array = []
    for node in _telegraphs():
        if not before.has(node):
            fresh.append(node)
    return fresh

func _spawn_boss(boss_id: String) -> Node:
    var boss := BOSS_SCENE.instantiate()
    add_child(boss)
    boss.configure(boss_id)
    boss.global_position = player.global_position + Vector2(180.0, -20.0)
    return boss

func _damage_below_threshold(boss: Node) -> void:
    var maximum := int(boss.get("maximum_health"))
    boss.call("receive_authority_damage", int(float(maximum) * 0.55), boss.global_position)
    await get_tree().process_frame

func _check_lvbu_unrivaled() -> void:
    await _clear_telegraphs()
    var boss := _spawn_boss("lvbu")
    await get_tree().process_frame
    _check("lvbu_phase1_default", int(boss.call("get_phase")) == 1)
    await _damage_below_threshold(boss)
    _check("lvbu_enters_phase2", int(boss.call("get_phase")) == 2)
    _check("lvbu_phase_threshold_configurable", is_equal_approx(float(boss.call("get_phase_threshold")), 0.5))
    _check("lvbu_opener_armed", bool(boss.get("_unrivaled_next")))
    var label := boss.get_node_or_null("NameLabel") as Label
    _check("lvbu_phase_label", label != null and label.text.contains("无双"))

    var before := _telegraphs()
    boss.set("_ability_timer", 0.0)
    boss.call("_tick_ability", 0.0)
    var fresh := _new_telegraphs(before)
    _check("lvbu_opener_telegraph", fresh.size() == 1)
    if fresh.size() == 1:
        _check("lvbu_opener_circle", int(fresh[0].get("shape_type")) == 0)
        _check("lvbu_opener_radius", is_equal_approx(float(fresh[0].get("radius")), 150.0))
        fresh[0].emit_signal("telegraph_finished")
    _check("lvbu_opener_disarmed", not bool(boss.get("_unrivaled_next")))
    _check("lvbu_rotation_advanced", int(boss.get("_skill_index")) == 1)
    _check("lvbu_chain_pending", bool(boss.get("_unrivaled_sweep_pending")))
    _check("lvbu_chain_started", not bool(boss.get("_is_charging")))

    for step in 3:
        var teles := _telegraphs()
        var line_teles: Array = []
        for node in teles:
            if int(node.get("shape_type")) == 1:
                line_teles.append(node)
        _check("lvbu_chain_line_%d" % step, not line_teles.is_empty())
        if line_teles.is_empty():
            break
        var line: Node = line_teles[line_teles.size() - 1]
        line.emit_signal("telegraph_finished")
        _check("lvbu_charging_%d" % step, bool(boss.get("_is_charging")))
        _check("lvbu_chain_remaining_%d" % step, int(boss.get("_charge_chain_remaining")) == 2 - step)
        if step < 2:
            boss.set("_charge_timer", 0.001)
            boss.call("_tick_charge_motion", 0.01)
            _check("lvbu_chain_recharge_%d" % step, not bool(boss.get("_is_charging"))
                and bool(boss.get("_unrivaled_sweep_pending")))
        else:
            var swing_before := _telegraphs()
            var health_before := int(player.get("current_health"))
            boss.set("_charge_timer", 0.001)
            boss.call("_tick_charge_motion", 0.01)
            _check("lvbu_chain_ends_into_sweep", not bool(boss.get("_is_charging"))
                and not bool(boss.get("_unrivaled_sweep_pending")))
            var sweep := _new_telegraphs(swing_before)
            _check("lvbu_sweep_telegraph", sweep.size() == 1)
            if sweep.size() == 1:
                _check("lvbu_sweep_shape_line", int(sweep[0].get("shape_type")) == 1)
                _check("lvbu_sweep_enhanced_range", is_equal_approx(float(sweep[0].get("length")), 680.0)
                    and is_equal_approx(float(sweep[0].get("thickness")), 170.0))
                sweep[0].emit_signal("telegraph_finished")
                _check("lvbu_sweep_damage_authority", int(player.get("current_health")) < health_before)
    boss.queue_free()
    await _clear_telegraphs()

func _check_zhangjiao_ritual() -> void:
    await _clear_telegraphs()
    player.set("current_health", int(player.get("maximum_health")))
    var boss := _spawn_boss("zhangjiao")
    await get_tree().process_frame
    await _damage_below_threshold(boss)
    _check("zj_enters_phase2", int(boss.call("get_phase")) == 2)
    _check("zj_ritual_opener_armed", bool(boss.get("_ritual_next")))
    var label := boss.get_node_or_null("NameLabel") as Label
    _check("zj_phase_label", label != null and label.text.contains("雷法"))

    var before := _telegraphs()
    boss.set("_ability_timer", 0.0)
    boss.call("_tick_ability", 0.0)
    var fresh := _new_telegraphs(before)
    _check("zj_ritual_seven_strikes", fresh.size() == 7)
    _check("zj_ritual_disarmed", not bool(boss.get("_ritual_next")))
    _check("zj_rotation_advanced", int(boss.get("_skill_index")) == 2)
    if fresh.size() == 7:
        var durations: Array = []
        var ring_count := 0
        for node in fresh:
            durations.append(float(node.get("duration")))
            _check("zj_ritual_all_circle", int(node.get("shape_type")) == 0)
            if is_equal_approx(float(node.get("radius")), 74.0):
                ring_count += 1
        _check("zj_ritual_six_ring_points", ring_count == 6)
        var increasing := true
        for index in range(1, durations.size()):
            if durations[index] <= durations[index - 1]:
                increasing = false
        _check("zj_ritual_order_increasing", increasing)
        var last: Node = fresh[fresh.size() - 1]
        _check("zj_ritual_final_center", is_equal_approx(float(last.get("radius")), 130.0)
            and last.global_position.distance_to(player.global_position) < 1.0)
        var health_before := int(player.get("current_health"))
        last.emit_signal("telegraph_finished")
        _check("zj_ritual_damage_authority", int(player.get("current_health")) < health_before)

    # thunder_storm must route to the ritual while Zhang Jiao is in phase two.
    var before_route := _telegraphs()
    boss.call("_skill_thunder_storm")
    var routed := _new_telegraphs(before_route)
    _check("zj_thunder_storm_routes_to_ritual", routed.size() == 7)

    # Remote preview path: clients get the same warning shapes but no damage
    # callbacks (damage stays host-authoritative).
    var before_remote := _telegraphs()
    boss.call("_remote_circle_telegraph", player.global_position + Vector2(40, 0), 90.0, 0.7,
        Color(0.62, 0.82, 1.0, 0.66))
    boss.call("_remote_line_telegraph", boss.global_position, Vector2(-1, 0), 500.0, 76.0, 0.5,
        Color(1.0, 0.5, 0.12, 0.62))
    var remote := _new_telegraphs(before_remote)
    _check("remote_telegraphs_created", remote.size() == 2)
    if remote.size() == 2:
        _check("remote_circle_shape", int(remote[0].get("shape_type")) == 0
            and is_equal_approx(float(remote[0].get("radius")), 90.0))
        _check("remote_line_shape", int(remote[1].get("shape_type")) == 1
            and is_equal_approx(float(remote[1].get("length")), 500.0))
        var callback_bound := false
        for index in 2:
            if not remote[index].get_signal_connection_list("telegraph_finished").is_empty():
                callback_bound = true
        _check("remote_telegraphs_have_no_damage_callback", not callback_bound)
    boss.queue_free()
    await _clear_telegraphs()
