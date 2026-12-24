extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal died

@export var move_speed: float = 120.0
@export var maximum_health: int = 80
@export var attack_damage: int = 10
@export var attack_interval: float = 1.5
@export var attack_range: float = 60.0
@export var coin_count: int = 1
@export var depth_speed: float = 200.0
@export var depth_limit: float = 220.0
@export var depth_attack_tolerance: float = 70.0
## Half-width of the random depth band an enemy is born in. Without it every
## wave enters the room on one flat line and reads as a 2D shooting gallery.
@export var depth_spawn_spread: float = 180.0
## Melee wind-up before the hit lands. Without it a grunt deals damage on the
## same frame it decides to attack, so the player has nothing to read and
## nothing to dodge. Ranged subclasses that fire projectiles keep this at 0.
@export var attack_windup: float = 0.26

## Must match player.gd's DEPTH_Y_SCALE so enemies and players share one
## perspective. The exact value is re-read from the current target when it
## exposes the constant, so this is only the fallback for plain test dummies.
const DEPTH_Y_SCALE := 0.9
## Light lane separation: enemies whose X is closer than this push their
## depth apart instead of stacking on the player's exact line.
const DEPTH_SEPARATION_X := 52.0
const DEPTH_SEPARATION_GAP := 38.0
## Enemies stop short of the target instead of walking into its body, and keep
## this much space from each other on the X axis, so a wave surrounds the hero
## instead of merging into one sprite pile.
const STANDOFF_RATIO := 0.78
const X_SEPARATION_GAP := 44.0
const X_SEPARATION_RANGE := 70.0
const CHAPTER_SCALING_START := 3
## A wave should feel like it is boxing the hero in, not like every grunt is
## entitled to swing at once. Two committed attackers keeps the fight readable;
## everyone else circles at a wider radius and takes a flank lane.
const MAX_SIMULTANEOUS_ATTACKERS := 2
## Brief recovery after a committed swing: the window where a well-timed roll
## or heavy strike is rewarded instead of being immediately traded into.
var recovery_time: float = 0.34
var _recovery_left: float = 0.0
const FLANK_HOLD_BASE := 46.0
const FLANK_DEPTH_BIAS := 74.0
const FLANK_RETRY_MIN := 0.75
const FLANK_RETRY_MAX := 1.35

const LevelWaves := preload("res://game/scripts/campaign/level_waves.gd")

var current_health: int
var attack_timer: float = 0.0
var target: Node2D
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var network_enemy_id: int = 0
var _last_hit_attacker: Node = null
var _stun_timer: float = 0.0
var _base_modulate: Color = Color(1, 1, 1, 1)
var _flash_tween: Tween = null
var _recoil_tween: Tween = null
var depth_offset: float = 0.0
var _base_sprite_offset: Vector2 = Vector2.ZERO
var _visual_depth_scale: float = DEPTH_Y_SCALE
var _depth_scale_source_id: int = 0
var _summon_timer: float = 6.0
var facing: int = 1
var _pending_difficulty_tier: int = 0
var _pending_cycle: int = 0
var _depth_shadow: Polygon2D = null
var _attack_windup_left: float = 0.0
var _attack_windup_total: float = 0.0
## "混乱之策" hex: while this timestamp is in the future the unit ignores
## heroes and attacks the nearest fellow enemy instead. Host-side only.
var confusion_until_msec: int = 0
## Stable per-instance flank profile. Hash-based rather than random so an enemy
## does not jitter between left and right every time it loses the attack slot.
var _flank_side: int = 1
var _flank_depth_bias: float = 0.0
var _hold_flank_timer: float = 0.0

## Elite affix state. `shield_points` is a real second health pool that absorbs
## damage before `current_health`, so a "shielded" elite reads as armoured
## instead of merely having a longer bar. `_frenzy_threshold` is the health
## ratio at which a "frenzied" elite flips into its faster, shorter-interval
## attack pattern.
var shield_points: int = 0
var shield_maximum: int = 0
var _shield_ratio: float = 0.0
var _frenzy_threshold: float = 0.0
var _frenzy_active: bool = false
var _frenzy_base_speed: float = 0.0
var _frenzy_base_interval: float = 0.0
var _shield_flash: float = 0.0

const DEATH_EFFECT_SCENE := preload("res://game/scenes/vfx/death_effect.tscn")
const COIN_SCENE := preload("res://game/scenes/objects/coin.tscn")

## Elite affix colour layers. Applied as a tint on top of the actor art so an
## elite stays readable even when the placeholder Polygon2D is hidden.
const AFFIX_TINTS := {
    "shielded": Color(0.58, 0.76, 1.0),
    "frenzied": Color(1.0, 0.48, 0.42),
    "summoner": Color(0.84, 0.6, 1.0),
    "fire_arrows": Color(1.0, 0.7, 0.38),
}
const AFFIX_TINT_BLEND := 0.45

## v10 elite art: any affixed elite swaps to the dedicated elite_general set
## and overlays the matching 256x420 affix layer as a child of the sprite so
## flips, scaling and foot baseline stay locked to the base art.
const ELITE_ART_ID := "elite_general"
const ELITE_ART_DIR := "res://assets/actors/elite_general/"
const AFFIX_OVERLAYS := {
    "shielded": "affix_shield.png",
    "frenzied": "affix_berserk.png",
    "summoner": "affix_summon.png",
    "fire_arrows": "affix_fire_arrow.png",
}

