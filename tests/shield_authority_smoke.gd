extends Node

const PLAYER := preload("res://game/scenes/characters/player.tscn")
const OWNER_ID := 7

var checks: Array[String] = []
var player: Node

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)

    BattleAuthority.setup_host()
    player = PLAYER.instantiate()
    get_tree().root.add_child(player)
    player.setup_network_owner(OWNER_ID, false)
    await get_tree().process_frame
    await get_tree().physics_frame

    _check("player_found", BattleAuthority.find_player_by_owner(OWNER_ID) == player)
    _check("offline_host_authority", BattleAuthority.is_authority)
    _check("legacy_increment_rpc_removed", not BattleAuthority.has_method("_client_shield"))

    BattleAuthority.request_shield(OWNER_ID, 100)
    _check("host_add_shield", int(player.shield_points) == 100)

    var cap := int(player.get_shield_cap())
    _check("shield_cap_positive", cap > 0)
    BattleAuthority.request_shield(OWNER_ID, 999999)
    _check("host_shield_capped", int(player.shield_points) == cap)

    player.receive_authority_shield(0)
    BattleAuthority.request_shield(OWNER_ID, 200)
    var health_before: int = int(player.current_health)
    BattleAuthority.request_player_damage(
        OWNER_ID, 50, player.global_position + Vector2(10.0, 0.0)
    )
    _check("hit_consumes_shield", int(player.shield_points) == 150)
    _check("absorbed_hit_keeps_health", int(player.current_health) == health_before)

    BattleAuthority.request_player_damage(
        OWNER_ID, 200, player.global_position + Vector2(10.0, 0.0)
    )
    _check(
        "overflow_damages_health",
        int(player.shield_points) == 0 and int(player.current_health) < health_before
    )

    player.receive_authority_shield(77)
    BattleAuthority._client_player_shield(OWNER_ID, 12)
    _check("client_absolute_not_additive", int(player.shield_points) == 12)
    BattleAuthority._client_player_shield(OWNER_ID, 12)
    _check("client_repeated_absolute_idempotent", int(player.shield_points) == 12)

    BattleAuthority._client_player_shield(OWNER_ID, 999999)
    _check("client_shield_capped", int(player.shield_points) == cap)
    BattleAuthority._client_player_shield(OWNER_ID, -5)
    _check("client_shield_floor_zero", int(player.shield_points) == 0)

    _finish()

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    var summary := " ".join(checks)
    print("RESULT " + summary)
    get_tree().quit(0 if not "FAIL" in summary else 1)
