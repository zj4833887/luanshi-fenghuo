extends "res://game/scripts/enemy.gd"

## Siege engine. Immobile while firing, lobs boulders at the target's position
## for splash damage. Players have to keep moving; standing still means eating
## the whole blast.

const BOULDER_SCENE := preload("res://game/scenes/enemies/boulder.tscn")

@export var preferred_range: float = 360.0
@export var retreat_range: float = 260.0
@export var approach_range: float = 420.0
@export var splash_radius: float = 90.0

var _firing: bool = false
var _fire_timer: float = 0.0
var _fire_lead: float = 0.0

func _ready() -> void:
    attack_range = 520.0
    move_speed = 52.0
    maximum_health = 150
    attack_damage = 22
    attack_interval = 3.4
    coin_count = 3
    current_health = maximum_health
    if art_id == "":
        art_id = "spearman_blue"
    art_tint = Color(0.76, 0.6, 0.4, 1.0)
    super._ready()

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    if _stun_timer > 0.0:
        _stun_timer -= delta
        velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
        if not is_on_floor():
            velocity.y += gravity * delta
        move_and_slide()
        return

    if target == null or not is_instance_valid(target):
        target = _find_nearest_player()
        return

    var direction_x := target.global_position.x - global_position.x
    var distance := absf(direction_x)
    var moving := false

    if distance < retreat_range:
        var away := -signf(direction_x)
        if away == 0.0:
            away = -1.0
        velocity.x = away * move_speed
        moving = true
    elif distance > approach_range:
        velocity.x = signf(direction_x) * move_speed
        moving = true
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * 6.0 * delta)

    var target_depth := clampf(float(target.get("depth_offset")), -depth_limit, depth_limit)
    depth_offset = move_toward(depth_offset, target_depth, depth_speed * delta)
    if not is_on_floor():
        velocity.y += gravity * delta

    attack_timer -= delta
    var in_depth_range := absf(target_depth - depth_offset) <= depth_attack_tolerance
    if distance <= attack_range and in_depth_range and attack_timer <= 0.0:
        attack_timer = attack_interval
        _attack()

    if absf(direction_x) > 1.0:
        if sprite.has_method("set_facing"):
            sprite.set_facing(1 if direction_x > 0 else -1)
        else:
            sprite.flip_h = direction_x < 0
    if sprite.has_method("play_walk"):
        if moving:
            sprite.play_walk()
        else:
            sprite.play_idle()
    if sprite != null:
        sprite.position = _base_sprite_offset + Vector2(0.0, depth_offset * 0.5)
    z_index = int(depth_offset)
    move_and_slide()
    _sync_network_position()

func _attack() -> void:
    if not is_instance_valid(target):
        return
    var boulder := BOULDER_SCENE.instantiate()
    boulder.damage = attack_damage
    boulder.splash_radius = splash_radius
    # 提前量：朝目标当前速度方向略微预判，玩家不能原地站桩
    var lead := target.global_position
    if "velocity" in target:
        lead += target.velocity * 0.45
    boulder.target_point = lead + Vector2(0.0, -6.0)
    get_parent().add_child(boulder)
    boulder.global_position = global_position + Vector2(0.0, -30.0)
    AudioDirector.play_varied("magic_cast", -7.0)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_spawn_boulder_remote", [
            boulder.global_position, boulder.target_point, boulder.damage, boulder.splash_radius
        ])

@rpc("authority", "call_remote", "reliable")
func _spawn_boulder_remote(
    spawn_position: Vector2,
    target_point_value: Vector2,
    damage_value: int,
    splash_radius_value: float
) -> void:
    var boulder := BOULDER_SCENE.instantiate()
    boulder.damage = damage_value
    boulder.splash_radius = splash_radius_value
    boulder.target_point = target_point_value
    boulder.is_visual_only = true
    get_parent().add_child(boulder)
    boulder.global_position = spawn_position