@onready var sprite: Sprite2D = $Sprite2D
@onready var visual: Polygon2D = get_node_or_null("Visual")

@export var art_id: String = ""
## Multiplies into the actor art so variants that share one source sheet (for
## example the shieldman, which reuses the blue infantry frames) still read as
## a different unit at a glance.
@export var art_tint: Color = Color(1, 1, 1, 1)

var _affix_overlay: Sprite2D = null

func _ready() -> void:
    _roll_flank_profile()
    _apply_enemy_art()
    _build_depth_shadow()
    if sprite != null:
        _base_sprite_offset = sprite.position
    if sprite != null:
        _base_modulate = sprite.modulate
    var pending_tier := _pending_difficulty_tier
    var pending_cycle := _pending_cycle
    _pending_difficulty_tier = 0
    _pending_cycle = 0
    # Clients receive already-scaled stats from the host, so scaling again on
    # the remote copy would silently desync health bars.
    if BattleAuthority.is_authority:
        apply_chapter_scale(_resolve_chapter_index())
    if pending_tier > 0:
        _apply_difficulty_scaling(pending_tier)
    if pending_cycle > 0:
        _apply_cycle_scaling(pending_cycle)
    current_health = maximum_health
    # Affixes are applied before the node enters the tree, so the shield and
    # the frenzy baseline have to be re-derived from the final scaled stats.
    if _shield_ratio > 0.0:
        shield_maximum = maxi(int(round(float(maximum_health) * _shield_ratio)), 1)
        shield_points = shield_maximum
    if _frenzy_threshold > 0.0:
        _frenzy_base_speed = move_speed
        _frenzy_base_interval = attack_interval
    if depth_spawn_spread > 0.0:
        depth_offset = randf_range(-depth_spawn_spread, depth_spawn_spread)
    if Progression != null:
        Progression.discover_enemy(str(get_meta("enemy_id", scene_file_path.get_file().get_basename())))
    refresh_affix_visual()

func _roll_flank_profile() -> void:
    var identity := int(get_instance_id())
    _flank_side = -1 if (identity & 1) == 0 else 1
    _flank_depth_bias = float((identity >> 1) % 3 - 1)

## Every actor needs a contact shadow, otherwise the sprite floats above the
## painted ground and the whole scene reads as pasted-together layers.
func _build_depth_shadow() -> void:
    if _depth_shadow != null:
        return
    _depth_shadow = Polygon2D.new()
    _depth_shadow.name = "DepthShadow"
    _depth_shadow.color = Color(0.04, 0.03, 0.025, 0.34)
    var points := PackedVector2Array()
    for step in 16:
        var angle := TAU * float(step) / 16.0
        points.append(Vector2(cos(angle) * 26.0, sin(angle) * 7.5))
    _depth_shadow.polygon = points
    _depth_shadow.position = Vector2(0.0, 40.0)
    _depth_shadow.z_index = -2
    add_child(_depth_shadow)

func _apply_enemy_art() -> void:
    if sprite == null or not sprite.has_method("set_actor_id"):
        return
    var art := _desired_art_id()
    if art == "":
        return
    sprite.display_height = 168.0
    sprite.set_actor_id(art)
    if sprite.has_method("has_art") and sprite.has_art():
        if visual != null:
            visual.visible = false
        sprite.modulate = art_tint

func _desired_art_id() -> String:
    var affix_id := str(get_meta("affix_id", ""))
    if AFFIX_OVERLAYS.has(affix_id) and ResourceLoader.exists(ELITE_ART_DIR + "idle_strip.png"):
        return ELITE_ART_ID
    var art := art_id
    if art == "":
        art = str(get_meta("art_id", ""))
    return art

func _draw() -> void:
    _draw_affix_marker()
    _draw_shield_bar()
    _draw_recovery_window()
    _draw_attack_windup()
    if current_health <= 0 or current_health >= maximum_health:
        return
    var health_ratio := float(current_health) / float(maximum_health)
    draw_rect(Rect2(-20, -58, 40, 6), Color(0.0, 0.0, 0.0, 0.5))
    draw_rect(Rect2(-20, -58, 40.0 * health_ratio, 6), Color(0.753, 0.224, 0.224))

## A shielded elite carries a real second pool, so it needs its own bar above
## the health bar. Without this the player cannot tell a shield absorbing hits
## from a hit that simply failed to register.
func _draw_shield_bar() -> void:
    if shield_maximum <= 0 or shield_points <= 0:
        return
    var ratio := clampf(float(shield_points) / float(shield_maximum), 0.0, 1.0)
    draw_rect(Rect2(-20, -68, 40, 5), Color(0.0, 0.0, 0.0, 0.55))
    draw_rect(Rect2(-20, -68, 40.0 * ratio, 5), Color(0.42, 0.72, 1.0, 0.95))
    if _shield_flash > 0.0:
        var flash := clampf(_shield_flash / 0.35, 0.0, 1.0)
        draw_arc(
            Vector2(0.0, -24.0), 34.0, PI, TAU, 20,
            Color(0.55, 0.82, 1.0, 0.55 * flash), 3.0
        )

