extends Node

## Guards the 20-minute chapter pacing model: the stage budget splits a chapter
## run into ~1200s, every combat stage expands into a deterministic wave plan
## that keeps authored enemy types and the boss wave, small tutorial waves get
## repeated into room-sized fights, and the live controller really feeds the
## expanded plan into the wave director and room graph.

const LevelDatabase := preload("res://game/scripts/campaign/level_database.gd")
const LevelWaves := preload("res://game/scripts/campaign/level_waves.gd")
const LevelPacing := preload("res://game/scripts/campaign/level_pacing.gd")
const RoomGraph := preload("res://game/scripts/campaign/room_graph.gd")
const RoomMapPanel := preload("res://game/scripts/environment/room_map_panel.gd")
const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

const MAIN_CHAPTERS := ["chapter1", "chapter2", "chapter3", "chapter4", "chapter5"]
const HIDDEN_CHAPTERS := ["hidden_nazhong", "hidden_beimang"]

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    _check_model_constants()
    _check_level_plans()
    _check_chapter_budgets()
    await _check_controller_uses_plan()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_model_constants() -> void:
    _check("run_target_is_1200s", is_equal_approx(LevelPacing.RUN_TARGET_SECONDS, 1200.0))
    _check("stage_target_3_layers", absf(LevelPacing.stage_target_seconds(0, 3) - 400.0) < 0.01)
    _check("stage_target_4_layers", absf(LevelPacing.stage_target_seconds(0, 4) - 300.0) < 0.01)
    _check("stage_target_2_layers_clamped", absf(LevelPacing.stage_target_seconds(0, 2) - 460.0) < 0.01)
    _check("chapter1_has_3_layers", LevelPacing.chapter_layer_count("chapter1") == 3)
    _check("chapter5_has_4_layers", LevelPacing.chapter_layer_count("chapter5") == 4)
    _check("hidden_has_2_layers", LevelPacing.chapter_layer_count("hidden_nazhong") == 2)

func _check_level_plans() -> void:
    for chapter_id in MAIN_CHAPTERS + HIDDEN_CHAPTERS:
        var chapter := LevelDatabase.get_chapter(chapter_id)
        var layers: Array = chapter.get("layers", [])
        for layer_index in layers.size():
            for level in layers[layer_index]:
                var level_id := str(level.get("id", ""))
                var level_type := str(level.get("type", "battle"))
                var plan := LevelPacing.build_plan(level_id, layer_index, layers.size())
                if level_type == "event" or level_type == "rest" or level_type == "curse_altar" \
                        or LevelWaves.is_non_combat(level_id):
                    _check("non_combat_empty_plan:" + level_id, (plan["waves"] as Array).is_empty())
                    continue
                var waves: Array = plan["waves"]
                var target: float = float(plan["target_seconds"])
                var estimated: float = float(plan["estimated_seconds"])
                _check("plan_deterministic:" + level_id,
                    LevelPacing.build_plan(level_id, layer_index, layers.size()) == plan)
                _check("plan_room_count_range:" + level_id,
                    waves.size() >= LevelPacing.MIN_ROOMS_PER_STAGE
                    and waves.size() <= LevelPacing.MAX_ROOMS_PER_STAGE)
                _check("plan_estimate_within_band:" + level_id,
                    estimated >= target * 0.72 and estimated <= target * 1.18)
                var authored := LevelWaves.get_waves(level_id)
                var authored_has_boss := bool(authored[authored.size() - 1].get("boss", false))
                var plan_has_boss := bool(waves[waves.size() - 1].get("boss", false))
                _check("plan_keeps_boss_flag:" + level_id, plan_has_boss == authored_has_boss)
                if authored_has_boss:
                    _check("plan_boss_wave_untouched:" + level_id,
                        waves[waves.size() - 1]["spawns"] == authored[authored.size() - 1]["spawns"])
                    _check("plan_has_pre_boss_rooms:" + level_id, waves.size() >= 3)
                var types_ok := true
                var enemies_in_plan := 0
                for wave in waves:
                    if bool(wave.get("boss", false)):
                        continue
                    enemies_in_plan += LevelPacing.wave_enemy_count(wave)
                    for spawn in wave.get("spawns", []):
                        if not LevelWaves.enemy_allowed_in_level(level_id, str(spawn[0])):
                            types_ok = false
                _check("plan_enemy_types_allowed:" + level_id, types_ok)
                _check("plan_density_expands_small_waves:" + level_id,
                    enemies_in_plan >= LevelWaves.total_enemies(level_id))
                # Room graph built from the plan must still fit the HUD map.
                var graph := RoomGraph.build(waves.size(), authored_has_boss, 12345 + layer_index)
                var layout := RoomMapPanel.compute_layout(graph["nodes"])
                var positions: Dictionary = layout.get("positions", {})
                var fits := positions.size() == (graph["nodes"] as Array).size()
                var cell: float = float(layout.get("cell", 0.0))
                for key in positions.keys():
                    var point: Vector2 = positions[key]
                    if point.x - cell * 0.5 < 0.0 or point.y - cell * 0.5 < 0.0 \
                            or point.x + cell * 0.5 > 250.0 or point.y + cell * 0.5 > 76.0:
                        fits = false
                _check("plan_room_map_fits_hud:" + level_id, fits)
                _check("plan_total_enemies_matches:" + level_id,
                    int(plan["total_enemies"]) == enemies_in_plan)
                print("INFO plan %s target=%.0f est=%.0f rooms=%d enemies=%d" % [
                    level_id, target, estimated, waves.size(), enemies_in_plan
                ])

