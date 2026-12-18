extends Node

## Guards the battle HUD clarity pass: room progress, solo downed countdown,
## and the live skill / rage values shown in the skill dock.

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")
const PLAYER := preload("res://game/scenes/characters/player.tscn")

var checks: Array[String] = []
var failed: int = 0

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    var scene := BATTLE.instantiate()
    scene.set("chapter_id", "chapter1")
    scene.set("level_id", "c1_camp")
    scene.set("level_type", "battle")
    scene.set("objective_type", "survive")
    scene.set("is_boss_level", false)
    scene.set("difficulty", 1)
    scene.set("selected_character", "guanyu")
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().physics_frame

    var spawner := scene.get_node_or_null("EnemySpawner")
    if spawner != null:
        spawner.set_physics_process(false)
    for enemy in get_tree().get_nodes_in_group("enemies"):
        enemy.queue_free()
    await get_tree().process_frame

    var hud: Node = scene.get_node_or_null("HUD")
    _check("hud_present", hud != null)
    var rooms: Node = scene.get("room_manager")
    _check("room_manager_present", rooms != null)
    if hud == null:
        _finish()
        return

    if rooms != null:
        var total := int(rooms.get("total_rooms"))
        _check("room_mode_has_multiple_rooms", total >= 2)
        var room_chip: Panel = hud.get("room_chip")
        var room_label: Label = hud.get("room_progress_label")
        var room_hint: Label = hud.get("room_progress_hint")
        var room_bar: ProgressBar = hud.get("room_progress_bar")
        _check("hud_room_label_exists", room_label != null)
        _check("hud_room_chip_visible", room_chip != null and room_chip.visible)
        # 分支探索 HUD 显示"第 N 层 · 已探 X 间"，不再是线性"第 1 / N 间"。
        _check("hud_room_label_initial", room_label != null
            and room_label.text.contains("第 1 层") and room_label.text.contains("已探"))
        _check("hud_room_bar_initial", room_bar != null and int(room_bar.value) >= 1
            and int(room_bar.max_value) == total)

        rooms.set("current_room", 1)
        await get_tree().process_frame
        await get_tree().process_frame
        _check("hud_room_label_updates", room_label != null and room_label.text.contains("层"))

        # 直接进入终点房，才应显示"最后一间"。
        var nodes: Array = rooms.get("nodes")
        var graph: Dictionary = rooms.get("graph")
        var finale_id := int(graph.get("finale_id", -1))
        if finale_id < 0:
            for node in nodes:
                var kind := str(node.get("kind", ""))
                if kind == "boss" or kind == "exit":
                    finale_id = int(node.get("id", -1))
        if finale_id >= 0:
            var finale_index := nodes.size() - 1
            for index in nodes.size():
                if int(nodes[index].get("id", -1)) == finale_id:
                    finale_index = index
                    break
            rooms.set("current_node_id", finale_id)
            rooms.set("current_room", finale_index)
        await get_tree().process_frame
        await get_tree().process_frame
        _check("hud_room_last_hint", room_hint != null and room_hint.text.contains("最后一间"))

    var player: Node = scene.get("player")
    _check("player_present", player != null)
    if player == null:
        _finish()
        return

    var rage_bar: ProgressBar = hud.get("rage_bar")
    var rage_state: Label = hud.get("rage_state")
    _check("hud_rage_bar_visible", rage_bar != null and rage_bar.visible)
    player.set("rage", 42)
    await get_tree().process_frame
    _check("hud_rage_bar_value", rage_bar != null and int(rage_bar.value) == 42)
    _check("hud_rage_text_value", rage_state != null and rage_state.text == "42%")
    var skill_bars: Array = hud.get("skill_slot_bars")
    _check("hud_skill_bars_4", skill_bars.size() == 4)
    var skill_values_valid := true
    for bar in skill_bars:
        if bar == null or (bar as ProgressBar).max_value != 100.0:
            skill_values_valid = false
        elif (bar as ProgressBar).value < 0.0 or (bar as ProgressBar).value > 100.0:
            skill_values_valid = false
    _check("hud_skill_bars_range", skill_values_valid)

    var overlay: Node = null
    for attempt in 20:
        overlay = scene.get_node_or_null("HUD/CombatReadabilityOverlay")
        if overlay != null:
            break
        await get_tree().process_frame
    _check("readability_overlay_present", overlay != null)
    if overlay != null:
        var maximum := int(player.get("maximum_health"))
        var low_health := int(float(maximum) * 0.2)
        player.set("current_health", low_health)
        player.emit_signal("health_changed", low_health, maximum)
        await get_tree().create_timer(0.30).timeout
        var clarity: Dictionary = overlay.call("get_clarity_state")
        _check("clarity_low_health_active", bool(clarity.get("low_health_active", false)))
        _check("clarity_vignette_visible",
            bool(clarity.get("vignette_visible", false))
            and float(clarity.get("vignette_alpha", 0.0)) > 0.05)

        player.set("current_health", maximum)
        player.emit_signal("health_changed", maximum, maximum)
        await get_tree().create_timer(0.40).timeout
        clarity = overlay.call("get_clarity_state")
        _check("clarity_vignette_hidden_above_threshold",
            not bool(clarity.get("low_health_active", true))
            and float(clarity.get("vignette_alpha", 1.0)) < 0.05)

        var cooldowns: Array = player.get("_slot_cooldowns")
        if cooldowns.size() >= 4:
            cooldowns[0] = 6.0
            cooldowns[1] = 0.0
            cooldowns[2] = 0.0
            cooldowns[3] = 0.0
        await get_tree().process_frame
        await get_tree().process_frame
        clarity = overlay.call("get_clarity_state")
        var ready_flags: Array = clarity.get("skill_ready", [])
        var remaining_values: Array = clarity.get("skill_remaining", [])
        var cover_flags: Array = clarity.get("cooldown_cover_visible", [])
        var second_texts: Array = clarity.get("cooldown_seconds_text", [])
        _check("clarity_cooldown_cooling",
            ready_flags.size() >= 1 and not bool(ready_flags[0])
            and float(remaining_values[0]) > 0.5 and bool(cover_flags[0])
            and str(second_texts[0]) != "")
        _check("clarity_cooldown_ready",
            ready_flags.size() >= 2 and bool(ready_flags[1])
            and not bool(cover_flags[1]))

        overlay.call("flash_damage_from_side", 1)
        await get_tree().process_frame
        clarity = overlay.call("get_clarity_state")
        _check("clarity_damage_from_left",
            int(clarity.get("last_damage_side", 0)) == 1
            and float(clarity.get("left_arc_strength", 0.0)) > 0.0)
        overlay.call("flash_damage_from_side", -1)
        await get_tree().process_frame
        clarity = overlay.call("get_clarity_state")
        _check("clarity_damage_from_right",
            int(clarity.get("last_damage_side", 0)) == -1
            and float(clarity.get("right_arc_strength", 0.0)) > 0.0)
        var run_stats: Dictionary = overlay.call("get_run_stats")
        _check("clarity_damage_tracked", int(run_stats.get("damage_taken", 0)) > 0)

        # 组合技徽章：混搭两种元素各 2 件即点亮，不应凭空出现。
        var runtime: Node = player.get("_item_runtime")
        _check("clarity_synergy_row_exists", overlay.get_node_or_null("SynergyRow") != null)
        _check("clarity_synergy_starts_empty",
            (overlay.call("get_clarity_state").get("synergy_names", []) as Array).is_empty())
        if runtime != null:
            runtime.call("clear")
            for _i in 2:
                runtime.call("add_item", {"id": "F01", "element": "火"})
                runtime.call("add_item", {"id": "H01", "element": "水"})
            await get_tree().process_frame
            await get_tree().process_frame
            var synergy_names: Array = overlay.call("get_clarity_state").get("synergy_names", [])
            _check("clarity_synergy_chip_shown", synergy_names.has("蒸云"))
            runtime.call("clear")
            await get_tree().process_frame
            await get_tree().process_frame
            _check("clarity_synergy_chip_cleared",
                (overlay.call("get_clarity_state").get("synergy_names", []) as Array).is_empty())

    _check("hud_solo_player", get_tree().get_nodes_in_group("players").size() == 1)
    player.set("current_health", 0)
    player.call("begin_downed_authority", 3.0)
    await get_tree().process_frame
    await get_tree().process_frame

    var downed_panel: Panel = hud.get("downed_panel")
    var downed_title: Label = hud.get("downed_title")
    var downed_timer: Label = hud.get("downed_timer")
    var downed_hint: Label = hud.get("downed_hint")
    _check("hud_downed_panel_visible", downed_panel != null and downed_panel.visible)
    _check("hud_downed_solo_title", downed_title != null
        and downed_title.text.contains("单人") and downed_title.text.contains("3 秒后阵亡"))
    _check("hud_downed_countdown_text", downed_timer != null
        and downed_timer.text.contains("阵亡倒计时"))
    _check("hud_downed_solo_hint", downed_hint != null
        and downed_hint.text.contains("无人救援"))
    var timer_before := downed_timer.text if downed_timer != null else ""
    await get_tree().create_timer(0.35).timeout
    _check("hud_downed_countdown_ticks", downed_timer != null
        and downed_timer.text != timer_before)

    var teammate := PLAYER.instantiate()
    get_tree().root.add_child(teammate)
    teammate.global_position = player.global_position + Vector2(80, 0)
    teammate.setup_network_owner(2, false)
    await get_tree().process_frame
    await get_tree().process_frame
    _check("hud_downed_team_title", downed_title != null
        and downed_title.text == "倒地！等待救援")
    _check("hud_downed_team_hint", downed_hint != null
        and downed_hint.text.contains("E 救援"))
    teammate.queue_free()

    _finish()

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        failed += 1
        push_error("CHECK FAILED: " + label)
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT ", " ".join(checks))
    print("RESULT failed=%d" % failed)
    get_tree().quit(0 if failed == 0 else 1)