## Ground line in front of the unit that fills up during the wind-up. It sits at
## foot level so it reads as weapon reach, not as a floating UI bar.
func _draw_attack_windup() -> void:
    if _attack_windup_left <= 0.0 or _attack_windup_total <= 0.0:
        return
    var progress := clampf(1.0 - _attack_windup_left / _attack_windup_total, 0.0, 1.0)
    var direction := 1.0 if facing >= 0 else -1.0
    var reach := attack_range * (0.45 + 0.55 * progress)
    var start := Vector2(direction * 10.0, 36.0)
    var tip := Vector2(direction * reach, 36.0)
    draw_line(start, tip, Color(0.03, 0.02, 0.02, 0.55), 10.0)
    var warn := Color(1.0, 0.30, 0.18, 0.32 + 0.45 * progress)
    draw_line(start, tip, warn, 4.0)
    draw_circle(tip, 4.5 + 2.0 * progress, warn)

## Short pale arc under the enemy while it is open after a swing.
func _draw_recovery_window() -> void:
    if _recovery_left <= 0.0 or recovery_time <= 0.0:
        return
    var progress := clampf(_recovery_left / recovery_time, 0.0, 1.0)
    var direction := 1.0 if facing >= 0 else -1.0
    var start := Vector2(direction * 12.0, 42.0)
    var tip := Vector2(direction * (attack_range * 0.7), 42.0)
    draw_line(start, tip, Color(0.02, 0.02, 0.02, 0.36 * progress), 8.0)
    draw_line(start, tip, Color(1.0, 0.85, 0.42, 0.65 * progress), 3.0)

## Small diamond over the head so an elite is identifiable even before it takes
## a hit and the tint alone is not enough in a crowded wave.
func _draw_affix_marker() -> void:
    var affix_id := str(get_meta("affix_id", ""))
    if not AFFIX_TINTS.has(affix_id):
        return
    var marker_color: Color = AFFIX_TINTS[affix_id]
    # Sits above the shield bar (-68..-63) so an elite's shield never slices
    # through its own affix diamond.
    var center := Vector2(0.0, -82.0)
    draw_colored_polygon(
        PackedVector2Array([
            center + Vector2(0.0, -8.0),
            center + Vector2(8.0, 0.0),
            center + Vector2(0.0, 8.0),
            center + Vector2(-8.0, 0.0),
        ]),
        Color(0.05, 0.04, 0.07, 0.78)
    )
    draw_colored_polygon(
        PackedVector2Array([
            center + Vector2(0.0, -5.5),
            center + Vector2(5.5, 0.0),
            center + Vector2(0.0, 5.5),
            center + Vector2(-5.5, 0.0),
        ]),
        marker_color
    )

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    _tick_affix_state(delta)
    if _recovery_left > 0.0:
        _recovery_left = maxf(_recovery_left - delta, 0.0)
        velocity.x = move_toward(velocity.x, 0.0, 1300.0 * delta)
        if not is_on_floor():
            velocity.y += gravity * delta
        move_and_slide()
        _sync_network_position()
        queue_redraw()
        return
    if _stun_timer > 0.0:
        _stun_timer -= delta
        velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
        if not is_on_floor():
            velocity.y += gravity * delta
        move_and_slide()
        return
    _tick_summoner(delta)

    if _attack_windup_left > 0.0:
        _tick_attack_windup(delta)
        return

    _hold_flank_timer = maxf(_hold_flank_timer - delta, 0.0)

    var target_lost := target == null or not is_instance_valid(target)
    if not target_lost and target.is_in_group("enemies"):
        if int(target.get("current_health")) <= 0 or not is_confused():
            target_lost = true
    if target_lost:
        target = _find_nearest_player()
        return

    var direction_x := target.global_position.x - global_position.x
    var standoff := maxf(attack_range * STANDOFF_RATIO, 24.0)
    var approach_side := signf(global_position.x - target.global_position.x)
    if absf(approach_side) < 0.5:
        approach_side = float(_flank_side)
    var holding_flank := _hold_flank_timer > 0.0
    var flank_side := float(_flank_side) if holding_flank else approach_side
    var hold_bonus := 0.0
    if holding_flank:
        hold_bonus = FLANK_HOLD_BASE + float(_nearby_attacker_count()) * 7.0 \
            + float(_current_aggression_tier() - 1) * 4.0
    var desired_x := target.global_position.x + flank_side * (standoff + hold_bonus)
    desired_x = _x_with_separation(desired_x)
    var x_gap := desired_x - global_position.x
    if absf(x_gap) > 6.0:
        velocity.x = signf(x_gap) * move_speed
    else:
        # Already at the ring: hold the line instead of shoving into the hero.
        velocity.x = move_toward(velocity.x, 0.0, 1600.0 * delta)
    var lane_bias := _flank_depth_bias * FLANK_DEPTH_BIAS if holding_flank else 0.0
    _update_depth_toward(target, delta, lane_bias)
    if not is_on_floor():
        velocity.y += gravity * delta

    attack_timer -= delta
    var in_depth_range := _is_depth_aligned(target)
    if absf(direction_x) <= attack_range and in_depth_range and attack_timer <= 0.0:
        if _has_attack_slot():
            attack_timer = maxf(attack_interval * _aggression_interval_scale(), 0.45)
            _hold_flank_timer = 0.0
            _begin_attack_windup()
        else:
            # No slot: peel off to a wider flank instead of standing shoulder to
            # shoulder with the two attackers and swinging through their bodies.
            _hold_flank_timer = maxf(
                _hold_flank_timer, randf_range(FLANK_RETRY_MIN, FLANK_RETRY_MAX)
            )
            attack_timer = randf_range(0.18, 0.32)

    if absf(direction_x) > attack_range * 0.5:
        facing = 1 if direction_x > 0 else -1
        if sprite.has_method("set_facing"):
            sprite.set_facing(facing)
        else:
            sprite.flip_h = direction_x < 0
    if sprite.has_method("play_walk"):
        if absf(x_gap) > 10.0:
            sprite.play_walk()
        else:
            sprite.play_idle()
    move_and_slide()
    _sync_network_position()

