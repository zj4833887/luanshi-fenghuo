extends Node

const MODE_AUTO := -1
const MODE_CLIENT := 0
const MODE_HOST := 1

var _authority_mode: int = MODE_AUTO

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
            1, owner_id, character_id, skill_name, cast_position
        )

@rpc("any_peer", "call_remote", "reliable")
func _server_skill_cast(
    owner_id: int, character_id: String, skill_name: String, cast_position: Vector2
) -> void:
    if multiplayer.get_unique_id() != 1:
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
        _server_talisman_cast.rpc_id(1, owner_id, item_id, cast_position, direction)

@rpc("any_peer", "call_remote", "reliable")
func _server_talisman_cast(
    owner_id: int, item_id: String, cast_position: Vector2, direction: int
) -> void:
    if multiplayer.get_unique_id() != 1:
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
            1, enemy_path, amount, source_position, multiplayer.get_unique_id()
        )

@rpc("any_peer", "call_remote", "reliable")
func _server_enemy_damage(
    enemy_path: String, amount: int, source_position: Vector2, owner_id: int = 0
) -> void:
    if multiplayer.get_unique_id() != 1:
        return
    _apply_enemy_damage(enemy_path, amount, source_position, owner_id)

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
            1, owner_id, enemy_path, amount, attack_kind, attack_id, proc, is_crit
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
    if multiplayer.get_unique_id() != 1:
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
        _server_coin_collect.rpc_id(1, coin_id, owner_id, value)

@rpc("any_peer", "call_remote", "reliable")
func _server_coin_collect(coin_id: int, owner_id: int, value: int) -> void:
    if multiplayer.get_unique_id() != 1:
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
    _apply_gold(owner_id, value)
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
        _server_player_damage.rpc_id(1, owner_id, amount, source_position)

@rpc("any_peer", "call_remote", "reliable")
func _server_player_damage(owner_id: int, amount: int, source_position: Vector2) -> void:
    if multiplayer.get_unique_id() != 1:
        return
    _apply_player_damage(owner_id, amount, source_position)

func _apply_player_damage(owner_id: int, amount: int, source_position: Vector2) -> void:
    var target := find_player_by_owner(owner_id)
    if target == null or not target.has_method("receive_authority_player_damage"):
        return
    target.receive_authority_player_damage(amount, source_position)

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
        _server_gold.rpc_id(1, owner_id, amount)

@rpc("any_peer", "call_remote", "reliable")
func _server_gold(owner_id: int, amount: int) -> void:
    if multiplayer.get_unique_id() != 1:
        return
    _apply_gold(owner_id, amount)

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
        _server_heal.rpc_id(1, owner_id, amount)

@rpc("any_peer", "call_remote", "reliable")
func _server_heal(owner_id: int, amount: int) -> void:
    if multiplayer.get_unique_id() != 1:
        return
    _apply_heal(owner_id, amount)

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
        _server_shield.rpc_id(1, owner_id, amount)

@rpc("any_peer", "call_remote", "reliable")
func _server_shield(owner_id: int, amount: int) -> void:
    if multiplayer.get_unique_id() != 1:
        return
    _apply_shield(owner_id, amount)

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
        _server_enemy_slow.rpc_id(1, enemy_path, amount, duration)

@rpc("any_peer", "call_remote", "reliable")
func _server_enemy_slow(enemy_path: String, amount: float, duration: float) -> void:
    if multiplayer.get_unique_id() != 1:
        return
    _apply_enemy_slow(enemy_path, amount, duration)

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
        _server_item.rpc_id(1, owner_id, item)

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
        _server_item_pickup.rpc_id(1, pickup_id, owner_id, item)

@rpc("any_peer", "call_remote", "reliable")
func _server_item_pickup(pickup_id: int, owner_id: int, item: Dictionary) -> void:
    if multiplayer.get_unique_id() != 1:
        return
    _apply_item_pickup(pickup_id, owner_id, item)

func _apply_item_pickup(pickup_id: int, owner_id: int, item: Dictionary) -> void:
    var pickup := find_pickup_by_id(pickup_id)
    if pickup == null:
        return
    _apply_item(owner_id, item)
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
    if multiplayer.get_unique_id() != 1:
        return
    _apply_item(owner_id, item)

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
