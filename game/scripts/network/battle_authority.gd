extends Node

const MODE_AUTO := -1
const MODE_CLIENT := 0
const MODE_HOST := 1

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const HexDatabase := preload("res://game/scripts/combat/hex_database.gd")

var _authority_mode: int = MODE_AUTO
var _downed_states: Dictionary = {}
var _downed_tick_accum: float = 0.0
const DOWNED_TICK_INTERVAL := 0.1

var is_authority: bool:
    get:
        if _authority_mode == MODE_AUTO:
            if NetworkManager.is_network_active():
                return multiplayer.is_server()
            return true
        return _authority_mode == MODE_HOST
    set(value):
        _authority_mode = MODE_HOST if value else MODE_CLIENT

func can_request() -> bool:
    return is_authority or NetworkManager.is_network_active()

## Ceilings for client-supplied numbers. A client that sends an absurd value is
## either buggy or hostile; either way the host must not honour it verbatim.
const MAX_SLOW_AMOUNT := 0.8
const MAX_SLOW_DURATION := 8.0
const MAX_GOLD_GRANT := 500
const MAX_HEAL_GRANT := 200
const MAX_SHIELD_GRANT := 200
## A single hit cannot plausibly exceed this. Without a ceiling a client could
## one-shot any enemy, including a boss, by claiming an enormous amount.
const MAX_ENEMY_DAMAGE := 9999

func _is_authorized_owner(owner_id: int) -> bool:
    if not NetworkManager.is_network_active():
        return true
    if not multiplayer.is_server():
        return false
    return owner_id > 0 and owner_id == multiplayer.get_remote_sender_id()

func begin_attack() -> int:
    if is_authority:
        return CombatEventBus.begin_attack()
    return int(Time.get_ticks_usec() ^ randi())

func request_skill_cast(
    owner_id: int, character_id: String, skill_name: String, cast_position: Vector2
) -> void:
    if is_authority:
        _emit_skill_cast_for(owner_id, character_id, skill_name, cast_position)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_skill_cast.rpc_id(
            NetworkManager.host_peer_id(), owner_id, character_id, skill_name, cast_position
        )

@rpc("any_peer", "call_remote", "reliable")
func _server_skill_cast(
    owner_id: int, character_id: String, skill_name: String, cast_position: Vector2
) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if owner_id != multiplayer.get_remote_sender_id():
        return
    _emit_skill_cast_for(owner_id, character_id, skill_name, cast_position)

func _emit_skill_cast_for(
    owner_id: int, character_id: String, skill_name: String, cast_position: Vector2
) -> void:
    var caster := find_player_by_owner(owner_id)
    if caster == null:
        return
    CombatEventBus.emit_event("skill_cast", caster, {
        "character_id": character_id,
        "skill": skill_name,
        "position": cast_position
    })

func request_talisman_cast(
    owner_id: int, item_id: String, cast_position: Vector2, direction: int
) -> void:
    if item_id == "":
        return
    if is_authority:
        _apply_talisman(owner_id, item_id, cast_position, direction)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_talisman_cast.rpc_id(NetworkManager.host_peer_id(), owner_id, item_id, cast_position, direction)

@rpc("any_peer", "call_remote", "reliable")
func _server_talisman_cast(
    owner_id: int, item_id: String, cast_position: Vector2, direction: int
) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if owner_id != multiplayer.get_remote_sender_id():
        return
    _apply_talisman(owner_id, item_id, cast_position, direction)

func _apply_talisman(
    owner_id: int, item_id: String, cast_position: Vector2, direction: int
) -> void:
    var target := find_player_by_owner(owner_id)
    if target == null or not target.has_method("receive_authority_talisman_effect"):
        return
    target.receive_authority_talisman_effect(item_id, cast_position, direction)
    if NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(
            self, "_client_talisman_effect", [owner_id, item_id, cast_position, direction]
        )