## Pushes the intended standing spot sideways when a sibling already occupies
## it, so four enemies fan out around the player instead of sharing one pixel.
## Neighbour cache. Both separation passes used to call
## get_nodes_in_group("enemies") on every physics frame, per enemy -- 28 enemies
## meant 28 array allocations and 28x28 distance checks per frame. The list is
## rebuilt at most once per frame and shared by every enemy.
static var _neighbour_frame: int = -1
static var _neighbour_list: Array = []

static func _neighbours() -> Array:
    var frame := Engine.get_physics_frames()
    if frame != _neighbour_frame:
        _neighbour_frame = frame
        var tree := Engine.get_main_loop() as SceneTree
        _neighbour_list = tree.get_nodes_in_group("enemies") if tree != null else []
    return _neighbour_list

func _x_with_separation(desired_x: float) -> float:
    var my_x := global_position.x
    var result := desired_x
    for other in _neighbours():
        if other == self or not is_instance_valid(other):
            continue
        if other.get("depth_offset") == null:
            continue
        var other_depth := float(other.get("depth_offset"))
        if absf(other_depth - depth_offset) > DEPTH_SEPARATION_GAP * 1.5:
            continue
        var other_x := float(other.global_position.x)
        if absf(other_x - result) > X_SEPARATION_GAP:
            continue
        if absf(other_x - my_x) > X_SEPARATION_RANGE:
            continue
        var push := X_SEPARATION_GAP if result >= other_x else -X_SEPARATION_GAP
        result = other_x + push
    return result

func _current_aggression_tier() -> int:
    if GameState != null:
        return clampi(int(GameState.selected_difficulty), 1, 5)
    return 2

## Difficulty changes pressure, not the stat sheet: higher tiers retry the
## attack slot sooner and close the ring a little tighter.
func _aggression_interval_scale() -> float:
    var steps := float(_current_aggression_tier() - 1)
    return clampf(1.0 - 0.06 * steps, 0.72, 1.0)

func _effective_windup() -> float:
    var tier_ratio := clampf(float(_current_aggression_tier() - 1) / 4.0, 0.0, 1.0)
    return clampf(attack_windup * lerpf(1.18, 0.88, tier_ratio), 0.18, 0.6)

## How many enemies are currently committed to a swing against the same target.
## Attackers already in wind-up are the only ones that count; waiting grunts can
## still move and take flank lanes.
func _active_attacker_count() -> int:
    var count := 0
    # This runs only when the attack timer is ready, so the extra group query is
    # cheap. Using the live list (instead of the once-per-frame movement cache)
    # guarantees a newly spawned grunt still sees its neighbours on frame one.
    var tree := get_tree()
    var candidates: Array = tree.get_nodes_in_group("enemies") if tree != null else _neighbours()
    for other in candidates:
        if other == self or not is_instance_valid(other):
            continue
        if other.is_queued_for_deletion():
            continue
        var other_health = other.get("current_health")
        if other_health != null and int(other_health) <= 0:
            continue
        if other.get("target") != target:
            continue
        var windup = other.get("_attack_windup_left")
        if windup != null and float(windup) > 0.0:
            count += 1
    return count

func _has_attack_slot() -> bool:
    return _active_attacker_count() < MAX_SIMULTANEOUS_ATTACKERS

func _nearby_attacker_count() -> int:
    var count := 1
    for other in _neighbours():
        if other == self or not is_instance_valid(other):
            continue
        if other.is_queued_for_deletion():
            continue
        if other.get("target") != target:
            continue
        if global_position.distance_squared_to(other.global_position) > 520.0 * 520.0:
            continue
        count += 1
    return count

func is_holding_flank() -> bool:
    return _hold_flank_timer > 0.0

## Shared depth steering: converge on the target lane, stay a little apart from
## neighbours sharing the same X, then write the visual offset once.
func _update_depth_toward(target_node: Node, delta: float, lane_bias: float = 0.0) -> void:
    _sync_visual_depth_scale(target_node)
    var raw_target := clampf(
        float(target_node.get("depth_offset")) + lane_bias, -depth_limit, depth_limit
    )
    var desired := _depth_with_separation(raw_target)
    depth_offset = move_toward(depth_offset, desired, depth_speed * delta)
    depth_offset = clampf(depth_offset, -depth_limit, depth_limit)
    _apply_depth_visual()

func _depth_with_separation(raw_target: float) -> float:
    var desired := raw_target
    var my_x := global_position.x
    for other in _neighbours():
        if other == self or not is_instance_valid(other):
            continue
        if absf(float(other.global_position.x) - my_x) > DEPTH_SEPARATION_X:
            continue
        var other_depth := float(other.get("depth_offset"))
        var gap := desired - other_depth
        if absf(gap) >= DEPTH_SEPARATION_GAP:
            continue
        var push_direction := signf(gap)
        if absf(gap) < 0.01:
            push_direction = 1.0 if get_instance_id() > other.get_instance_id() else -1.0
        desired = other_depth + push_direction * DEPTH_SEPARATION_GAP
    return clampf(desired, -depth_limit, depth_limit)

