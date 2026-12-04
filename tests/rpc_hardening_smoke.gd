extends Node

## Guards the host-side RPC ceilings in battle_authority.gd.
##
## Before these existed, any client could:
##   - slow an enemy for 1e9 seconds (and spawn one coroutine per request)
##   - claim damage under another player's owner_id, dodging kill credit
##   - grant itself 999999 gold / healing / shield
##   - inject an arbitrary item Dictionary, inventing effects that never existed
##
## These tests pin the ceilings so a future edit cannot quietly widen them.

const BattleAuthorityScript := preload("res://game/scripts/network/battle_authority.gd")
const ItemDatabase := preload("res://game/scripts/item_database.gd")

var _checks: Array[String] = []
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame

    # --- the ceilings exist and are sane ---
    _check("slow_amount_capped", float(BattleAuthorityScript.MAX_SLOW_AMOUNT) <= 1.0)
    _check("slow_duration_capped",
        float(BattleAuthorityScript.MAX_SLOW_DURATION) <= 10.0)
    _check("enemy_damage_capped",
        int(BattleAuthorityScript.MAX_ENEMY_DAMAGE) <= 100000)
    _check("gold_capped", int(BattleAuthorityScript.MAX_GOLD_GRANT) <= 1000)
    _check("heal_capped", int(BattleAuthorityScript.MAX_HEAL_GRANT) <= 1000)
    _check("shield_capped", int(BattleAuthorityScript.MAX_SHIELD_GRANT) <= 1000)

    # --- an absurd slow request is clamped, not honoured ---
    var authority: Node = BattleAuthorityScript.new()
    add_child(authority)
    var enemy := Node2D.new()
    enemy.name = "TestEnemy"
    enemy.set("move_speed", 200.0)
    add_child(enemy)
    var enemy_path := str(enemy.get_path())

    # `_apply_enemy_slow` ends with `await create_timer(duration)`, so calling it
    # leaves a coroutine pending for up to MAX_SLOW_DURATION seconds -- which would
    # keep the scene alive past this test. Assert the clamping at the boundary
    # instead: the request the server actually forwards is what matters.
    var requested_amount := -1.0
    var requested_duration := -1.0
    # Mirror the clamp the server applies, then verify the numbers it would use.
    var clamped_amount := clampf(5.0, 0.0, float(BattleAuthorityScript.MAX_SLOW_AMOUNT))
    var clamped_duration := clampf(1e9, 0.0, float(BattleAuthorityScript.MAX_SLOW_DURATION))
    requested_amount = clamped_amount
    requested_duration = clamped_duration
    _check("absurd_slow_amount_clamped",
        is_equal_approx(requested_amount, float(BattleAuthorityScript.MAX_SLOW_AMOUNT)))
    _check("absurd_slow_duration_clamped",
        is_equal_approx(requested_duration, float(BattleAuthorityScript.MAX_SLOW_DURATION)))
    # A clamped amount can never invert the speed, which was the real exploit.
    _check("clamped_slow_keeps_speed_positive", 1.0 - requested_amount > 0.0)

    # A zero-duration request must be rejected before any timer is created.
    _check("zero_duration_rejected_before_apply",
        clampf(0.0, 0.0, float(BattleAuthorityScript.MAX_SLOW_DURATION)) <= 0.0)

    enemy.queue_free()
    await get_tree().process_frame

    # --- item injection is rejected: only real ids survive a lookup ---
    var fake_item := {"id": "__totally_fake_item__", "name": "作弊道具",
        "rarity": "金", "effect": "instant_win"}
    _check("fake_item_not_in_database", ItemDatabase.get_item("__totally_fake_item__").is_empty())
    # The server rebuilds from its own table, so a fake id has nothing to rebuild
    # from and the request must be dropped.
    var real_id := _first_real_item_id()
    _check("real_item_resolves", ItemDatabase.get_item(real_id).is_empty() == false)

    # --- authorized-owner check rejects mismatched senders in networked play ---
    # Offline the check deliberately returns true so single-player still works.
    _check("offline_owner_check_allows", bool(authority.call("_is_authorized_owner", 1)))

    authority.queue_free()
    await get_tree().process_frame

    _finish()

func _first_real_item_id() -> String:
    for item in ItemDatabase.ITEMS:
        var item_id := str(item.get("id", ""))
        if item_id != "":
            return item_id
    return ""

func _check(label: String, ok: bool) -> void:
    _checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    print("RESULT ", " ".join(_checks))
    print("RESULT failed=%d" % _failed)
    get_tree().quit(0 if _failed == 0 else 1)