@rpc("authority", "call_remote", "reliable")
func _client_talisman_effect(
    owner_id: int, item_id: String, cast_position: Vector2, direction: int
) -> void:
    var target := find_player_by_owner(owner_id)
    if target != null and target.has_method("receive_authority_talisman_effect"):
        target.receive_authority_talisman_effect(item_id, cast_position, direction)

func setup_host() -> void:
    _authority_mode = MODE_HOST

func setup_client() -> void:
    _authority_mode = MODE_CLIENT

func setup_auto() -> void:
    _authority_mode = MODE_AUTO

func request_enemy_damage(enemy: Node, amount: int, source_position: Vector2) -> void:
    var enemy_path := str(enemy.get_path())
    if is_authority:
        _apply_enemy_damage(enemy_path, amount, source_position)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_enemy_damage.rpc_id(
            NetworkManager.host_peer_id(), enemy_path, amount, source_position, multiplayer.get_unique_id()
        )

@rpc("any_peer", "call_remote", "reliable")
func _server_enemy_damage(
    enemy_path: String, amount: int, source_position: Vector2, owner_id: int = 0
) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if owner_id <= 0:
        owner_id = multiplayer.get_remote_sender_id()
    # `owner_id` used to be taken on trust, so a client could attribute damage to
    # another player (or to nobody) and dodge every kill credit check.
    if NetworkManager.is_network_active() and not _is_authorized_owner(owner_id):
        return
    if amount <= 0:
        return
    _apply_enemy_damage(enemy_path, mini(amount, MAX_ENEMY_DAMAGE), source_position, owner_id)

func _apply_enemy_damage(
    enemy_path: String, amount: int, source_position: Vector2, owner_id: int = 0
) -> void:
    var target := get_node_or_null(NodePath(enemy_path))
    if target == null or not target.has_method("receive_authority_damage"):
        return
    if owner_id > 0:
        var attacker := find_player_by_owner(owner_id)
        if attacker != null:
            target.set("_last_hit_attacker", attacker)
    target.receive_authority_damage(amount, source_position)

func request_hit_event(
    owner_id: int,
    enemy_path: String,
    amount: int,
    attack_kind: String,
    attack_id: int,
    proc: float,
    is_crit: bool
) -> void:
    if is_authority:
        _emit_hit_event_for(owner_id, enemy_path, amount, attack_kind, attack_id, proc, is_crit)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_hit_event.rpc_id(
            NetworkManager.host_peer_id(), owner_id, enemy_path, amount, attack_kind, attack_id, proc, is_crit
        )

@rpc("any_peer", "call_remote", "reliable")
func _server_hit_event(
    owner_id: int,
    enemy_path: String,
    amount: int,
    attack_kind: String,
    attack_id: int,
    proc: float,
    is_crit: bool
) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if not _is_authorized_owner(owner_id):
        return
    _emit_hit_event_for(owner_id, enemy_path, amount, attack_kind, attack_id, proc, is_crit)

func _emit_hit_event_for(
    owner_id: int,
    enemy_path: String,
    amount: int,
    attack_kind: String,
    attack_id: int,
    proc: float,
    is_crit: bool
) -> void:
    var attacker := find_player_by_owner(owner_id)
    var target := get_node_or_null(NodePath(enemy_path))
    if attacker == null or target == null or not is_instance_valid(target):
        return
    var payload := {
        "target": target,
        "target_id": int(target.get_instance_id()),
        "amount": amount,
        "attack_kind": attack_kind,
        "attack_id": attack_id,
        "proc": proc,
        "crit": is_crit,
        "position": target.global_position
    }
    CombatEventBus.emit_event("hit", attacker, payload)
    if is_crit:
        CombatEventBus.emit_event("crit", attacker, payload)

func find_player_by_owner(owner_id: int) -> Node:
    for player_node in get_tree().get_nodes_in_group("players"):
        if "network_owner_id" in player_node and int(player_node.network_owner_id) == owner_id:
            return player_node
    return null