func _apply_depth_visual() -> void:
    if sprite != null:
        if sprite.has_method("set_depth_scale"):
            var ratio := absf(depth_offset) / maxf(depth_limit, 1.0)
            sprite.call("set_depth_scale", 1.0 - ratio * 0.10)
        if sprite.has_method("set_depth_shade"):
            sprite.call("set_depth_shade", depth_offset / maxf(depth_limit, 1.0))
        sprite.position = _base_sprite_offset + Vector2(0.0, depth_offset * _visual_depth_scale)
    z_index = int(depth_offset)

## Player and enemy must shift their sprites by the same pixels per depth unit.
## Reading the constant off the current target keeps the two lanes in sync while
## the player's scale is being tuned in parallel.
func _sync_visual_depth_scale(target_node: Node) -> void:
    if target_node == null or not is_instance_valid(target_node):
        return
    var source_id := target_node.get_instance_id()
    if source_id == _depth_scale_source_id:
        return
    _depth_scale_source_id = source_id
    var target_script: Script = target_node.get_script()
    if target_script == null:
        return
    var constants: Dictionary = target_script.get_script_constant_map()
    if constants.has("DEPTH_Y_SCALE"):
        _visual_depth_scale = float(constants["DEPTH_Y_SCALE"])

func _is_depth_aligned(target_node: Node, scale: float = 1.0) -> bool:
    var raw_depth = target_node.get("depth_offset")
    if raw_depth == null:
        return true
    return absf(float(raw_depth) - depth_offset) <= depth_attack_tolerance * scale

func _depth_gap_to(target_node: Node) -> float:
    var raw_depth = target_node.get("depth_offset")
    if raw_depth == null:
        return 0.0
    return absf(float(raw_depth) - depth_offset)

func take_damage(amount: int, source_position: Vector2 = global_position) -> void:
    var attacker := BattleAuthority.find_local_player()
    if attacker != null:
        _last_hit_attacker = attacker
    BattleAuthority.request_enemy_damage(self, amount, source_position)

func receive_authority_damage(amount: int, source_position: Vector2) -> void:
    if current_health <= 0:
        return
    if shield_points > 0 and amount > 0:
        var absorbed := mini(shield_points, amount)
        shield_points -= absorbed
        amount -= absorbed
        _shield_flash = 0.35
        AudioDirector.play_varied("shield_block", -6.0)
        queue_redraw()
        if shield_points <= 0:
            _break_shield()
        if amount <= 0:
            # Fully absorbed: still sell the block so the hit does not read as
            # a whiff, but never touch the health pool.
            var block_direction := signf(global_position.x - source_position.x)
            velocity.x += block_direction * 90.0
            _stun_timer = 0.08
            _attack_windup_left = 0.0
            if sprite != null:
                _play_hit_recoil(block_direction)
            _sync_health_to_clients()
            return
    current_health = maxi(current_health - amount, 0)
    health_changed.emit(current_health, maximum_health)
    queue_redraw()
    var knockback_direction := signf(global_position.x - source_position.x)
    velocity.x += knockback_direction * 220.0
    _stun_timer = 0.18
    # A hit interrupts a committed swing, otherwise trading blows feels unfair.
    var interrupted := _attack_windup_left > 0.0
    _attack_windup_left = 0.0
    if interrupted:
        # The cut swing also leaves the unit open: the stun alone is shorter
        # than the recovery window, so a roll-read counter has time to land.
        _recovery_left = maxf(_recovery_left, recovery_time)
        attack_timer = maxf(attack_timer, recovery_time + 0.08)
    queue_redraw()
    if sprite != null:
        if sprite.has_method("play_hit"):
            sprite.call("play_hit", 0.18)
        sprite.modulate = Color(1.8, 1.55, 1.35)
        if _flash_tween != null and _flash_tween.is_valid():
            _flash_tween.kill()
        _flash_tween = create_tween()
        _flash_tween.tween_property(sprite, "modulate", _base_modulate, 0.16)
        _play_hit_recoil(knockback_direction)
    _sync_health_to_clients()
    if current_health == 0:
        var death_effect := DEATH_EFFECT_SCENE.instantiate()
        get_parent().add_child(death_effect)
        death_effect.global_position = global_position
        VfxDirector.spawn_kill_smoke(get_parent(), global_position)
        AudioDirector.play_varied("enemy_die", -6.0)
        InputSetup.vibrate(0.3, 0.45, 0.1)
        if BattleAuthority.is_authority:
            if NetworkManager.is_network_active():
                _sync_death_to_clients()
            _spawn_death_rewards(global_position)
            var kill_event := {
                "target": self,
                "target_id": int(get_instance_id()),
                "position": global_position,
                "coin_count": coin_count
            }
            _emit_kill_event.call_deferred(kill_event)
            died.emit()
            _corpse_fade()

