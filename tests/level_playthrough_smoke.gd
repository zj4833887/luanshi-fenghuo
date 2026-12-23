extends Node

## 端到端验证：真的把「黄巾之乱 · 黄巾营地」从开局打到结算，
## 而不是只断言节点存在。
##
## 做法：把波次导演的敌人生成换成"立刻结算"，用真实的 take_damage
## 路径逐个打死；断言波次推进、目标完成、结算面板出现。

const BATTLE := preload("res://game/scenes/environment/test_plain.tscn")

var _checks: Array[String] = []
var _scene: Node

func _ready() -> void:
    await get_tree().process_frame
    Progression.unlocked_chapters = ["chapter1", "chapter2", "chapter3", "chapter4", "chapter5",
        "hidden_nazhong", "hidden_beimang"]
    Progression.chapter_layer_progress.clear()
    GameState.selected_character = "guanyu"
    if GameState.run_seed == 0:
        GameState.begin_run()

    _scene = BATTLE.instantiate()
    _scene.set("chapter_id", "chapter1")
    _scene.set("level_id", "c1_camp")
    _scene.set("level_type", "battle")
    _scene.set("objective_type", "survive")
    _scene.set("is_boss_level", false)
    _scene.set("difficulty", 1)
    _scene.set("selected_character", "guanyu")
    get_tree().root.add_child(_scene)
    get_tree().current_scene = _scene
    await get_tree().physics_frame
    await get_tree().physics_frame
    await get_tree().process_frame

    var player: Node = _scene.get("player")
    _check("player_spawned", player != null)
    var director: Node = _scene.get_node_or_null("WaveDirector")
    _check("wave_director_attached", director != null)
    if player == null or director == null:
        _finish()
        return

    var total_waves: int = int(director.call("total_waves"))
    _check("wave_count_positive", total_waves > 0)

    # 玩家不能死：把血量和无敌打开，专注验证关卡推进链路。
    player.set("maximum_health", 99999)
    player.set("current_health", 99999)
    if "invulnerable_time" in player:
        player.set("invulnerable_time", 99999.0)

    var killed := 0
    var guard := 0
    var rooms: Node = _scene.get("room_manager")
    var branches_taken := 0
    while guard < 6000:
        guard += 1
        if _scene.get("_finished"):
            break
        var enemies := get_tree().get_nodes_in_group("enemies")
        for enemy in enemies:
            if enemy == null or not is_instance_valid(enemy):
                continue
            if int(enemy.get("current_health")) <= 0:
                continue
            if enemy.has_method("receive_authority_damage"):
                enemy.call("receive_authority_damage", 100000, player.global_position)
                killed += 1
        if director.call("get_phase") == "boss":
            var boss: Node = _scene.get("_boss_node")
            if boss != null and is_instance_valid(boss):
                boss.call("receive_authority_damage", 100000, player.global_position)
        # 分支探索：房间清完后必须真的走进一扇门才能继续，测试也要走。
        if rooms != null and not bool(rooms.get("is_transitioning")):
            var targets: Array = rooms.call("door_targets")
            if not targets.is_empty():
                rooms.call("enter_node", int(targets[0]))
                branches_taken += 1
                for _wait in range(90):
                    await get_tree().physics_frame
                    if not bool(rooms.get("is_transitioning")):
                        break
        await get_tree().physics_frame

    _check("enemies_were_killed", killed > 0)
    _check("branches_were_taken", branches_taken > 0)
    _check("level_finished", bool(_scene.get("_finished")))
    var result_screen: Node = _scene.get("result_screen")
    _check("result_screen_shown", result_screen != null and bool(result_screen.get("visible")))
    _check("wave_director_done", str(director.call("get_phase")) == "done")
    _check("progress_advanced", int(Progression.get_chapter_layer("chapter1")) > 0)
    print("INFO killed=%d waves=%d branches=%d guard=%d" % [killed, total_waves, branches_taken, guard])
    _finish()

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    var text := " ".join(_checks)
    print("RESULT " + text)
    get_tree().quit(1 if "FAIL" in text else 0)
