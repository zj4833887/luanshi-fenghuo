extends Node2D

## Lightweight allied soldier summoned by the "召唤援军" hex. The host owns its
## AI and damage; clients only draw it. It follows its summoner and chips the
## nearest enemy for a share of the summoner's attack power.

const FOLLOW_DISTANCE := 90.0
const CHASE_RADIUS := 460.0
const ATTACK_RANGE := 110.0
const MOVE_SPEED := 280.0
const ATTACK_INTERVAL := 0.9

var owner_id: int = 0
var lifetime: float = 15.0
var attack_damage: int = 10
var _owner_player: Node = null
var _attack_timer: float = 0.35
var _bob: float = 0.0
var _target: Node = null

func setup(player_node: Node, owner_owner_id: int, life: float, damage: int) -> void:
    _owner_player = player_node
    owner_id = owner_owner_id
    lifetime = maxf(life, 0.5)
    attack_damage = maxi(damage, 1)
    z_index = 4

func _ready() -> void:
    queue_redraw()

func _physics_process(delta: float) -> void:
    lifetime -= delta
    _bob += delta * 6.0
    if lifetime <= 0.0:
        queue_free()
        return
    if not BattleAuthority.is_authority:
        return
    if _owner_player == null or not is_instance_valid(_owner_player):
        queue_free()
        return
    if _target == null or not is_instance_valid(_target) or int(_target.get("current_health")) <= 0:
        _target = _find_enemy()
    var goal: Vector2 = _owner_player.global_position + Vector2(-70.0 if owner_id % 2 == 0 else 70.0, 0.0)
    if _target != null and is_instance_valid(_target):
        var distance := global_position.distance_to(_target.global_position)
        if distance > ATTACK_RANGE:
            goal = _target.global_position + Vector2(-ATTACK_RANGE * 0.7, 0.0)
        _attack_timer -= delta
        if distance <= ATTACK_RANGE and _attack_timer <= 0.0:
            _attack_timer = ATTACK_INTERVAL
            BattleAuthority.request_enemy_damage(_target, attack_damage, global_position)
    else:
        _attack_timer = minf(_attack_timer, 0.35)
    var offset: Vector2 = goal - global_position
    if offset.length() > 8.0:
        global_position += offset.normalized() * minf(MOVE_SPEED * delta, offset.length())
    queue_redraw()

func _find_enemy() -> Node:
    var best: Node = null
    var best_distance := CHASE_RADIUS
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if enemy == null or not is_instance_valid(enemy):
            continue
        if int(enemy.get("current_health")) <= 0:
            continue
        var distance := global_position.distance_to(enemy.global_position)
        if distance < best_distance:
            best_distance = distance
            best = enemy
    return best

func _draw() -> void:
    var bob := sin(_bob) * 2.0
    # A simple ink-and-vermilion soldier: banner pole, pennant and body.
    draw_line(Vector2(0, -66 + bob), Vector2(0, 6), Color(0.16, 0.13, 0.11, 0.9), 3.0)
    draw_colored_polygon(
        PackedVector2Array([
            Vector2(0, -64 + bob), Vector2(24, -56 + bob), Vector2(0, -46 + bob)
        ]),
        Color(0.75, 0.22, 0.16, 0.95)
    )
    draw_circle(Vector2(0, -22 + bob), 9.0, Color(0.86, 0.82, 0.72, 0.95))
    draw_rect(Rect2(-9, -14 + bob, 18, 22), Color(0.30, 0.32, 0.30, 0.95), true)
    draw_line(Vector2(9, -8 + bob), Vector2(24, -24 + bob), Color(0.85, 0.80, 0.68, 0.95), 3.0)
    var fade := clampf(lifetime / 2.0, 0.0, 1.0)
    draw_arc(Vector2(0, -4), 15.0, 0.0, TAU, 16, Color(0.85, 0.65, 0.25, 0.55 * fade), 2.0)
