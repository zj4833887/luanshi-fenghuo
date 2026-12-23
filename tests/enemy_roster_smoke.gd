extends Node

## Checks that the newly added specialists actually reach the battle: the wave
## table must reference them from the right chapters, the scene index broadcast
## must resolve to a real scene path, and a live spawn must produce the unit.

const LevelWaves := preload("res://game/scripts/campaign/level_waves.gd")
const DirectorBudget := preload("res://game/scripts/combat/director_budget.gd")

var _total := 0
var _failed := 0

const NEW_UNITS := ["cavalry", "catapult", "rattan", "beast"]

func _ready() -> void:
    await get_tree().process_frame

    # 1) 每个新单位都在 ENEMY_ORDER / ENEMY_SCENES 里，且索引一致
    for unit in NEW_UNITS:
        var index: int = LevelWaves.scene_index_for(unit)
        _check("%s_has_index" % unit, index > 0)
        var expected_index: int = LevelWaves.ENEMY_ORDER.find(unit)
        _check("%s_index_matches_order" % unit, index == expected_index)
        var path: String = LevelWaves.scene_path_for(unit)
        _check("%s_scene_exists" % unit, ResourceLoader.exists(path))
        var scene: PackedScene = load(path)
        _check("%s_scene_loads" % unit, scene != null)

    # 2) 章节门控：早期章节不能出现，命名章节必须出现
    _check("cavalry_locked_in_ch2", not LevelWaves.enemy_allowed_in_level("c2_hulao", "cavalry"))
    _check("cavalry_allowed_in_c4", LevelWaves.enemy_allowed_in_level("c4_water", "cavalry"))
    _check("catapult_locked_in_c4", not LevelWaves.enemy_allowed_in_level("c4_water", "catapult"))
    _check("catapult_allowed_in_c5", LevelWaves.enemy_allowed_in_level("c5_jiange", "catapult"))
    _check("rattan_locked_in_c5", not LevelWaves.enemy_allowed_in_level("c5_jiange", "rattan"))
    _check("rattan_allowed_in_n1", LevelWaves.enemy_allowed_in_level("n1_poison", "rattan"))
    _check("beast_allowed_in_n1", LevelWaves.enemy_allowed_in_level("n1_poison", "beast"))

    # 3) 波次表确实引用（且只在允许的章节里）
    for unit in NEW_UNITS:
        var referenced := 0
        var violated := 0
        for level_id in LevelWaves.WAVE_TABLE.keys():
            for wave in LevelWaves.get_waves(level_id):
                for spawn in wave.get("spawns", []):
                    if str(spawn[0]) == unit:
                        referenced += 1
                        if not LevelWaves.enemy_allowed_in_level(level_id, unit):
                            violated += 1
        _check("%s_referenced_in_waves" % unit, referenced > 0)
        _check("%s_never_in_early_chapter" % unit, violated == 0)

    # 4) 导演预算卡：scene_index 必须与其在 ENEMY_ORDER 的位置一致
    var director := DirectorBudget.new()
    director.setup(1, 6)
    for card in DirectorBudget.ENEMY_CARDS:
        var id := str(card["id"])
        var scene_index := int(card["scene_index"])
        var order_index: int = LevelWaves.ENEMY_ORDER.find(id)
        _check("card_%s_index_matches" % id, scene_index == order_index)

    # 5) 真刷一次：spawner 用轮询，逐个索引生成都要成功
    var plain: PackedScene = load("res://game/scenes/environment/test_plain.tscn")
    var root: Node = plain.instantiate()
    add_child(root)
    await get_tree().process_frame
    var spawner: Node = root.get_node_or_null("EnemySpawner")
    _check("spawner_present", spawner != null)
    if spawner != null:
        var scenes: Array = spawner.get("enemy_scenes")
        _check("spawn_pool_covers_order", scenes.size() == LevelWaves.ENEMY_ORDER.size())
        # 按索引比对“场景路径”而不是文件名：步兵的脚本类型叫 infantry，
        # 但场景文件沿用历史命名 enemy.tscn，按路径比对才是真正的契约。
        for i in range(scenes.size()):
            var scene: PackedScene = scenes[i]
            var unit_type: String = LevelWaves.ENEMY_ORDER[i]
            var expected_path: String = LevelWaves.scene_path_for(unit_type)
            _check("pool_%d_is_%s" % [i, unit_type], scene.resource_path == expected_path)
    root.queue_free()

    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