func find_local_player() -> Node:
    for player_node in get_tree().get_nodes_in_group("players"):
        if "is_local_player" in player_node and player_node.is_local_player:
            return player_node
    return null

func find_coin_by_id(coin_id: int) -> Node:
    for coin in get_tree().get_nodes_in_group("coins"):
        if "coin_id" in coin and int(coin.coin_id) == coin_id:
            return coin
    return null

func request_coin_collect(coin_id: int, owner_id: int, value: int) -> void:
    if coin_id == 0:
        return
    if is_authority:
        _apply_coin_collect(coin_id, owner_id, value)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_coin_collect.rpc_id(NetworkManager.host_peer_id(), coin_id, owner_id, value)

@rpc("any_peer", "call_remote", "reliable")
func _server_coin_collect(coin_id: int, owner_id: int, value: int) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if not _is_authorized_owner(owner_id):
        return
    _apply_coin_collect(coin_id, owner_id, value)

func _apply_coin_collect(coin_id: int, owner_id: int, value: int) -> void:
    var coin := find_coin_by_id(coin_id)
    if coin == null:
        if NetworkManager.is_network_active():
            NetworkManager.broadcast_to_ready(self, "_client_coin_collected", [coin_id])
        return
    var target := find_player_by_owner(owner_id)
    if target == null:
        return
    var collected_value := value
    if "value" in coin:
        collected_value = int(coin.get("value"))
    _apply_gold(owner_id, collected_value)
    if NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_client_coin_collected", [coin_id])
    coin.call_deferred("queue_free")

@rpc("authority", "call_remote", "reliable")
func _client_coin_collected(coin_id: int) -> void:
    var coin := find_coin_by_id(coin_id)
    if coin != null:
        coin.call_deferred("queue_free")

func request_player_damage(owner_id: int, amount: int, source_position: Vector2) -> void:
    if is_authority:
        _apply_player_damage(owner_id, amount, source_position)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_player_damage.rpc_id(NetworkManager.host_peer_id(), owner_id, amount, source_position)

@rpc("any_peer", "call_remote", "reliable")
func _server_player_damage(owner_id: int, amount: int, source_position: Vector2) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if not _is_authorized_owner(owner_id):
        return
    _apply_player_damage(owner_id, amount, source_position)

func _apply_player_damage(owner_id: int, amount: int, source_position: Vector2) -> void:
    var target := find_player_by_owner(owner_id)
    if target == null or not target.has_method("receive_authority_player_damage"):
        return
    target.receive_authority_player_damage(amount, source_position)

func _process(delta: float) -> void:
    if not is_authority or _downed_states.is_empty():
        return
    _downed_tick_accum += delta
    if _downed_tick_accum < DOWNED_TICK_INTERVAL:
        return
    var elapsed := _downed_tick_accum
    _downed_tick_accum = 0.0
    for owner_id in _downed_states.keys():
        var state: Dictionary = _downed_states[owner_id]
        var target := find_player_by_owner(int(owner_id))
        if target == null or not is_instance_valid(target):
            _downed_states.erase(owner_id)
            continue
        state["remaining"] = maxf(float(state["remaining"]) - elapsed, 0.0)
        if state["reviver"] != 0:
            var reviver := find_player_by_owner(int(state["reviver"]))
            if not _revive_request_valid(reviver, target):
                state["reviver"] = 0
                state["progress"] = 0.0
            else:
                var revive_duration := maxf(float(state.get("duration", 3.0)), 0.1)
                state["progress"] = minf(
                    float(state["progress"]) + elapsed / revive_duration, 1.0
                )
                if float(state["progress"]) >= 1.0:
                    _complete_revive(int(owner_id), target)
                    continue
        if float(state["remaining"]) <= 0.0:
            _downed_states.erase(owner_id)
            _broadcast_downed_state(int(owner_id), false, 0.0, 0.0, 0)
            target.finalize_death_authority()
            continue
        _broadcast_downed_state(
            int(owner_id), true, float(state["remaining"]), float(state["progress"]),
            int(state["reviver"])
        )