## A body that vanishes on the same frame as the hit is the single biggest
## "prototype" tell in a crowd fight. Freeze the corpse, tip it over and let it
## sink into the ink smoke instead of popping out of existence.
func _corpse_fade() -> void:
    set_physics_process(false)
    set_process(false)
    collision_layer = 0
    collision_mask = 0
    if _depth_shadow != null:
        var shadow_tween := create_tween()
        shadow_tween.tween_property(_depth_shadow, "modulate:a", 0.0, 0.45)
    var body: CanvasItem = sprite if sprite != null else visual
    if body == null:
        queue_free()
        return
    var fall_direction := -1.0 if facing >= 0 else 1.0
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(body, "rotation", fall_direction * 1.35, 0.30).set_ease(Tween.EASE_OUT)
    tween.tween_property(body, "modulate", Color(0.42, 0.36, 0.32, 0.75), 0.30)
    tween.tween_property(body, "modulate:a", 0.0, 0.34).set_delay(0.22)
    tween.chain().tween_callback(queue_free)

## Short lean away from the blow so a hit reads even when the body art has no
## authored hit pose. Rotation is untouched by the depth code, so it is safe.
func _play_hit_recoil(direction: float) -> void:
    if sprite == null:
        return
    if _recoil_tween != null and _recoil_tween.is_valid():
        _recoil_tween.kill()
    sprite.rotation = 0.0
    _recoil_tween = create_tween()
    _recoil_tween.tween_property(sprite, "rotation", direction * 0.16, 0.05)
    _recoil_tween.tween_property(sprite, "rotation", 0.0, 0.16).set_ease(Tween.EASE_OUT)

func _emit_kill_event(event_payload: Dictionary) -> void:
    if CombatEventBus != null:
        CombatEventBus.emit_event("kill", _last_hit_attacker, event_payload)

func apply_remote_health(
    current: int, maximum: int, remote_shield: int = -1, remote_shield_max: int = -1
) -> void:
    maximum_health = maximum
    current_health = current
    if remote_shield >= 0:
        shield_points = remote_shield
    if remote_shield_max >= 0:
        shield_maximum = remote_shield_max
    health_changed.emit(current_health, maximum_health)
    queue_redraw()

func apply_remote_death() -> void:
    current_health = 0
    queue_free()

func _sync_health_to_clients() -> void:
    if not BattleAuthority.is_authority or not NetworkManager.is_network_active():
        return
    var sync_host := get_parent()
    if sync_host != null and sync_host.has_method("broadcast_enemy_health"):
        sync_host.broadcast_enemy_health(
            name, current_health, maximum_health, shield_points, shield_maximum
        )

func _sync_death_to_clients() -> void:
    if not BattleAuthority.is_authority or not NetworkManager.is_network_active():
        return
    var sync_host := get_parent()
    if sync_host != null and sync_host.has_method("broadcast_enemy_death"):
        sync_host.broadcast_enemy_death(name)

@rpc("authority", "call_local", "reliable")
func _spawn_death_rewards(position_value: Vector2) -> void:
    if not BattleAuthority.is_authority:
        return
    for coin_index in coin_count:
        var coin_position := position_value + Vector2(
            randf_range(-12.0, 12.0), randf_range(-18.0, -6.0)
        )
        var controller := get_parent()
        if controller != null and not controller.has_method("spawn_coin_reward"):
            controller = controller.get_parent()
        if controller != null and controller.has_method("spawn_coin_reward"):
            controller.spawn_coin_reward(coin_position)
        else:
            var coin := COIN_SCENE.instantiate()
            get_parent().add_child(coin)
            coin.global_position = coin_position

func apply_difficulty_tier(tier: int) -> void:
    var safe_tier := clampi(tier, 1, 10)
    # Spawner path applies the tier before the node enters the tree; stash it so
    # _ready can scale the real (subclass) base stats instead of the script
    # defaults, which are overwritten by each subclass' _ready anyway.
    if not is_inside_tree():
        _pending_difficulty_tier = maxi(_pending_difficulty_tier, safe_tier)
        return
    _apply_difficulty_scaling(safe_tier)

func _apply_difficulty_scaling(tier: int) -> void:
    var steps := float(tier - 1)
    var health_scale := 1.0 + 0.30 * steps
    var damage_scale := 1.0 + 0.22 * steps
    maximum_health = int(maximum_health * health_scale)
    current_health = maximum_health
    attack_damage = int(attack_damage * damage_scale)
    coin_count = 1 + int(tier / 3.0)
    # Higher tiers hit harder AND strike more often, so standing still in a
    # crowd stops being viable.
    attack_interval = maxf(attack_interval * (1.0 - 0.06 * steps), 0.5)
    move_speed *= 1.0 + 0.06 * steps
    _refresh_affix_baselines()

func apply_cycle_scale(cycle: int) -> void:
    if cycle <= 0:
        return
    if not is_inside_tree():
        _pending_cycle = maxi(_pending_cycle, cycle)
        return
    _apply_cycle_scaling(cycle)

func _apply_cycle_scaling(cycle: int) -> void:
    var health_scale := 1.0 + 0.40 * float(cycle)
    var damage_scale := 1.0 + 0.24 * float(cycle)
    maximum_health = int(maximum_health * health_scale)
    current_health = maximum_health
    attack_damage = int(attack_damage * damage_scale)
    attack_interval = maxf(attack_interval * (1.0 - 0.07 * float(cycle)), 0.45)
    move_speed *= 1.0 + 0.04 * float(cycle)
    coin_count += cycle
    _refresh_affix_baselines()

## Normal waves also climb with the chapter, independent of the director's
## budget. Chapter 1-2 keep their authored numbers so onboarding stays fair.
func apply_chapter_scale(chapter: int) -> void:
    if chapter < CHAPTER_SCALING_START:
        return
    var steps := float(chapter - (CHAPTER_SCALING_START - 1))
    maximum_health = maxi(int(round(float(maximum_health) * (1.0 + 0.10 * steps))), maximum_health)
    attack_damage = maxi(int(round(float(attack_damage) * (1.0 + 0.07 * steps))), attack_damage)
    move_speed *= 1.0 + 0.03 * steps
    current_health = maximum_health
    _refresh_affix_baselines()

