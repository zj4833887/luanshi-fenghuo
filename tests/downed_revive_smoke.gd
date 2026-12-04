extends Node

const PLAYER := preload("res://game/scenes/characters/player.tscn")
const DOWNED_ID := 21
const REVIVER_ID := 22

var checks: Array[String] = []
var downed: Node
var reviver: Node

func _ready() -> void:
    await get_tree().process_frame
    BattleAuthority.setup_host()
    downed = _spawn_player(DOWNED_ID, Vector2(500, 600), false)
    reviver = _spawn_player(REVIVER_ID, Vector2(540, 600), true)
    downed.set("gravity", 0.0)
    reviver.set("gravity", 0.0)
    await get_tree().process_frame
    await get_tree().physics_frame

    BattleAuthority.request_player_damage(DOWNED_ID, 999999, downed.global_position)
    _check("downed_on_lethal", bool(downed.get("is_downed")))
    _check("downed_not_freed", is_instance_valid(downed) and not downed.is_queued_for_deletion())
    _check("downed_timer_started", float(downed.get("downed_time_left")) > 25.0)

    downed.receive_authority_player_damage(50, downed.global_position)
    _check("downed_ignores_damage", bool(downed.get("is_downed")))

    BattleAuthority.request_revive(REVIVER_ID, DOWNED_ID, true)
    _check("revive_starts", int(downed.get("reviver_owner_id")) == REVIVER_ID)
    var progressed := await _wait_until(func() -> bool:
        return float(downed.get("revive_progress")) > 0.1
    , 2.0)
    _check("revive_progresses", progressed)

    BattleAuthority.request_revive(REVIVER_ID, DOWNED_ID, false)
    await get_tree().create_timer(0.15).timeout
    _check("revive_cancel_resets", float(downed.get("revive_progress")) == 0.0)

    BattleAuthority.request_revive(REVIVER_ID, DOWNED_ID, true)
    var revived := await _wait_until(func() -> bool:
        return not bool(downed.get("is_downed"))
    , 5.0)
    _check("revive_completes", revived)
    _check("revive_30_percent", int(downed.get("current_health")) == int(
        float(downed.get("maximum_health")) * 0.3
    ))
    _check("revive_invulnerable", float(downed.get("invulnerable_time_left")) > 1.0)
    downed.receive_authority_player_damage(99, downed.global_position)
    _check("invulnerable_blocks_damage", int(downed.get("current_health")) > 0)

    downed.set("invulnerable_time_left", 0.0)
    reviver.global_position = Vector2(2000, 600)
    BattleAuthority.request_player_damage(DOWNED_ID, 999999, downed.global_position)
    _check("second_downed", bool(downed.get("is_downed")))
    BattleAuthority.request_revive(REVIVER_ID, DOWNED_ID, true)
    await get_tree().create_timer(0.2).timeout
    _check("revive_rejects_far", int(downed.get("reviver_owner_id")) == 0)
    _finish()

func _spawn_player(owner_id: int, position_value: Vector2, local: bool) -> Node:
    var node := PLAYER.instantiate()
    get_tree().root.add_child(node)
    node.global_position = position_value
    node.setup_network_owner(owner_id, local)
    return node

func _wait_until(condition: Callable, timeout: float) -> bool:
    var waited := 0.0
    while waited < timeout:
        if condition.call():
            return true
        await get_tree().process_frame
        waited += get_process_delta_time()
    return false

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    var summary := " ".join(checks)
    print("RESULT " + summary)
    get_tree().quit(0 if not "FAIL" in summary else 1)