func handle_player_downed(player_node: Node) -> void:
    if not is_authority or player_node == null or not is_instance_valid(player_node):
        return
    var owner_id := int(player_node.get("network_owner_id"))
    if _downed_states.has(owner_id):
        return
    var has_teammate := _has_teammate(owner_id)
    var duration := float(player_node.get("downed_duration")) if has_teammate \
        else float(player_node.get("solo_downed_duration"))
    player_node.begin_downed_authority(duration)
    if not has_teammate:
        if NetworkManager.is_network_active():
            NetworkManager.broadcast_to_ready(
                self, "_client_downed_state", [owner_id, true, duration, 0.0, 0]
            )
        _schedule_solo_death(owner_id, duration)
        return
    _downed_states[owner_id] = {
        "remaining": duration,
        "progress": 0.0,
        "reviver": 0,
        "range": float(player_node.get("revive_range")),
        "duration": float(player_node.get("revive_duration")),
    }
    _broadcast_downed_state(owner_id, true, duration, 0.0, 0)

func _schedule_solo_death(owner_id: int, duration: float) -> void:
    await get_tree().create_timer(duration).timeout
    if not is_authority:
        return
    var target := find_player_by_owner(owner_id)
    if target == null or not is_instance_valid(target) or not bool(target.get("is_downed")):
        return
    target.set("downed_time_left", 0.0)
    if target.has_signal("downed_state_changed"):
        target.downed_state_changed.emit(true, 0.0, float(target.get("revive_progress")))
    _broadcast_downed_state(owner_id, false, 0.0, 0.0, 0)
    target.finalize_death_authority()

func request_revive(reviver_owner_id: int, target_owner_id: int, active: bool) -> void:
    if is_authority:
        _apply_revive_request(reviver_owner_id, target_owner_id, active)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_revive_request.rpc_id(NetworkManager.host_peer_id(), reviver_owner_id, target_owner_id, active)

@rpc("any_peer", "call_remote", "reliable")
func _server_revive_request(reviver_owner_id: int, target_owner_id: int, active: bool) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if reviver_owner_id != multiplayer.get_remote_sender_id():
        return
    _apply_revive_request(reviver_owner_id, target_owner_id, active)

func _apply_revive_request(reviver_owner_id: int, target_owner_id: int, active: bool) -> void:
    if not _downed_states.has(target_owner_id):
        return
    var reviver := find_player_by_owner(reviver_owner_id)
    var target := find_player_by_owner(target_owner_id)
    var state: Dictionary = _downed_states[target_owner_id]
    if not active:
        if int(state["reviver"]) == reviver_owner_id:
            state["reviver"] = 0
            state["progress"] = 0.0
            _broadcast_downed_state(target_owner_id, true, float(state["remaining"]), 0.0, 0)
        return
    if not _revive_request_valid(reviver, target):
        return
    state["reviver"] = reviver_owner_id
    _broadcast_downed_state(
        target_owner_id, true, float(state["remaining"]), float(state["progress"]), reviver_owner_id
    )

func _revive_request_valid(reviver: Node, target: Node) -> bool:
    if reviver == null or target == null or not is_instance_valid(reviver) \
            or not is_instance_valid(target):
        return false
    if bool(reviver.get("is_downed")) or int(reviver.get("current_health")) <= 0:
        return false
    var range_value := float(target.get("revive_range"))
    return reviver.global_position.distance_to(target.global_position) <= range_value

func _complete_revive(owner_id: int, target: Node) -> void:
    _downed_states.erase(owner_id)
    var restored := maxi(int(float(target.get("maximum_health")) * float(target.get("revive_health_ratio"))), 1)
    target.receive_authority_revived(restored)
    _broadcast_downed_state(owner_id, false, 0.0, 0.0, 0)
    if is_authority and NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_client_revived", [owner_id, restored])