## The wave director owns a level_id and is the usual parent of spawned enemies;
## fall back to the campaign selection when the spawner created the enemy.
func _resolve_chapter_index() -> int:
    var node := get_parent()
    while node != null:
        var raw_level = node.get("level_id")
        if raw_level != null and str(raw_level) != "":
            return LevelWaves.chapter_for_level(str(raw_level))
        node = node.get_parent()
    return _chapter_from_selection(str(GameState.selected_chapter))

func _chapter_from_selection(chapter_id: String) -> int:
    if chapter_id.begins_with("chapter"):
        var parsed := int(chapter_id.trim_prefix("chapter"))
        return clampi(parsed if parsed > 0 else 1, 1, 7)
    if chapter_id == "hidden_nazhong":
        return 6
    if chapter_id == "hidden_beimang":
        return 7
    return 1

func refresh_affix_visual() -> void:
    var affix_id := str(get_meta("affix_id", ""))
    _refresh_elite_art()
    if visual != null:
        match affix_id:
            "shielded":
                visual.color = Color(0.55, 0.62, 0.72)
            "frenzied":
                visual.color = Color(0.62, 0.18, 0.18)
            "summoner":
                visual.color = Color(0.38, 0.24, 0.52)
            "fire_arrows":
                visual.color = Color(0.66, 0.36, 0.14)
    _refresh_art_modulate()
    if is_inside_tree():
        queue_redraw()

func _refresh_elite_art() -> void:
    if sprite != null and sprite.has_method("set_actor_id"):
        var wanted := _desired_art_id()
        if wanted != "" and sprite.actor_id != wanted:
            _apply_enemy_art()
    _refresh_affix_overlay()

## The overlay is parented to the animated sprite so it automatically inherits
## the base actor's scale, foot offset and flip without any per-frame syncing.
func _refresh_affix_overlay() -> void:
    var affix_id := str(get_meta("affix_id", ""))
    var file: String = str(AFFIX_OVERLAYS.get(affix_id, ""))
    if file == "" or not ResourceLoader.exists(ELITE_ART_DIR + file):
        if _affix_overlay != null and is_instance_valid(_affix_overlay):
            _affix_overlay.visible = false
        return
    if _affix_overlay == null or not is_instance_valid(_affix_overlay):
        _affix_overlay = Sprite2D.new()
        _affix_overlay.name = "AffixOverlay"
        _affix_overlay.centered = true
        _affix_overlay.hframes = 1
        _affix_overlay.vframes = 1
        _affix_overlay.z_index = 1
        _affix_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        sprite.add_child(_affix_overlay)
    _affix_overlay.texture = load(ELITE_ART_DIR + file) as Texture2D
    _affix_overlay.visible = true

## Called by EnemyAffix once the elite's health has been scaled. The shield is a
## share of the final health pool so it stays meaningful across chapter tiers
## instead of being a flat number that late enemies chew through instantly.
func grant_elite_shield(ratio: float = 0.45) -> void:
    _shield_ratio = clampf(ratio, 0.05, 1.5)
    shield_maximum = maxi(int(round(float(maximum_health) * ratio)), 1)
    shield_points = shield_maximum
    queue_redraw()

## Keeps the shield proportional and the frenzy baseline current whenever a
## scaling pass rewrites health, speed or attack interval.
func _refresh_affix_baselines() -> void:
    if _shield_ratio > 0.0:
        shield_maximum = maxi(int(round(float(maximum_health) * _shield_ratio)), 1)
        shield_points = shield_maximum
    if _frenzy_threshold > 0.0 and not _frenzy_active:
        _frenzy_base_speed = move_speed
        _frenzy_base_interval = attack_interval
    queue_redraw()

func begin_frenzy(threshold: float = 0.4) -> void:
    _frenzy_threshold = clampf(threshold, 0.05, 0.95)
    _frenzy_base_speed = move_speed
    _frenzy_base_interval = attack_interval
    _frenzy_active = false

func is_frenzied() -> bool:
    return _frenzy_active

## Runs on the host only. The frenzy flip is a one-way state change: once an
## elite drops under the threshold it stays enraged, so the fight has a visible
## "second phase" instead of flapping on and off around the boundary.
func _tick_affix_state(delta: float) -> void:
    if _shield_flash > 0.0:
        _shield_flash = maxf(_shield_flash - delta, 0.0)
        queue_redraw()
    if _frenzy_threshold <= 0.0 or _frenzy_active or current_health <= 0:
        return
    if float(current_health) / maxf(float(maximum_health), 1.0) > _frenzy_threshold:
        return
    _frenzy_active = true
    move_speed = _frenzy_base_speed * 1.25
    attack_interval = maxf(_frenzy_base_interval * 0.75, 0.35)
    AudioDirector.play_varied("boss_phase", -8.0)
    if sprite != null:
        var rage := create_tween()
        rage.tween_property(sprite, "modulate", Color(1.5, 0.55, 0.45), 0.10)
        rage.tween_property(sprite, "modulate", _base_modulate, 0.28)
    queue_redraw()