func _check_chapter_budgets() -> void:
    for chapter_id in MAIN_CHAPTERS:
        var estimate := LevelPacing.estimate_chapter_seconds(chapter_id)
        _check("chapter_budget_within_15pct:" + chapter_id, absf(estimate - 1200.0) <= 180.0)
        print("INFO chapter %s est=%.0f" % [chapter_id, estimate])
    for chapter_id in HIDDEN_CHAPTERS:
        var estimate := LevelPacing.estimate_chapter_seconds(chapter_id)
        _check("hidden_chapter_budget:" + chapter_id, estimate >= 800.0 and estimate <= 1250.0)
        print("INFO chapter %s est=%.0f" % [chapter_id, estimate])
    # More players bring more enemies but should not shorten the chapter.
    var solo := LevelPacing.estimate_chapter_seconds("chapter1", 1)
    var squad := LevelPacing.estimate_chapter_seconds("chapter1", 4)
    _check("coop_does_not_shorten_budget", squad >= solo * 0.9)

func _check_controller_uses_plan() -> void:
    Progression.unlocked_chapters.assign(MAIN_CHAPTERS + HIDDEN_CHAPTERS)
    GameState.selected_character = "guanyu"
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
    scene.set("force_pacing_for_test", true)
    get_tree().root.add_child(scene)
    get_tree().current_scene = scene
    for _i in 4:
        await get_tree().physics_frame
    var plan: Dictionary = scene.get("_pacing_plan")
    var plan_waves: Array = plan.get("waves", [])
    var director: Node = scene.get("wave_director")
    var rooms: Node = scene.get("room_manager")
    _check("ctrl_pacing_plan_built", plan_waves.size() >= 3)
    _check("ctrl_director_uses_plan", director != null
        and int(director.call("total_waves")) == plan_waves.size())
    _check("ctrl_director_not_authored_count", director != null
        and int(director.call("total_waves")) > LevelWaves.wave_count("c1_camp"))
    _check("ctrl_room_manager_present", rooms != null)
    _check("ctrl_room_graph_expanded", rooms != null
        and int(rooms.get("total_rooms")) >= plan_waves.size() + 1)
    _check("ctrl_first_room_wave_has_density", not plan_waves.is_empty()
        and LevelPacing.wave_enemy_count(plan_waves[0]) > LevelWaves.wave_count("c1_camp"))
    # The first room should actually queue the plan's first wave.
    var queue_size: int = (director.get("_spawn_queue") as Array).size()
    var spawned: int = get_tree().get_nodes_in_group("enemies").size()
    _check("ctrl_first_wave_queued_from_plan", queue_size + spawned
        == LevelPacing.wave_enemy_count(plan_waves[0]))
    scene.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame

func _check(label: String, condition: bool) -> void:
    _total += 1
    if not condition:
        _failed += 1
        print("FAIL " + label)