func _has_teammate(owner_id: int) -> bool:
    for candidate in get_tree().get_nodes_in_group("players"):
        if int(candidate.get("network_owner_id")) == owner_id:
            continue
        return true
    return false

func _broadcast_downed_state(
    owner_id: int, downed: bool, remaining: float, progress: float, reviver_id: int
) -> void:
    var target := find_player_by_owner(owner_id)
    if target != null and target.has_method("receive_authority_downed_state"):
        target.receive_authority_downed_state(downed, remaining, progress, reviver_id)
    if is_authority and NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(
            self, "_client_downed_state", [owner_id, downed, remaining, progress, reviver_id]
        )

@rpc("authority", "call_remote", "reliable")
func _client_downed_state(
    owner_id: int, downed: bool, remaining: float, progress: float, reviver_id: int
) -> void:
    var target := find_player_by_owner(owner_id)
    if target != null and target.has_method("receive_authority_downed_state"):
        target.receive_authority_downed_state(downed, remaining, progress, reviver_id)

@rpc("authority", "call_remote", "reliable")
func _client_revived(owner_id: int, health_restored: int) -> void:
    var target := find_player_by_owner(owner_id)
    if target != null and target.has_method("receive_authority_revived"):
        target.receive_authority_revived(health_restored)

func broadcast_player_health(owner_id: int, current: int, maximum: int) -> void:
    if is_authority and NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_client_player_health", [owner_id, current, maximum])

@rpc("authority", "call_remote", "reliable")
func _client_player_health(owner_id: int, current: int, maximum: int) -> void:
    var target := find_player_by_owner(owner_id)
    if target != null and target.has_method("receive_authority_player_health"):
        target.receive_authority_player_health(current, maximum)

func request_gold(owner_id: int, amount: int) -> void:
    if is_authority:
        _apply_gold(owner_id, amount)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_gold.rpc_id(NetworkManager.host_peer_id(), owner_id, amount)

@rpc("any_peer", "call_remote", "reliable")
func _server_gold(owner_id: int, amount: int) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if not _is_authorized_owner(owner_id):
        return
    if amount <= 0:
        return
    _apply_gold(owner_id, mini(amount, MAX_GOLD_GRANT))

func _apply_gold(owner_id: int, amount: int) -> void:
    var target := find_player_by_owner(owner_id)
    if target == null or not target.has_method("receive_authority_gold"):
        return
    target.receive_authority_gold(amount)
    if is_authority and NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_client_gold", [owner_id, amount])

@rpc("authority", "call_remote", "reliable")
func _client_gold(owner_id: int, amount: int) -> void:
    var target := find_player_by_owner(owner_id)
    if target != null and target.has_method("receive_authority_gold"):
        target.receive_authority_gold(amount)

func request_heal(owner_id: int, amount: int) -> void:
    if is_authority:
        _apply_heal(owner_id, amount)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_heal.rpc_id(NetworkManager.host_peer_id(), owner_id, amount)

@rpc("any_peer", "call_remote", "reliable")
func _server_heal(owner_id: int, amount: int) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if not _is_authorized_owner(owner_id):
        return
    if amount <= 0:
        return
    _apply_heal(owner_id, mini(amount, MAX_HEAL_GRANT))

func _apply_heal(owner_id: int, amount: int) -> void:
    var target := find_player_by_owner(owner_id)
    if target == null or not target.has_method("heal"):
        return
    target.heal(amount)
    if is_authority and NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_client_heal", [owner_id, amount])

@rpc("authority", "call_remote", "reliable")
func _client_heal(owner_id: int, amount: int) -> void:
    var target := find_player_by_owner(owner_id)
    if target != null and target.has_method("heal"):
        target.heal(amount)

