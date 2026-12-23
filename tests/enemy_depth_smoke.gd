extends Node

## Guards the enemy half of the 2.5D lane: enemies are born spread across the
## depth band, converge on the player's lane, stay inside the depth limit, keep
## a little separation from each other, and cannot hit a target standing far
## outside their lane. Also pins the harder chapter/tier scaling.

const ENEMY_SCENE := preload("res://game/scenes/enemies/enemy.tscn")

const DISTRIBUTION_SAMPLES := 16
const CONVERGE_FRAMES := 140

var _total := 0
var _failed := 0
var _host: Node2D
var _player: Node2D

class DummyPlayer:
    extends Node2D

    var depth_offset: float = 0.0
    var current_health: int = 1000
    var damage_taken: int = 0

    func take_damage(amount: int, _source_position: Vector2 = Vector2.ZERO) -> void:
        damage_taken += amount
        current_health = maxi(current_health - amount, 0)

func _ready() -> void:
    await get_tree().process_frame
    BattleAuthority.setup_host()
    _host = Node2D.new()
    add_child(_host)

    _check_defaults()
    await _check_spawn_spread()
    await _check_converges_to_target_lane()
    await _check_depth_limit()
    _check_visual_scale()
    _check_attack_depth_gate()
    await _check_neighbour_separation()
    _check_difficulty_scaling()
    _check_chapter_scaling()

    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_defaults() -> void:
    var enemy: Node2D = ENEMY_SCENE.instantiate()
    _check("depth_limit_matches_player_band", float(enemy.get("depth_limit")) >= 200.0)
    _check("depth_speed_is_assertive", float(enemy.get("depth_speed")) >= 180.0)
    _check("depth_tolerance_reaches_lane", float(enemy.get("depth_attack_tolerance")) >= 60.0)
    _check("spawn_spread_wide", float(enemy.get("depth_spawn_spread")) >= 120.0)
    enemy.free()

func _check_spawn_spread() -> void:
    var depths: Array[float] = []
    var enemies: Array[Node2D] = []
    for _i in DISTRIBUTION_SAMPLES:
        var enemy: Node2D = ENEMY_SCENE.instantiate()
        enemy.set("gravity", 0.0)
        enemy.set("move_speed", 0.0)
        _host.add_child(enemy)
        enemy.global_position = Vector2(200.0 + float(_i) * 8.0, 500.0)
        enemies.append(enemy)
        depths.append(float(enemy.get("depth_offset")))

    var lowest := INF
    var highest := -INF
    var outside := 0
    var limit := float(enemies[0].get("depth_limit"))
    for depth in depths:
        lowest = minf(lowest, depth)
        highest = maxf(highest, depth)
        if absf(depth) > limit + 0.01:
            outside += 1
    _check("spawn_depths_inside_limit", outside == 0)
    _check("spawn_depths_are_spread", highest - lowest >= 60.0)
    print("DEPTH_SPREAD min=%.1f max=%.1f" % [lowest, highest])

    for enemy in enemies:
        enemy.queue_free()
    await _step(2)

func _check_converges_to_target_lane() -> void:
    _player = DummyPlayer.new()
    _player.add_to_group("players")
    _host.add_child(_player)
    _player.global_position = Vector2(0.0, 500.0)
    _player.depth_offset = 120.0

    var enemy := _make_enemy(Vector2(260.0, 500.0))
    enemy.target = _player
    await _step(CONVERGE_FRAMES)
    _check("converges_to_target_lane", absf(float(enemy.get("depth_offset")) - 120.0) <= 8.0)
    _check("converge_within_limit", absf(float(enemy.get("depth_offset"))) <= float(enemy.get("depth_limit")) + 0.01)
    enemy.queue_free()
    await _step(2)

func _check_depth_limit() -> void:
    _player.depth_offset = 1000.0
    var enemy := _make_enemy(Vector2(260.0, 500.0))
    enemy.target = _player
    await _step(CONVERGE_FRAMES)
    var limit := float(enemy.get("depth_limit"))
    _check("depth_never_exceeds_limit", absf(float(enemy.get("depth_offset"))) <= limit + 0.01)
    _check("depth_reaches_limit", absf(float(enemy.get("depth_offset")) - limit) <= 4.0)
    enemy.queue_free()
    await _step(2)
    _player.depth_offset = 0.0

