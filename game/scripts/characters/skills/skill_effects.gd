extends RefCounted

const DEFAULT_DAMAGE := 80
const DEFAULT_RADIUS := 160.0
const DEFAULT_SHIELD_RATIO := 0.12
const DEFAULT_HEAL_RATIO := 0.08
const DEFAULT_TAUNT_SECONDS := 2.0
const DEFAULT_DOT_SECONDS := 3.0

static func owner_id(player: Node) -> int:
    if player == null:
        return 0
    return int(player.get("network_owner_id"))

static func facing(player: Node) -> int:
    if player == null:
        return 1
    return 1 if int(player.get("facing")) >= 0 else -1

static func cast_origin(player: Node) -> Vector2:
    if player == null:
        return Vector2.ZERO
    return player.global_position

static func enemies_in_radius(player: Node, radius: float) -> Array[Node]:
    var result: Array[Node] = []
    if player == null or not player.is_inside_tree():
        return result
    var origin := cast_origin(player)
    for enemy in player.get_tree().get_nodes_in_group("enemies"):
        if enemy == null or not is_instance_valid(enemy) or enemy == player:
            continue
        if enemy.global_position.distance_to(origin) <= radius:
            result.append(enemy)
    return result

static func enemies_in_cone(player: Node, radius: float, min_dot: float = 0.15) -> Array[Node]:
    var result: Array[Node] = []
    if player == null:
        return result
    var origin := cast_origin(player)
    var forward := Vector2(float(facing(player)), 0.0)
    for enemy in enemies_in_radius(player, radius):
        var offset: Vector2 = enemy.global_position - origin
        if offset.length_squared() <= 0.001:
            result.append(enemy)
            continue
        if offset.normalized().dot(forward) >= min_dot:
            result.append(enemy)
    return result

static func enemies_in_line(player: Node, length: float, width: float) -> Array[Node]:
    var result: Array[Node] = []
    if player == null:
        return result
    var origin := cast_origin(player)
    var direction := float(facing(player))
    for enemy in player.get_tree().get_nodes_in_group("enemies"):
        if enemy == null or not is_instance_valid(enemy):
            continue
        var offset: Vector2 = enemy.global_position - origin
        if offset.x * direction < 0.0:
            continue
        if absf(offset.x) <= length and absf(offset.y) <= width:
            result.append(enemy)
    return result

static func nearest_enemy(player: Node, radius: float) -> Node:
    var best: Node = null
    var best_distance := INF
    for enemy in enemies_in_radius(player, radius):
        var distance: float = enemy.global_position.distance_squared_to(cast_origin(player))
        if distance < best_distance:
            best_distance = distance
            best = enemy
    return best

static func damage_for(player: Node, ratio: float, base_damage: int = 0) -> int:
    if player == null:
        return 0
    var base := base_damage
    if base <= 0:
        base = int(player.get("attack_damage"))
    if base <= 0:
        base = DEFAULT_DAMAGE
    var multiplier := maxf(ratio, 0.0)
    if player.has_method("hex_skill_multiplier"):
        multiplier *= float(player.call("hex_skill_multiplier"))
    return maxi(int(round(float(base) * multiplier)), 1)

static func apply_damage(target: Node, amount: int, source_position: Vector2) -> void:
    if target == null or not is_instance_valid(target) or amount <= 0:
        return
    if not target.is_inside_tree():
        return
    BattleAuthority.request_enemy_damage(target, amount, source_position)

static func apply_damage_area(
    player: Node,
    center: Vector2,
    radius: float,
    amount: int,
    max_targets: int = 0
) -> int:
    var hits := 0
    for enemy in enemies_in_radius(player, radius):
        if enemy.global_position.distance_to(center) > radius:
            continue
        apply_damage(enemy, amount, center)
        hits += 1
        if max_targets > 0 and hits >= max_targets:
            break
    return hits

static func apply_damage_cone(
    player: Node,
    radius: float,
    amount: int,
    max_targets: int = 0
) -> int:
    var hits := 0
    for enemy in enemies_in_cone(player, radius):
        apply_damage(enemy, amount, cast_origin(player))
        hits += 1
        if max_targets > 0 and hits >= max_targets:
            break
    return hits

static func apply_damage_line(
    player: Node,
    length: float,
    width: float,
    amount: int,
    max_targets: int = 0
) -> int:
    var hits := 0
    for enemy in enemies_in_line(player, length, width):
        apply_damage(enemy, amount, cast_origin(player))
        hits += 1
        if max_targets > 0 and hits >= max_targets:
            break
    return hits

static func apply_damage_single(
    player: Node,
    target: Node,
    amount: int,
    source_position: Vector2 = Vector2.INF
) -> bool:
    if target == null or not is_instance_valid(target):
        return false
    var source := cast_origin(player) if source_position == Vector2.INF else source_position
    apply_damage(target, amount, source)
    return true