func _break_shield() -> void:
    shield_points = 0
    AudioDirector.play_varied("parry", -4.0)
    VfxDirector.spawn_hit_flash(get_parent(), global_position)
    VfxDirector.spawn_crit_shockwave(get_parent(), global_position)
    InputSetup.vibrate(0.18, 0.3, 0.08)
    if sprite != null:
        var burst := create_tween()
        burst.tween_property(sprite, "modulate", Color(0.72, 0.92, 1.6), 0.06)
        burst.tween_property(sprite, "modulate", _base_modulate, 0.22)
    queue_redraw()

## Recomputes the resting sprite colour from the per-unit tint plus the affix
## layer. _base_modulate is updated too so the hit-flash tween always returns
## to the elite colour instead of washing the affix off on the first hit.
func _refresh_art_modulate() -> void:
    if sprite == null:
        return
    var tint := art_tint
    var affix_id := str(get_meta("affix_id", ""))
    if AFFIX_TINTS.has(affix_id):
        var affix_color: Color = AFFIX_TINTS[affix_id]
        tint = tint.lerp(affix_color, AFFIX_TINT_BLEND)
    sprite.modulate = tint
    _base_modulate = tint

@rpc("authority", "call_remote", "reliable")
func sync_network_state(position_value: Vector2, max_health: int, damage: int, coins: int) -> void:
    global_position = position_value
    maximum_health = max_health
    current_health = max_health
    attack_damage = damage
    coin_count = coins

@rpc("authority", "call_local", "unreliable")
func sync_enemy_position(position_value: Vector2) -> void:
    global_position = position_value

func _sync_network_position() -> void:
    if not NetworkManager.is_network_active():
        return
    var sync_host := get_parent()
    if sync_host != null and sync_host.has_method("broadcast_enemy_position"):
        sync_host.broadcast_enemy_position(name, global_position)

func _attack() -> void:
    if sprite.has_method("play_attack"):
        sprite.play_attack(attack_interval * 0.6)
    AudioDirector.play_varied("slash", -9.0)
    if is_instance_valid(target) and target.has_method("take_damage"):
        if _is_depth_aligned(target):
            target.take_damage(attack_damage, global_position)

## Commits to a swing: the body freezes, the sprite plays the attack frames and
## a red ground line fills in front of the unit. Damage only lands when the line
## completes, and only if the target is still in reach.
func _begin_attack_windup() -> void:
    var windup := _effective_windup()
    if windup <= 0.0:
        _attack()
        return
    _attack_windup_total = windup
    _attack_windup_left = windup
    velocity.x = 0.0
    if sprite.has_method("play_attack"):
        sprite.play_attack(windup + 0.14)
    AudioDirector.play_varied("telegraph", -13.0)
    queue_redraw()

func _tick_attack_windup(delta: float) -> void:
    _attack_windup_left = maxf(_attack_windup_left - delta, 0.0)
    velocity.x = move_toward(velocity.x, 0.0, 1100.0 * delta)
    if not is_on_floor():
        velocity.y += gravity * delta
    move_and_slide()
    _sync_network_position()
    queue_redraw()
    if _attack_windup_left > 0.0:
        return
    var still_in_reach := target != null and is_instance_valid(target) \
        and absf(target.global_position.x - global_position.x) <= attack_range + 14.0 \
        and _is_depth_aligned(target)
    if still_in_reach:
        _attack()
    else:
        # The player stepped out of the swing: sell the miss instead of
        # silently whiffing, so dodging reads as a real dodge.
        AudioDirector.play_varied("whiff", -8.0)
    _attack_windup_total = 0.0
    _recovery_left = recovery_time
    attack_timer = maxf(attack_timer, recovery_time + 0.08)
    queue_redraw()

func _tick_summoner(delta: float) -> void:
    if str(get_meta("affix_id", "")) != "summoner":
        return
    _summon_timer -= delta
    if _summon_timer > 0.0:
        return
    _summon_timer = 7.5
    if get_tree().get_nodes_in_group("enemies").size() >= 28:
        return
    var host := get_parent()
    if host != null and host.has_method("spawn_affix_minion"):
        host.spawn_affix_minion(
            global_position,
            maxi(int(maximum_health * 0.28), 40),
            maxi(int(attack_damage * 0.5), 6)
        )

func _find_nearest_player() -> Node2D:
    if is_confused():
        return _find_nearest_confused_target()
    var nearest: Node2D = null
    var nearest_distance: float = INF
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.current_health <= 0:
            continue
        var distance: float = global_position.distance_squared_to(player_node.global_position)
        if distance < nearest_distance:
            nearest_distance = distance
            nearest = player_node
    return nearest

func apply_confusion(duration: float) -> void:
    if current_health <= 0 or duration <= 0.0:
        return
    var until := Time.get_ticks_msec() + int(duration * 1000.0)
    if until > confusion_until_msec:
        confusion_until_msec = until
        target = null

func is_confused() -> bool:
    return Time.get_ticks_msec() < confusion_until_msec

func _find_nearest_confused_target() -> Node2D:
    var nearest: Node2D = null
    var nearest_distance: float = INF
    for other in get_tree().get_nodes_in_group("enemies"):
        if other == null or other == self or not is_instance_valid(other):
            continue
        if int(other.get("current_health")) <= 0:
            continue
        var distance: float = global_position.distance_squared_to(other.global_position)
        if distance < nearest_distance:
            nearest_distance = distance
            nearest = other
    return nearest