func _check_visual_scale() -> void:
    var enemy := _make_enemy(Vector2(260.0, 500.0))
    enemy.target = _player
    enemy.set("depth_offset", 100.0)
    enemy.call("_apply_depth_visual")
    var sprite: Sprite2D = enemy.get_node("Sprite2D")
    var base_offset: Vector2 = enemy.get("_base_sprite_offset")
    _check("sprite_uses_shared_depth_scale", absf(sprite.position.y - base_offset.y - 90.0) <= 0.5)
    _check("z_index_follows_depth", int(enemy.z_index) == 100)
    enemy.queue_free()
    await _step(2)

func _check_attack_depth_gate() -> void:
    var enemy := _make_enemy(Vector2(0.0, 500.0))
    enemy.target = _player
    _player.damage_taken = 0
    enemy.set("depth_offset", -120.0)
    _player.depth_offset = 120.0
    enemy.call("_attack")
    _check("too_far_in_depth_cannot_hit", int(_player.get("damage_taken")) == 0)

    enemy.set("depth_offset", 100.0)
    _player.depth_offset = 120.0
    enemy.call("_attack")
    _check("aligned_depth_can_hit", int(_player.get("damage_taken")) > 0)
    enemy.queue_free()
    await _step(2)

func _check_neighbour_separation() -> void:
    _player.depth_offset = 0.0
    var first := _make_enemy(Vector2(300.0, 500.0))
    var second := _make_enemy(Vector2(338.0, 500.0))
    first.target = _player
    second.target = _player
    await _step(110)
    var gap := absf(float(first.get("depth_offset")) - float(second.get("depth_offset")))
    _check("neighbours_do_not_stack", gap >= 24.0)
    print("NEIGHBOUR_DEPTH_GAP=%.1f" % gap)
    first.queue_free()
    second.queue_free()
    await _step(2)

func _check_difficulty_scaling() -> void:
    var base := _make_enemy(Vector2(260.0, 500.0))
    var base_health := int(base.get("maximum_health"))
    var base_damage := int(base.get("attack_damage"))
    var base_interval := float(base.get("attack_interval"))
    base.call("apply_difficulty_tier", 4)
    _check("tier_raises_health", int(base.get("maximum_health")) > base_health)
    _check("tier_raises_damage", int(base.get("attack_damage")) > base_damage)
    _check("tier_speeds_attacks", float(base.get("attack_interval")) < base_interval)
    base.queue_free()

    # Spawner path: tier applied before add_child must survive _ready.
    var pending: Node2D = ENEMY_SCENE.instantiate()
    pending.set("gravity", 0.0)
    pending.set("move_speed", 0.0)
    pending.call("apply_difficulty_tier", 3)
    _host.add_child(pending)
    pending.global_position = Vector2(260.0, 500.0)
    _check("pre_ready_tier_is_kept", int(pending.get("maximum_health")) > base_health)
    pending.queue_free()
    await _step(2)

    var cycle := _make_enemy(Vector2(260.0, 500.0))
    var cycle_health := int(cycle.get("maximum_health"))
    cycle.call("apply_cycle_scale", 2)
    _check("cycle_raises_health", int(cycle.get("maximum_health")) > cycle_health)
    _check("cycle_speeds_attacks", float(cycle.get("attack_interval")) < 1.5)
    cycle.queue_free()
    await _step(2)

func _check_chapter_scaling() -> void:
    GameState.selected_chapter = "chapter3"
    var scaled := _make_enemy(Vector2(260.0, 500.0))
    _check("chapter3_raises_health", int(scaled.get("maximum_health")) > 80)
    _check("chapter3_raises_damage", int(scaled.get("attack_damage")) > 10)
    scaled.queue_free()
    await _step(2)
    GameState.selected_chapter = "chapter1"

func _make_enemy(position_value: Vector2) -> Node2D:
    var enemy: Node2D = ENEMY_SCENE.instantiate()
    enemy.set("gravity", 0.0)
    enemy.set("move_speed", 0.0)
    _host.add_child(enemy)
    enemy.global_position = position_value
    return enemy

func _step(frames: int) -> void:
    for _i in frames:
        await get_tree().physics_frame

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