func request_shield(owner_id: int, amount: int) -> void:
    if amount <= 0:
        return
    if is_authority:
        _apply_shield(owner_id, amount)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_shield.rpc_id(NetworkManager.host_peer_id(), owner_id, amount)

@rpc("any_peer", "call_remote", "reliable")
func _server_shield(owner_id: int, amount: int) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if not _is_authorized_owner(owner_id):
        return
    if amount <= 0:
        return
    _apply_shield(owner_id, mini(amount, MAX_SHIELD_GRANT))

func _apply_shield(owner_id: int, amount: int) -> void:
    var target := find_player_by_owner(owner_id)
    if target == null or not target.has_method("add_shield"):
        return
    target.add_shield(amount)
    if is_authority and NetworkManager.is_network_active():
        broadcast_player_shield(owner_id, int(target.get("shield_points")))

func broadcast_player_shield(owner_id: int, current: int) -> void:
    if is_authority and NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_client_player_shield", [owner_id, current])

@rpc("authority", "call_remote", "reliable")
func _client_player_shield(owner_id: int, current: int) -> void:
    var target := find_player_by_owner(owner_id)
    if target != null and target.has_method("receive_authority_shield"):
        target.receive_authority_shield(current)

func request_enemy_slow(enemy: Node, amount: float, duration: float) -> void:
    if enemy == null or not is_instance_valid(enemy):
        return
    var enemy_path := str(enemy.get_path())
    if is_authority:
        _apply_enemy_slow(enemy_path, amount, duration)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_enemy_slow.rpc_id(NetworkManager.host_peer_id(), enemy_path, amount, duration)

@rpc("any_peer", "call_remote", "reliable")
func _server_enemy_slow(enemy_path: String, amount: float, duration: float) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    # A client used to be able to pass any duration here, including 1e9, which
    # froze an enemy for the rest of the run and spawned one coroutine per call.
    # Clamp to something a real slow can plausibly be.
    var safe_amount := clampf(amount, 0.0, MAX_SLOW_AMOUNT)
    var safe_duration := clampf(duration, 0.0, MAX_SLOW_DURATION)
    if safe_duration <= 0.0:
        return
    _apply_enemy_slow(enemy_path, safe_amount, safe_duration)

func _apply_enemy_slow(enemy_path: String, amount: float, duration: float) -> void:
    var target := get_node_or_null(NodePath(enemy_path))
    if target == null or not ("move_speed" in target):
        return
    var base_speed: float = float(target.get_meta("base_move_speed", target.move_speed))
    if not target.has_meta("base_move_speed"):
        target.set_meta("base_move_speed", base_speed)
    target.move_speed = base_speed * (1.0 - clampf(amount, 0.0, 0.8))
    var until_ms := Time.get_ticks_msec() + int(maxf(duration, 0.0) * 1000.0)
    target.set_meta("slow_until_msec", until_ms)
    await get_tree().create_timer(duration).timeout
    if not is_instance_valid(target):
        return
    if int(target.get_meta("slow_until_msec", 0)) > Time.get_ticks_msec():
        return
    target.move_speed = base_speed
    target.set_meta("slow_until_msec", 0)
    target.remove_meta("base_move_speed")

func request_item(owner_id: int, item: Dictionary) -> void:
    if is_authority:
        _apply_item(owner_id, item)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_item.rpc_id(NetworkManager.host_peer_id(), owner_id, item)

func find_pickup_by_id(pickup_id: int) -> Node:
    for pickup in get_tree().get_nodes_in_group("item_pickups"):
        if "pickup_id" in pickup and int(pickup.pickup_id) == pickup_id:
            return pickup
    return null

func request_item_pickup(pickup_id: int, owner_id: int, item: Dictionary) -> void:
    if pickup_id == 0:
        return
    if is_authority:
        _apply_item_pickup(pickup_id, owner_id, item)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_item_pickup.rpc_id(NetworkManager.host_peer_id(), pickup_id, owner_id, item)