static func apply_dash(player: Node, distance: float, direction: int = 0) -> Vector2:
    if player == null or not is_instance_valid(player):
        return Vector2.ZERO
    var dir := direction if direction != 0 else facing(player)
    var start: Vector2 = player.global_position
    var destination: Vector2 = start + Vector2(float(dir) * maxf(distance, 0.0), 0.0)
    if player is Node2D:
        player.global_position = destination
    var controller := player.get_parent()
    if controller != null and controller.has_method("broadcast_player_position"):
        controller.broadcast_player_position(owner_id(player), destination)
    return start

static func apply_dash_damage(
    player: Node,
    distance: float,
    width: float,
    amount: int
) -> int:
    var hits := 0
    for enemy in enemies_in_line(player, distance, width):
        apply_damage(enemy, amount, cast_origin(player))
        hits += 1
    apply_dash(player, distance)
    return hits

static func apply_shield(player: Node, amount: int) -> void:
    if player == null or amount <= 0:
        return
    BattleAuthority.request_shield(owner_id(player), amount)

static func shield_amount(player: Node, ratio: float = DEFAULT_SHIELD_RATIO) -> int:
    if player == null:
        return 0
    return maxi(int(float(player.get("maximum_health")) * ratio), 1)

static func apply_heal(player: Node, amount: int) -> void:
    if player == null or amount <= 0:
        return
    BattleAuthority.request_heal(owner_id(player), amount)

static func heal_amount(player: Node, ratio: float = DEFAULT_HEAL_RATIO) -> int:
    if player == null:
        return 0
    return maxi(int(float(player.get("maximum_health")) * ratio), 1)

static func apply_taunt(player: Node, radius: float, duration: float = DEFAULT_TAUNT_SECONDS) -> int:
    if player == null:
        return 0
    var until_ms := Time.get_ticks_msec() + int(maxf(duration, 0.0) * 1000.0)
    var count := 0
    for enemy in enemies_in_radius(player, radius):
        if "target" in enemy:
            enemy.target = player
        enemy.set_meta("taunt_target", player)
        enemy.set_meta("taunt_until_msec", until_ms)
        count += 1
    return count

static func apply_dot(
    player: Node,
    target: Node,
    tick_damage: int,
    duration: float = DEFAULT_DOT_SECONDS,
    tick_interval: float = 1.0
) -> void:
    if target == null or not is_instance_valid(target) or tick_damage <= 0:
        return
    if not target.is_inside_tree():
        return
    var ticks := maxi(int(ceil(maxf(duration, 0.0) / maxf(tick_interval, 0.1))), 1)
    _run_dot(player, target, tick_damage, ticks, tick_interval)

static func _run_dot(
    player: Node,
    target: Node,
    tick_damage: int,
    ticks: int,
    tick_interval: float
) -> void:
    for _index in ticks:
        await player.get_tree().create_timer(tick_interval, true, false, true).timeout
        if target == null or not is_instance_valid(target) or not target.is_inside_tree():
            return
        apply_damage(target, tick_damage, cast_origin(player))

static func apply_dot_area(
    player: Node,
    center: Vector2,
    radius: float,
    tick_damage: int,
    duration: float = DEFAULT_DOT_SECONDS
) -> int:
    if player == null:
        return 0
    var count := 0
    for enemy in player.get_tree().get_nodes_in_group("enemies"):
        if enemy == null or not is_instance_valid(enemy):
            continue
        if enemy.global_position.distance_to(center) > radius:
            continue
        apply_dot(player, enemy, tick_damage, duration)
        count += 1
    return count

static func apply_slow(target: Node, amount: float, duration: float) -> void:
    if target == null or not is_instance_valid(target):
        return
    BattleAuthority.request_enemy_slow(target, clampf(amount, 0.0, 0.8), duration)

static func apply_armor_break(target: Node, ratio: float, duration: float) -> void:
    if target == null or not is_instance_valid(target):
        return
    var value := clampf(ratio, 0.0, 1.0)
    target.set_meta("armor_break_ratio", value)
    target.set_meta("armor_break_until_msec", Time.get_ticks_msec() + int(maxf(duration, 0.0) * 1000.0))

static func apply_knockback(target: Node, source_position: Vector2, strength: float) -> void:
    if target == null or not is_instance_valid(target):
        return
    if "velocity" in target:
        var direction := signf(target.global_position.x - source_position.x)
        if direction == 0.0:
            direction = 1.0
        target.velocity.x += direction * strength

static func apply_stun(target: Node, duration: float) -> void:
    if target == null or not is_instance_valid(target):
        return
    if "_stun_timer" in target:
        target._stun_timer = maxf(float(target._stun_timer), duration)
    else:
        target.set_meta("stun_until_msec", Time.get_ticks_msec() + int(maxf(duration, 0.0) * 1000.0))