@rpc("any_peer", "call_remote", "reliable")
func _server_item_pickup(pickup_id: int, owner_id: int, item: Dictionary) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if not _is_authorized_owner(owner_id):
        return
    _apply_item_pickup(pickup_id, owner_id, item)

func _apply_item_pickup(pickup_id: int, owner_id: int, item: Dictionary) -> void:
    var pickup := find_pickup_by_id(pickup_id)
    if pickup == null:
        return
    var collected_item := item
    if "item" in pickup:
        collected_item = pickup.get("item")
    _apply_item(owner_id, collected_item)
    if NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_client_item_pickup", [pickup_id])
    pickup.call_deferred("queue_free")

@rpc("authority", "call_remote", "reliable")
func _client_item_pickup(pickup_id: int) -> void:
    var pickup := find_pickup_by_id(pickup_id)
    if pickup != null:
        pickup.call_deferred("queue_free")

@rpc("any_peer", "call_remote", "reliable")
func _server_item(owner_id: int, item: Dictionary) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if not _is_authorized_owner(owner_id):
        return
    # The client used to hand over a whole Dictionary, so it could invent an item
    # with any name, rarity or effect. Accept only an id the host can look up, and
    # let the host build the item from its own table.
    var item_id := str(item.get("id", ""))
    if item_id == "":
        return
    var authoritative: Dictionary = ItemDatabase.get_item(item_id)
    if authoritative.is_empty():
        return
    _apply_item(owner_id, authoritative)

func _apply_item(owner_id: int, item: Dictionary) -> void:
    var target := find_player_by_owner(owner_id)
    if target == null or not target.has_method("receive_authority_item"):
        return
    target.receive_authority_item(item)
    if is_authority and NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_client_item", [owner_id, item])

@rpc("authority", "call_remote", "reliable")
func _client_item(owner_id: int, item: Dictionary) -> void:
    var target := find_player_by_owner(owner_id)
    if target != null and target.has_method("receive_authority_item"):
        target.receive_authority_item(item)

## ------------------------------------------------------------ hex augments
## A hex choice is a run-long power spike, so like items the client only sends
## the hex id it picked; the host looks the id up in its own table, rejects
## duplicates/overflow, applies it to the authoritative player and mirrors the
## accepted id to every peer.

const MAX_HEX_PER_RUN := 8

func request_hex_choice(owner_id: int, hex_id: String) -> void:
    if hex_id == "":
        return
    if is_authority:
        _apply_hex_choice(owner_id, hex_id)
    elif NetworkManager.is_network_active() and NetworkManager.is_connection_ready():
        _server_hex_choice.rpc_id(NetworkManager.host_peer_id(), owner_id, hex_id)

@rpc("any_peer", "call_remote", "reliable")
func _server_hex_choice(owner_id: int, hex_id: String) -> void:
    if multiplayer.get_unique_id() != NetworkManager.host_peer_id():
        return
    if not _is_authorized_owner(owner_id):
        return
    _apply_hex_choice(owner_id, hex_id)

func _apply_hex_choice(owner_id: int, hex_id: String) -> void:
    if not HexDatabase.has_hex(hex_id):
        return
    var target := find_player_by_owner(owner_id)
    if target == null or not target.has_method("receive_authority_hex"):
        return
    var owned: Array = target.get("hex_ids")
    if owned is Array and owned.size() >= MAX_HEX_PER_RUN:
        return
    var accepted := bool(target.receive_authority_hex(hex_id))
    if not accepted:
        return
    if NetworkManager.is_network_active():
        NetworkManager.broadcast_to_ready(self, "_client_hex", [owner_id, hex_id])

@rpc("authority", "call_remote", "reliable")
func _client_hex(owner_id: int, hex_id: String) -> void:
    var target := find_player_by_owner(owner_id)
    if target != null and target.has_method("receive_authority_hex"):
        target.receive_authority_hex(hex_id)
