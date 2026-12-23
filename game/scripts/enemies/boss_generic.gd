extends "res://game/scripts/enemy.gd"

signal boss_defeated
signal boss_phase_changed(phase: int)

const BossDatabase := preload("res://game/scripts/campaign/boss_database.gd")
const BalanceConfig := preload("res://game/scripts/campaign/balance_config.gd")
const ARROW_SCENE := preload("res://game/scenes/enemies/arrow.tscn")
const ENEMY_SCENE := preload("res://game/scenes/enemies/enemy.tscn")
const ARCHER_SCENE := preload("res://game/scenes/enemies/archer.tscn")
const SHIELDMAN_SCENE := preload("res://game/scenes/enemies/shieldman.tscn")
const CRIT_SHOCKWAVE := preload("res://game/scenes/vfx/crit_shockwave.tscn")
const TELEGRAPH_SCRIPT := preload("res://game/scripts/vfx/boss_telegraph.gd")
const ItemDatabase := preload("res://game/scripts/item_database.gd")
const ITEM_PICKUP_SCENE := preload("res://game/scenes/objects/item_pickup.tscn")
const BEAST_SCENE_PATH := "res://game/scenes/enemies/beast.tscn"
const BOSS_VISUAL_STATE := preload("res://game/scripts/enemies/boss_visual_state.gd")

const PHASE_THRESHOLD := 0.5
const MIN_SKILL_INTERVAL := 1.2
const PHASE_TINT := Color(1.28, 0.7, 0.66, 1.0)
const PHASE_FLASH_DURATION := 0.4
## Boss squad scaling: health per extra hero, the hard cap, and how much the
## ability cadence tightens per extra hero. See apply_squad_size().
const EXTRA_PLAYER_HEALTH_SHARE := 0.75
const MAX_BOSS_SQUAD_MULTIPLIER := 3.6
const ABILITY_RAMP_PER_PLAYER := 0.08
const MIN_ABILITY_RAMP_FLOOR := 0.68

var boss_id: String = "zhangjiao"
var boss_name: String = ""
var _config: Dictionary = {}
var ability_ids: Array[String] = []
var phase_skill_ids: Array[String] = []
var phase_threshold: float = PHASE_THRESHOLD
var skill_interval: float = 4.0
## One-shot guard for apply_squad_size(); reset by configure().
var _squad_scaling_applied: bool = false

var _ability_timer: float = 4.0
var _skill_index: int = 0
var _phase: int = 1
var _windup_timer: float = 0.0
var _phase_flash_timer: float = 0.0

var _is_charging: bool = false
var _charge_timer: float = 0.0
var _charge_direction: float = 1.0
var _charge_damage: int = 0
var _charge_chain_remaining: int = 0
var _charge_speed_multiplier: float = 3.0
var _charge_hit_ids: Dictionary = {}

## Phase-two signature mechanics:
## * 吕布「无双」：开阶段先来一轮三连冲锋，收尾必接一记大范围横扫。
## * 张角「雷法」：开阶段先放一次符文落雷阵（六点顺时针依次落雷 + 中心收尾）。
var _unrivaled_next: bool = false
var _unrivaled_sweep_pending: bool = false
var _ritual_next: bool = false

var _minion_serial: int = 0
var _fury_buffed: bool = false
var _visual = null

# Boss art ids. The P1-1 delivery provides 18 individual frames per character
# under res://assets/actors/bosses/<id>/; actor_animation falls back to the
# legacy 6x3 strips when those frames are absent.
const BOSS_ART := {
    "lvbu": "lvbu",
    "zhangjiao": "zhangjiao",
    "yanliang": "yanliang",
    "wenchou": "wenchou",
    "zhouyu": "zhouyu",
    "simayi": "simayi",
    "menghuo": "menghuo",
    "zhurong": "zhurong",
    "zuoci": "zuoci",
    "yanliang_wenchou": "yanliang",
    "menghuo_zhurong": "menghuo",
}

# Placeholder strips for aliases whose real frames are missing, plus a tint so
# each one reads differently on screen.
const BOSS_ART_FALLBACK := {
    "yanliang_wenchou": {"art": "spearman_blue", "tint": Color(0.72, 0.84, 1.0)},
    "menghuo": {"art": "infantry_yellow", "tint": Color(1.0, 0.82, 0.62)},
    "zhouyu": {"art": "archer_yellow", "tint": Color(1.0, 0.78, 0.6)},
    "simayi": {"art": "zhugeliang", "tint": Color(0.78, 0.74, 1.0)},
    "zuoci": {"art": "zhugeliang", "tint": Color(0.86, 0.96, 1.0)},
}

# The skills each boss cycles through. Every entry has a matching branch in
# _cast_skill(); the database can override these lists per encounter.
const BOSS_SKILLS := {
    "zhangjiao": ["summon_yellow_turban", "thunder_strike", "meteor_barrage", "chain_bolt", "blood_mark"],
    "lvbu": ["charge", "shockwave", "grab_lunge", "quake_split", "pounce_slam"],
    "yanliang_wenchou": ["pincer_charge", "arrow_storm", "crossfire", "summon_guardians", "quake_split"],
    "zhouyu": ["fire_volley", "ignite_ground", "pillar_ring", "tidal_sweep", "chain_bolt"],
    "simayi": ["blink_strike", "formation_slow", "sweep_beam", "blood_mark", "chain_bolt"],
    "menghuo": ["summon_beasts", "shockwave", "grab_lunge", "pounce_slam", "summon_guardians"],
    "zuoci": ["illusion_volley", "mirror_blink", "crossfire", "blood_mark", "chain_bolt"],
    "yanliang": ["charge", "shockwave", "grab_lunge", "quake_split", "summon_guardians"],
    "wenchou": ["fire_volley", "summon_archers", "crossfire", "summon_guardians", "tidal_sweep"],
    "zhurong": ["fire_volley", "ignite_ground", "meteor_barrage", "pounce_slam", "chain_bolt"],
}

const BOSS_PHASE_SKILLS := {
    "zhangjiao": ["summon_yellow_turban", "thunder_storm", "pillar_ring", "chain_bolt", "blood_mark"],
    "lvbu": ["chain_charge", "shockwave", "sweep_beam", "quake_split", "pounce_slam"],
    "yanliang_wenchou": ["pincer_charge", "pincer_volley", "crossfire", "summon_guardians", "quake_split"],
    "zhouyu": ["fire_volley", "fire_sea", "meteor_barrage", "tidal_sweep", "chain_bolt"],
    "simayi": ["multi_blink", "formation_slow", "sweep_beam", "blood_mark", "chain_bolt"],
    "menghuo": ["beast_fury", "shockwave", "pillar_ring", "pounce_slam", "summon_guardians"],
    "zuoci": ["double_illusions", "mirror_blink", "crossfire", "blood_mark", "chain_bolt"],
    "yanliang": ["chain_charge", "shockwave", "sweep_beam", "quake_split", "summon_guardians"],
    "wenchou": ["arrow_storm", "summon_archers", "crossfire", "summon_guardians", "tidal_sweep"],
    "zhurong": ["fire_sea", "fire_volley", "meteor_barrage", "pounce_slam", "chain_bolt"],
}

func _ready() -> void:
    super._ready()
    health_changed.connect(_on_boss_health_changed)
    _setup_boss_visual()

func configure(id_value: String) -> void:
    boss_id = id_value
    _config = BossDatabase.get_boss(boss_id)
    if _config.is_empty():
        _config = BossDatabase.get_boss("zhangjiao")
        boss_id = "zhangjiao"
    boss_name = str(_config.get("name", "Boss"))
    maximum_health = int(_config.get("health", 800))
    current_health = maximum_health
    # configure() re-bakes authored stats, so the squad guard starts over.
    _squad_scaling_applied = false
    attack_damage = int(_config.get("damage", 22))
    move_speed = float(_config.get("speed", 100.0))
    attack_interval = float(_config.get("interval", 2.0))
    attack_range = float(_config.get("range", 90.0))
    coin_count = int(_config.get("coins", 12))
    ability_ids = _build_skill_list(_config.get("skills", []), BOSS_SKILLS)
    phase_skill_ids = _build_skill_list(_config.get("phase_skills", []), BOSS_PHASE_SKILLS)
    if phase_skill_ids.is_empty():
        for skill_id in ability_ids:
            phase_skill_ids.append(skill_id)
    var configured_interval := float(
        _config.get("skill_interval", _config.get("ability_interval", 4.0))
    )
    skill_interval = maxf(configured_interval, MIN_SKILL_INTERVAL)
    phase_threshold = clampf(
        float(_config.get("phase_threshold", PHASE_THRESHOLD)), 0.05, 0.95
    )
    _ability_timer = skill_interval
    _skill_index = 0
    _phase = 1
    _windup_timer = 0.0
    _is_charging = false
    _charge_chain_remaining = 0
    _unrivaled_next = false
    _unrivaled_sweep_pending = false
    _ritual_next = false
    _charge_hit_ids.clear()
    name = "Boss_%s" % boss_id
    _apply_look()

func _build_skill_list(configured: Variant, fallback: Dictionary) -> Array[String]:
    var result: Array[String] = []
    if configured is Array:
        for entry in configured:
            var skill_id := str(entry)
            if skill_id != "":
                result.append(skill_id)
    if result.is_empty():
        var fallback_list: Array = fallback.get(boss_id, fallback.get("zhangjiao", []))
        for entry in fallback_list:
            result.append(str(entry))
    return result

## Run difficulty is what the player picked on the difficulty screen. It used to
## only reach the trash-wave director, so bosses stayed identical from 轻松 to
## 炼狱 while the menu promised +12% boss health per level. Apply it here once,
## before the boss enters the tree, and keep client copies in sync via the
## broadcast stats.
func apply_run_difficulty(tier: int) -> void:
    var clamped_tier := clampi(tier, 1, BalanceConfig.MAX_DIFFICULTY_TIER)
    if clamped_tier <= 1:
        return
    maximum_health = maxi(
        int(round(float(maximum_health) * BalanceConfig.difficulty_health_multiplier(clamped_tier))),
        maximum_health
    )
    current_health = maximum_health
    attack_damage = maxi(
        int(round(float(attack_damage) * BalanceConfig.difficulty_damage_multiplier(clamped_tier))),
        attack_damage
    )
    coin_count = maxi(
        int(round(float(coin_count) * BalanceConfig.difficulty_coin_multiplier(clamped_tier))),
        coin_count
    )
    skill_interval = maxf(
        skill_interval * BalanceConfig.difficulty_skill_interval_multiplier(clamped_tier),
        MIN_SKILL_INTERVAL
    )

## Squad scaling for the finale. Authored boss health is the solo tuning, so a
## 4-person room deleted a boss in roughly a quarter of the time and the fight
## stopped reading as a finale. Health grows close to linearly while the ability
## cadence tightens, so more players means a denser fight, not just a longer one.
## Called before the boss enters the tree; solo (1 player) is a no-op.
func apply_squad_size(player_total: int) -> void:
    if player_total <= 1:
        return
    # Scaling is relative to whatever the boss currently holds, so a second
    # call (late-join refresh, director retry) must not compound the multiplier.
    if _squad_scaling_applied:
        return
    _squad_scaling_applied = true
    var ratio := BalanceConfig.squad_health_multiplier(player_total)
    maximum_health = maxi(int(round(float(maximum_health) * ratio)), maximum_health)
    current_health = maximum_health
    # Damage per hit stays authored; the pressure comes from acting more often.
    skill_interval = maxf(
        skill_interval * BalanceConfig.squad_skill_interval_multiplier(player_total),
        skill_interval * MIN_ABILITY_RAMP_FLOOR
    )

func get_skill_ids() -> Array[String]:
    var copy: Array[String] = []
    for skill_id in ability_ids:
        copy.append(skill_id)
    return copy

func get_ability_ids() -> Array[String]:
    return get_skill_ids()

func get_phase_skill_ids() -> Array[String]:
    var copy: Array[String] = []
    for skill_id in phase_skill_ids:
        copy.append(skill_id)
    return copy

func get_skill_interval() -> float:
    return skill_interval

func get_phase_threshold() -> float:
    return phase_threshold

func get_phase() -> int:
    return _phase

func is_phase_two() -> bool:
    return _phase >= 2

func _apply_boss_art() -> void:
    var art_sprite := get_node_or_null("Sprite2D")
    if art_sprite == null or not art_sprite.has_method("set_actor_id"):
        return
    var art_name := str(BOSS_ART.get(boss_id, ""))
    var tint := Color(1.0, 1.0, 1.0)
    if art_name == "":
        return
    art_sprite.display_height = 240.0
    art_sprite.set_actor_id(art_name)
    if art_sprite.has_method("has_art") and art_sprite.has_art():
        art_sprite.modulate = tint
        var body_visual := get_node_or_null("Visual") as Polygon2D
        if body_visual != null:
            body_visual.visible = false
        _setup_boss_visual(art_sprite)
        return
    if not BOSS_ART_FALLBACK.has(boss_id):
        return
    var fallback: Dictionary = BOSS_ART_FALLBACK[boss_id]
    art_sprite.set_actor_id(str(fallback["art"]))
    if art_sprite.has_method("has_art") and art_sprite.has_art():
        art_sprite.modulate = fallback["tint"]
        var fallback_visual := get_node_or_null("Visual") as Polygon2D
        if fallback_visual != null:
            fallback_visual.visible = false

## ActorAnimation owns the art load and scale, but its boss path only knows
## idle / walk / attack. Take over frame playback once the real frames exist so
## cast, hit and death stop freezing on the previous pose.
func _setup_boss_visual(art_sprite: Sprite2D = null) -> void:
    if _visual != null and _visual.has_frames():
        return
    var target: Sprite2D = art_sprite
    if target == null:
        target = get_node_or_null("Sprite2D") as Sprite2D
    if target == null:
        return
    var state := BOSS_VISUAL_STATE.new()
    if not state.setup(target):
        return
    _visual = state

func _apply_look() -> void:
    var visual_node := get_node_or_null("Visual") as Polygon2D
    if visual_node != null:
        visual_node.color = _config.get("color", Color(0.55, 0.2, 0.2))
    var body_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
    if body_shape != null and body_shape.shape is RectangleShape2D:
        var rect := body_shape.shape as RectangleShape2D
        var size_value: Vector2 = _config.get("body_size", Vector2(64, 110))
        rect.size = size_value
        if visual_node != null:
            visual_node.polygon = PackedVector2Array([
                Vector2(-size_value.x * 0.5, -size_value.y * 0.5),
                Vector2(size_value.x * 0.5, -size_value.y * 0.5),
                Vector2(size_value.x * 0.5, size_value.y * 0.5),
                Vector2(-size_value.x * 0.5, size_value.y * 0.5)
            ])
    var label := get_node_or_null("NameLabel") as Label
    if label != null:
        label.text = "%s · %s" % [boss_name, str(_config.get("title", ""))]
    _apply_boss_art()

func _physics_process(delta: float) -> void:
    if not BattleAuthority.is_authority or current_health <= 0:
        return
    if _is_charging:
        _tick_charge_motion(delta)
        return
    if _windup_timer > 0.0:
        _tick_windup(delta)
        return
    super._physics_process(delta)
    _check_phase_from_health()
    _tick_ability(delta)

## Clients do not simulate the boss, but they still need the phase-two tint,
## roar and scale pulse. Health replication reaches them through
## apply_remote_health(), so watch the synced health ratio there.
func _process(delta: float) -> void:
    if _visual != null:
        _visual.advance(delta)
    if _phase_flash_timer > 0.0:
        _phase_flash_timer = maxf(_phase_flash_timer - delta, 0.0)
        queue_redraw()
    if BattleAuthority.is_authority or _config.is_empty():
        return
    if _phase >= 2 or current_health <= 0 or maximum_health <= 0:
        return
    if float(current_health) / float(maximum_health) <= phase_threshold:
        _enter_phase_two(true)

func _begin_attack_windup() -> void:
    super._begin_attack_windup()
    if _visual != null:
        _visual.play_attack(maxf(attack_windup, 0.0) + 0.14)

func _on_boss_health_changed(current: int, _maximum: int) -> void:
    if _visual == null:
        return
    if current <= 0:
        _visual.play_death()
    else:
        _visual.play_hit(0.22)

## Read-only hooks used by the animation smoke test and debug overlay.
func get_visual_state_name() -> String:
    if _visual == null:
        return ""
    return _visual.get_state_name()

func get_visual_frame_index() -> int:
    if _visual == null:
        return -1
    return _visual.get_frame_index()

func advance_visual_state(delta: float) -> void:
    if _visual != null:
        _visual.advance(delta)

func _draw() -> void:
    super._draw()
    if _phase_flash_timer <= 0.0:
        return
    var body_size: Vector2 = _config.get("body_size", Vector2(64, 110))
    var alpha := _phase_flash_timer / PHASE_FLASH_DURATION
    draw_rect(
        Rect2(
            Vector2(-body_size.x * 0.5 - 8.0, -body_size.y * 0.5 - 8.0),
            body_size + Vector2(16.0, 16.0)
        ),
        Color(1.0, 0.52, 0.16, alpha),
        false,
        5.0
    )

func _tick_windup(delta: float) -> void:
    _windup_timer = maxf(_windup_timer - delta, 0.0)
    velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
    if not is_on_floor():
        velocity.y += gravity * delta
    move_and_slide()
    _sync_network_position()
    _check_phase_from_health()

func _tick_charge_motion(delta: float) -> void:
    velocity.x = _charge_direction * move_speed * _charge_speed_multiplier
    if not is_on_floor():
        velocity.y += gravity * delta
    move_and_slide()
    _apply_charge_contact_damage()
    _sync_network_position()
    _charge_timer -= delta
    if _charge_timer <= 0.0:
        _is_charging = false
        _finish_charge()

func _tick_ability(delta: float) -> void:
    _ability_timer -= delta
    if _ability_timer > 0.0:
        return
    _ability_timer = skill_interval
    if _phase >= 2:
        if boss_id == "lvbu" and _unrivaled_next:
            _unrivaled_next = false
            _skill_index = 1
            _skill_lvbu_unrivaled()
            return
        if boss_id == "zhangjiao" and _ritual_next:
            _ritual_next = false
            _skill_index = 2
            _skill_thunder_ritual()
            return
    var pool: Array[String] = phase_skill_ids if _phase >= 2 else ability_ids
    if pool.is_empty():
        return
    var skill_id := pool[_skill_index % pool.size()]
    _skill_index += 1
    _cast_skill(skill_id)

func _cast_skill(skill_id: String) -> void:
    match skill_id:
        "summon_yellow_turban":
            _skill_summon_yellow_turban()
        "thunder_strike":
            _skill_thunder_strike()
        "thunder_storm":
            _skill_thunder_storm()
        "charge":
            _skill_charge(0)
        "chain_charge":
            _skill_charge(2)
        "shockwave":
            _skill_shockwave(230.0, 0.9, 0.7, Color(1.0, 0.82, 0.3, 0.55))
        "pincer_charge":
            _skill_charge(1)
        "pincer_volley":
            _skill_pincer_volley()
        "fire_volley":
            var volley_tint := (
                Color(0.55, 0.78, 1.0, 0.5)
                if boss_id == "wenchou"
                else Color(1.0, 0.58, 0.12, 0.5)
            )
            _skill_fire_volley(boss_id != "wenchou", 0, 0.7, volley_tint)
        "ignite_ground":
            _skill_ignite_ground(
                3, 0.85, 105.0, 145.0, 0.55, 0.22, Color(1.0, 0.2, 0.08, 0.6)
            )
        "fire_sea":
            _skill_ignite_ground(
                6, 0.9, 130.0, 200.0, 0.8, 0.26, Color(1.0, 0.08, 0.2, 0.65)
            )
        "blink_strike":
            _skill_blink_strike()
        "multi_blink":
            _skill_multi_blink(3)
        "formation_slow":
            _skill_formation_slow()
        "summon_beasts":
            _skill_summon_beasts()
        "beast_fury":
            _skill_beast_fury()
        "illusion_volley":
            _skill_illusion_volley(false)
        "double_illusions":
            _skill_illusion_volley(true)
        "mirror_blink":
            _skill_mirror_blink()
        "summon_archers":
            _skill_summon_archers()
        "arrow_storm":
            _skill_fire_volley(false, 3, 0.9, Color(0.5, 0.75, 1.0, 0.55))
        "meteor_barrage":
            _skill_meteor_barrage()
        "crossfire":
            _skill_crossfire()
        "pillar_ring":
            _skill_pillar_ring()
        "spike_wave":
            _skill_spike_wave()
        "ring_barrage":
            _skill_ring_barrage()
        "sweep_beam":
            _skill_sweep_beam()
        "grab_lunge":
            _skill_grab_lunge()
        "chain_bolt":
            _skill_chain_bolt()
        "pounce_slam":
            _skill_pounce_slam()
        "quake_split":
            _skill_quake_split()
        "tidal_sweep":
            _skill_tidal_sweep()
        "blood_mark":
            _skill_blood_mark()
        "summon_guardians":
            _skill_summon_guardians()
        _:
            _skill_shockwave(220.0, 0.8, 0.7, Color(1.0, 0.82, 0.3, 0.55))

func _prepare_skill(windup: float) -> void:
    _windup_timer = maxf(windup, 0.05)
    velocity.x = 0.0
    if _visual != null:
        _visual.play_skill(windup + 0.15)
    elif sprite != null and sprite.has_method("play_idle"):
        sprite.play_idle()

func _ensure_target() -> bool:
    if target == null or not is_instance_valid(target) or not _player_alive(target):
        target = _find_nearest_player()
    return target != null and is_instance_valid(target)

func _player_alive(player: Node) -> bool:
    if player == null or not is_instance_valid(player):
        return false
    var health_value: Variant = player.get("current_health")
    if health_value == null:
        return true
    return int(health_value) > 0

func _owner_id(player: Node) -> int:
    var owner_value: Variant = player.get("network_owner_id")
    return 0 if owner_value == null else int(owner_value)

func _direction_to_target() -> float:
    if not _ensure_target():
        return float(facing if facing != 0 else 1)
    var direction_x := signf(target.global_position.x - global_position.x)
    if direction_x == 0.0:
        direction_x = float(facing if facing != 0 else 1)
    return direction_x

func _spawn_circle_telegraph(
    center: Vector2,
    radius: float,
    windup: float,
    tint: Color,
    callback: Callable
) -> void:
    var telegraph := _create_circle_telegraph(center, radius, windup, tint)
    if telegraph == null:
        return
    if callback.is_valid():
        telegraph.connect("telegraph_finished", callback, CONNECT_ONE_SHOT)
    if _should_broadcast_visuals():
        _remote_circle_telegraph.rpc(center, radius, windup, tint)

func _create_circle_telegraph(
    center: Vector2, radius: float, windup: float, tint: Color
) -> Node2D:
    var telegraph := Node2D.new()
    telegraph.set_script(TELEGRAPH_SCRIPT)
    telegraph.set("shape_type", 0)
    telegraph.set("radius", radius)
    telegraph.set("duration", windup)
    telegraph.set("color", tint)
    telegraph.z_index = -1
    var parent := get_parent()
    if parent == null:
        telegraph.free()
        return null
    parent.add_child(telegraph)
    telegraph.global_position = center
    return telegraph

@rpc("authority", "call_remote", "reliable")
func _remote_circle_telegraph(
    center: Vector2, radius: float, windup: float, tint: Color
) -> void:
    _create_circle_telegraph(center, radius, windup, tint)

func _spawn_line_telegraph(
    origin: Vector2,
    direction: Vector2,
    length: float,
    thickness: float,
    windup: float,
    tint: Color,
    callback: Callable
) -> void:
    var telegraph := _create_line_telegraph(
        origin, direction, length, thickness, windup, tint
    )
    if telegraph == null:
        return
    if callback.is_valid():
        telegraph.connect("telegraph_finished", callback, CONNECT_ONE_SHOT)
    if _should_broadcast_visuals():
        _remote_line_telegraph.rpc(origin, direction, length, thickness, windup, tint)

func _create_line_telegraph(
    origin: Vector2,
    direction: Vector2,
    length: float,
    thickness: float,
    windup: float,
    tint: Color
) -> Node2D:
    var telegraph := Node2D.new()
    telegraph.set_script(TELEGRAPH_SCRIPT)
    telegraph.set("shape_type", 1)
    telegraph.set("direction", direction.normalized())
    telegraph.set("length", length)
    telegraph.set("thickness", thickness)
    telegraph.set("duration", windup)
    telegraph.set("color", tint)
    telegraph.z_index = -1
    var parent := get_parent()
    if parent == null:
        telegraph.free()
        return null
    parent.add_child(telegraph)
    telegraph.global_position = origin
    return telegraph

@rpc("authority", "call_remote", "reliable")
func _remote_line_telegraph(
    origin: Vector2,
    direction: Vector2,
    length: float,
    thickness: float,
    windup: float,
    tint: Color
) -> void:
    _create_line_telegraph(origin, direction, length, thickness, windup, tint)

func _apply_circle_damage(
    center: Vector2,
    radius: float,
    damage: int,
    burn_damage: int = 0,
    burn_duration: float = 0.0
) -> void:
    if not BattleAuthority.is_authority:
        return
    var hit_count := 0
    for player_node in get_tree().get_nodes_in_group("players"):
        if not _player_alive(player_node):
            continue
        if player_node.global_position.distance_to(center) > radius:
            continue
        var owner_id := _owner_id(player_node)
        BattleAuthority.request_player_damage(owner_id, damage, center)
        if burn_damage > 0 and burn_duration > 0.0 and player_node.has_method("apply_burn"):
            player_node.call("apply_burn", burn_damage, burn_duration)
        _impact_hit(player_node.global_position)
        hit_count += 1
    if hit_count > 0:
        _shake_players(6.0)

func _shake_players(strength: float) -> void:
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.has_method("_shake_camera"):
            player_node.call("_shake_camera", strength, 55.0)
    InputSetup.vibrate(0.2, 0.35, 0.08)

func _impact_hit(hit_position: Vector2, kind: String = "crit") -> void:
    _impact_hit_local(hit_position, kind)
    if _should_broadcast_visuals():
        _remote_impact.rpc(hit_position, kind)

func _impact_hit_local(hit_position: Vector2, kind: String = "crit") -> void:
    var parent := get_parent()
    if parent != null:
        VfxDirector.impact(parent, hit_position, kind)
    InputSetup.vibrate(0.45, 0.7, 0.1)

@rpc("authority", "call_remote", "reliable")
func _remote_impact(hit_position: Vector2, kind: String) -> void:
    _impact_hit_local(hit_position, kind)

## Arrows keep their own authority damage; this listener only adds the impact
## bundle (hit-stop flash, ink splash, rumble) so boss volleys feel connected.
func _on_boss_arrow_hit(body: Node2D) -> void:
    if body == null or not body.is_in_group("players"):
        return
    _impact_hit(body.global_position, "crit")

func _spawn_arrow(
    origin: Vector2,
    direction: Vector2,
    damage: int,
    burn_damage: int = 0,
    burn_duration: float = 0.0
) -> void:
    var parent := get_parent()
    if parent == null:
        return
    var arrow := ARROW_SCENE.instantiate()
    arrow.direction = direction.normalized()
    arrow.damage = damage
    arrow.burn_damage = burn_damage
    arrow.burn_duration = burn_duration
    parent.add_child(arrow)
    arrow.global_position = origin
    arrow.body_entered.connect(_on_boss_arrow_hit)
    if _should_broadcast_visuals():
        _remote_visual_arrow.rpc(origin, direction.normalized(), burn_damage > 0)

@rpc("authority", "call_remote", "reliable")
func _remote_visual_arrow(origin: Vector2, direction: Vector2, is_fire: bool) -> void:
    var parent := get_parent()
    if parent == null:
        return
    var arrow := ARROW_SCENE.instantiate()
    arrow.direction = direction
    arrow.damage = 0
    arrow.is_visual_only = true
    parent.add_child(arrow)
    arrow.global_position = origin
    if is_fire:
        var visual := arrow.get_node_or_null("Visual") as Sprite2D
        if visual != null:
            visual.modulate = Color(1.0, 0.62, 0.32, 1.0)

func _should_broadcast_visuals() -> bool:
    return (
        BattleAuthority.is_authority
        and NetworkManager.is_network_active()
        and multiplayer.is_server()
    )

func _fire_arrows(
    direction: Vector2,
    count: int,
    spread: float,
    damage: int,
    burn_damage: int = 0,
    burn_duration: float = 0.0
) -> void:
    if not BattleAuthority.is_authority:
        return
    for index in count:
        var offset := (float(index) - float(count - 1) * 0.5) * spread
        _spawn_arrow(
            global_position + Vector2(0, -18),
            direction.rotated(offset),
            damage,
            burn_damage,
            burn_duration
        )
    AudioDirector.play_varied("bow_release", -6.0)

func _skill_summon_yellow_turban() -> void:
    _prepare_skill(0.85)
    var summon_count := 4 if _phase >= 2 else 3
    _spawn_circle_telegraph(
        global_position,
        150.0,
        0.85,
        Color(0.96, 0.82, 0.32, 0.55),
        Callable(self, "_spawn_yellow_turbans").bind(summon_count)
    )
    AudioDirector.play_varied("telegraph", -6.0)

func _spawn_yellow_turbans(count: int) -> void:
    for index in count:
        var angle := TAU * float(index) / float(maxi(count, 1))
        _spawn_boss_minion(
            "enemy",
            Vector2(cos(angle) * 110.0, -18.0),
            maxi(int(maximum_health * 0.09), 60),
            maxi(int(attack_damage * 0.45), 6),
            "yellow_turban",
            Color(1.0, 0.9, 0.55, 1.0)
        )

func _skill_thunder_strike() -> void:
    if not _ensure_target():
        return
    _prepare_skill(0.8)
    var center := target.global_position
    var damage := maxi(int(attack_damage * 0.9), 8)
    for offset in [Vector2(-95.0, 0.0), Vector2(95.0, 0.0)]:
        _spawn_circle_telegraph(
            center + offset,
            90.0,
            0.8,
            Color(0.85, 0.95, 1.0, 0.62),
            Callable(self, "_apply_circle_damage").bind(
                center + offset, 90.0, damage, 0, 0.0
            )
        )
    AudioDirector.play_varied("telegraph", -5.0)

func _skill_thunder_storm() -> void:
    if boss_id == "zhangjiao" and _phase >= 2:
        _skill_thunder_ritual()
        return
    if not _ensure_target():
        return
    _prepare_skill(0.85)
    var center := target.global_position
    var damage := maxi(attack_damage, 9)
    for index in 5:
        var angle := TAU * float(index) / 5.0
        var strike_center := center + Vector2(cos(angle) * 145.0, sin(angle) * 45.0)
        _spawn_circle_telegraph(
            strike_center,
            95.0,
            0.85,
            Color(0.72, 0.88, 1.0, 0.7),
            Callable(self, "_apply_circle_damage").bind(
                strike_center, 95.0, damage, 0, 0.0
            )
        )
    AudioDirector.play_varied("boss_roar", -8.0)

## 张角二阶段「雷法」：六枚符雷按顺时针顺序依次落下（读秒由短到长），
## 最后以目标脚下的大范围落雷收尾。顺序由 windup 错峰表达，玩家必须按
## 节奏换位，而不是站桩硬吃或只往一个方向退。
func _skill_thunder_ritual() -> void:
    if not _ensure_target():
        return
    var center := target.global_position
    var damage := maxi(int(float(attack_damage) * 0.8), 8)
    var count := 6
    var base_windup := 0.65
    var step := 0.24
    for index in count:
        var angle := -PI * 0.5 + TAU * float(index) / float(count)
        var point := center + Vector2(cos(angle) * 175.0, sin(angle) * 70.0)
        var windup := base_windup + float(index) * step
        _spawn_circle_telegraph(
            point, 74.0, windup, Color(0.62, 0.82, 1.0, 0.66),
            Callable(self, "_apply_circle_damage").bind(point, 74.0, damage, 0, 0.0)
        )
    var center_windup := base_windup + float(count) * step
    var center_damage := maxi(int(float(attack_damage) * 1.15), 10)
    _spawn_circle_telegraph(
        center, 130.0, center_windup, Color(0.78, 0.62, 1.0, 0.72),
        Callable(self, "_apply_circle_damage").bind(center, 130.0, center_damage, 0, 0.0)
    )
    _prepare_skill(center_windup)
    AudioDirector.play_varied("boss_roar", -6.0)

## 吕布二阶段「无双」起手：先以金圈预警，再进入三连冲锋。
func _skill_lvbu_unrivaled() -> void:
    if not _ensure_target():
        return
    var direction_x := _direction_to_target()
    _prepare_skill(0.72)
    _spawn_circle_telegraph(
        global_position + Vector2(0.0, -8.0), 150.0, 0.7,
        Color(1.0, 0.78, 0.25, 0.6),
        Callable(self, "_begin_unrivaled_chain").bind(direction_x)
    )
    AudioDirector.play_varied("boss_roar", -5.0)

func _begin_unrivaled_chain(direction_x: float = 0.0) -> void:
    if not BattleAuthority.is_authority or current_health <= 0:
        return
    _unrivaled_sweep_pending = true
    var dir_x := direction_x if direction_x != 0.0 else _direction_to_target()
    _prepare_skill(0.35)
    var damage := maxi(int(float(attack_damage) * 1.35), 10)
    _spawn_line_telegraph(
        global_position + Vector2(0, -10),
        Vector2(dir_x, 0.0), 500.0, 76.0, 0.42,
        Color(1.0, 0.5, 0.12, 0.62),
        Callable(self, "_begin_charge").bind(dir_x, damage, 2)
    )
    AudioDirector.play_varied("telegraph", -3.0)

func _skill_charge(chain_remaining: int = 0) -> void:
    var direction_x := _direction_to_target()
    var windup := 0.75
    var length := 460.0
    var thickness := 70.0
    var tint := Color(1.0, 0.22, 0.14, 0.5)
    var damage_scale := 1.25
    if boss_id == "lvbu" and _phase >= 2 and _unrivaled_sweep_pending:
        windup = 0.45
        length = 500.0
        thickness = 76.0
        tint = Color(1.0, 0.5, 0.12, 0.62)
        damage_scale = 1.35
    _prepare_skill(windup)
    var damage := maxi(int(float(attack_damage) * damage_scale), 10)
    _spawn_line_telegraph(
        global_position + Vector2(0, -10),
        Vector2(direction_x, 0.0),
        length,
        thickness,
        windup,
        tint,
        Callable(self, "_begin_charge").bind(direction_x, damage, chain_remaining)
    )
    AudioDirector.play_varied("telegraph", -4.0)

func _begin_charge(direction_x: float, damage: int, chain_remaining: int) -> void:
    if not BattleAuthority.is_authority or current_health <= 0:
        return
    _windup_timer = 0.0
    _charge_direction = direction_x
    _charge_damage = damage
    _charge_chain_remaining = maxi(chain_remaining, 0)
    _charge_timer = 0.5
    _is_charging = true
    _charge_hit_ids.clear()
    AudioDirector.play_varied("stagger", -4.0)

func _apply_charge_contact_damage() -> void:
    if not BattleAuthority.is_authority:
        return
    for player_node in get_tree().get_nodes_in_group("players"):
        if not _player_alive(player_node):
            continue
        var owner_id := _owner_id(player_node)
        if _charge_hit_ids.has(owner_id):
            continue
        var gap := absf(player_node.global_position.x - global_position.x)
        var depth_gap := absf(float(player_node.get("depth_offset")) - depth_offset)
        if gap <= 96.0 and depth_gap <= depth_attack_tolerance:
            _charge_hit_ids[owner_id] = true
            BattleAuthority.request_player_damage(owner_id, _charge_damage, global_position)
            _impact_hit(player_node.global_position)
            _shake_players(8.0)

func _attack() -> void:
    super._attack()
    if target == null or not is_instance_valid(target):
        return
    var gap := absf(target.global_position.x - global_position.x)
    var depth_gap := absf(float(target.get("depth_offset")) - depth_offset)
    if gap <= attack_range + 8.0 and depth_gap <= depth_attack_tolerance:
        _impact_hit(target.global_position, "crit")
        _shake_players(5.0)

func _finish_charge() -> void:
    var chain := _charge_chain_remaining
    _charge_chain_remaining = 0
    if chain > 0:
        _skill_charge(chain - 1)
        return
    if _unrivaled_sweep_pending and current_health > 0:
        _unrivaled_sweep_pending = false
        _skill_sweep_beam()

func _skill_shockwave(
    radius: float, damage_scale: float, windup: float, tint: Color
) -> void:
    _prepare_skill(windup)
    var damage := maxi(int(attack_damage * damage_scale), 8)
    _spawn_circle_telegraph(
        global_position,
        radius,
        windup,
        tint,
        Callable(self, "_apply_circle_damage").bind(global_position, radius, damage, 0, 0.0)
    )
    AudioDirector.play_varied("telegraph", -4.0)

func _skill_fire_volley(
    burn: bool, extra_arrows: int, windup: float, tint: Color
) -> void:
    if not _ensure_target():
        return
    _prepare_skill(windup)
    var direction := (target.global_position - global_position).normalized()
    if direction == Vector2.ZERO:
        direction = Vector2(_direction_to_target(), 0.0)
    var count := maxi(int(_config.get("ability_power", 3)), 3) + extra_arrows
    var damage := maxi(int(attack_damage * 0.55), 6)
    var burn_damage := maxi(int(attack_damage * 0.22), 3) if burn else 0
    var burn_duration := 2.5 if burn else 0.0
    _spawn_line_telegraph(
        global_position + Vector2(0, -10),
        direction,
        560.0,
        120.0,
        windup,
        tint,
        Callable(self, "_fire_arrows").bind(
            direction, count, 0.13, damage, burn_damage, burn_duration
        )
    )
    AudioDirector.play_varied("telegraph", -5.0)

func _skill_ignite_ground(
    count: int,
    windup: float,
    radius: float,
    ring_radius: float,
    damage_scale: float,
    burn_scale: float,
    tint: Color
) -> void:
    if not _ensure_target():
        return
    _prepare_skill(windup)
    var center := target.global_position
    var damage := maxi(int(attack_damage * damage_scale), 5)
    var burn_damage := maxi(int(attack_damage * burn_scale), 2)
    for index in count:
        var angle := TAU * float(index) / float(maxi(count, 1))
        var fire_center := center + Vector2(cos(angle) * ring_radius, sin(angle) * 46.0)
        _spawn_circle_telegraph(
            fire_center,
            radius,
            windup,
            tint,
            Callable(self, "_apply_circle_damage").bind(
                fire_center, radius, damage, burn_damage, 2.5
            )
        )
    AudioDirector.play_varied("telegraph", -5.0)

func _skill_blink_strike() -> void:
    if not _ensure_target():
        return
    _prepare_skill(0.85)
    var destination := target.global_position + Vector2(
        -_direction_to_target() * 140.0, -20.0
    )
    var damage := maxi(int(attack_damage * 0.9), 8)
    _spawn_circle_telegraph(
        destination,
        105.0,
        0.85,
        Color(0.62, 0.4, 1.0, 0.58),
        Callable(self, "_blink_and_damage").bind(destination, damage)
    )
    AudioDirector.play_varied("telegraph", -5.0)

func _blink_and_damage(destination: Vector2, damage: int) -> void:
    if not BattleAuthority.is_authority or current_health <= 0:
        return
    _spawn_afterimage(global_position)
    global_position = destination
    _spawn_afterimage(global_position)
    _apply_circle_damage(destination, 115.0, damage, 0, 0.0)
    AudioDirector.play_varied("telegraph", -2.0)

func _skill_multi_blink(count: int) -> void:
    if not _ensure_target():
        return
    var center := target.global_position
    var damage := maxi(int(attack_damage * 0.85), 8)
    var last_windup := 0.6
    for index in count:
        var angle := TAU * float(index) / float(maxi(count, 1)) + PI * 0.25
        var destination := center + Vector2(cos(angle) * 155.0, sin(angle) * 44.0)
        var windup := 0.6 + float(index) * 0.12
        last_windup = windup
        _spawn_circle_telegraph(
            destination,
            95.0,
            windup,
            Color(0.62, 0.4, 1.0, 0.62),
            Callable(self, "_blink_and_damage").bind(destination, damage)
        )
    _prepare_skill(last_windup)
    AudioDirector.play_varied("boss_roar", -9.0)

func _skill_formation_slow() -> void:
    if not _ensure_target():
        return
    _prepare_skill(0.9)
    var center := target.global_position
    _spawn_circle_telegraph(
        center,
        285.0,
        0.9,
        Color(0.25, 0.85, 0.95, 0.55),
        Callable(self, "_apply_formation_slow").bind(center, 285.0)
    )
    AudioDirector.play_varied("telegraph", -5.0)

func _apply_formation_slow(center: Vector2, radius: float) -> void:
    if not BattleAuthority.is_authority:
        return
    var damage := maxi(int(attack_damage * 0.3), 4)
    for player_node in get_tree().get_nodes_in_group("players"):
        if not _player_alive(player_node):
            continue
        if player_node.global_position.distance_to(center) > radius:
            continue
        BattleAuthority.request_enemy_slow(player_node, 0.45, 2.0)
        BattleAuthority.request_player_damage(
            _owner_id(player_node), damage, center
        )
        _impact_hit(player_node.global_position, "crit")
    AudioDirector.play_varied("hit_flesh", -9.0)

func _skill_summon_beasts() -> void:
    _prepare_skill(0.9)
    var beast_count := 3 if _phase >= 2 else 2
    _spawn_circle_telegraph(
        global_position,
        155.0,
        0.9,
        Color(0.42, 0.82, 0.36, 0.55),
        Callable(self, "_spawn_beasts").bind(beast_count, false)
    )
    AudioDirector.play_varied("telegraph", -6.0)

func _spawn_beasts(count: int, enrage: bool) -> void:
    for index in count:
        var angle := TAU * float(index) / float(maxi(count, 1))
        _spawn_boss_minion(
            "beast",
            Vector2(cos(angle) * 120.0, -18.0),
            maxi(int(maximum_health * 0.2), 90),
            maxi(int(attack_damage * 0.65), 8),
            "war_beast",
            Color(1.0, 0.9, 0.72, 1.0)
        )
    if enrage and not _fury_buffed:
        _fury_buffed = true
        for enemy_node in get_tree().get_nodes_in_group("enemies"):
            if enemy_node == self or not is_instance_valid(enemy_node):
                continue
            if enemy_node.global_position.distance_to(global_position) > 420.0:
                continue
            if "move_speed" in enemy_node:
                enemy_node.move_speed *= 1.25

func _skill_beast_fury() -> void:
    _prepare_skill(0.9)
    _spawn_circle_telegraph(
        global_position,
        180.0,
        0.9,
        Color(0.4, 0.9, 0.32, 0.62),
        Callable(self, "_spawn_beasts").bind(3, true)
    )
    AudioDirector.play_varied("boss_roar", -8.0)

func _skill_illusion_volley(double_illusions: bool) -> void:
    if not _ensure_target():
        return
    _prepare_skill(0.7)
    var direction := (target.global_position - global_position).normalized()
    if direction == Vector2.ZERO:
        direction = Vector2(_direction_to_target(), 0.0)
    _spawn_line_telegraph(
        global_position + Vector2(0, -10),
        direction,
        540.0,
        115.0,
        0.7,
        Color(0.35, 0.9, 0.95, 0.55),
        Callable(self, "_fire_illusion_arrows").bind(direction, double_illusions)
    )
    AudioDirector.play_varied("telegraph", -5.0)

func _fire_illusion_arrows(direction: Vector2, double_illusions: bool) -> void:
    if not BattleAuthority.is_authority:
        return
    var offsets: Array[float] = [-150.0, 150.0]
    if double_illusions:
        offsets = [-230.0, -95.0, 95.0, 230.0]
    for offset in offsets:
        _spawn_illusion(Vector2(offset, 0.0))
        _spawn_arrow(
            global_position + Vector2(offset, -18.0),
            direction,
            maxi(int(attack_damage * 0.35), 5)
        )
    _fire_arrows(
        direction,
        3 if not double_illusions else 5,
        0.12,
        maxi(int(attack_damage * 0.4), 5)
    )

func _skill_mirror_blink() -> void:
    if not _ensure_target():
        return
    _prepare_skill(0.8)
    var destination := target.global_position + Vector2(
        _direction_to_target() * 130.0, -18.0
    )
    _spawn_circle_telegraph(
        destination,
        100.0,
        0.8,
        Color(0.95, 0.4, 0.95, 0.6),
        Callable(self, "_mirror_blink_finish").bind(destination)
    )
    AudioDirector.play_varied("telegraph", -5.0)

func _mirror_blink_finish(destination: Vector2) -> void:
    if not BattleAuthority.is_authority or current_health <= 0:
        return
    _spawn_afterimage(global_position)
    global_position = destination
    _spawn_illusion(Vector2(-85.0, 0.0))
    _spawn_illusion(Vector2(85.0, 0.0))
    _fire_arrows(
        Vector2(_direction_to_target(), 0.0),
        3,
        0.14,
        maxi(int(attack_damage * 0.42), 5)
    )
    AudioDirector.play_varied("telegraph", -2.0)

func _skill_summon_archers() -> void:
    _prepare_skill(0.85)
    _spawn_circle_telegraph(
        global_position,
        145.0,
        0.85,
        Color(0.4, 0.9, 0.7, 0.55),
        Callable(self, "_spawn_archers").bind(2)
    )
    AudioDirector.play_varied("telegraph", -6.0)

func _spawn_archers(count: int) -> void:
    for index in count:
        var side := -1.0 if index % 2 == 0 else 1.0
        _spawn_boss_minion(
            "archer",
            Vector2(side * 110.0, -18.0),
            maxi(int(maximum_health * 0.1), 55),
            maxi(int(attack_damage * 0.5), 7),
            "archer_yellow",
            Color(1.0, 0.92, 0.7, 1.0)
        )

## Line-shaped authority damage. Circle telegraphs cover ground slams; beams
## and sweeps need a capsule test or a wide rectangle would hit players standing
## far off to the side of the painted line.
func _apply_line_damage(
    origin: Vector2,
    direction: Vector2,
    length: float,
    thickness: float,
    damage: int,
    slow_amount: float = 0.0,
    slow_duration: float = 0.0
) -> void:
    if not BattleAuthority.is_authority:
        return
    var dir := direction.normalized()
    if dir == Vector2.ZERO:
        return
    var hit_count := 0
    for player_node in get_tree().get_nodes_in_group("players"):
        if not _player_alive(player_node):
            continue
        var offset: Vector2 = player_node.global_position - origin
        var along := clampf(offset.dot(dir), 0.0, length)
        var closest := origin + dir * along
        if player_node.global_position.distance_to(closest) > thickness * 0.5:
            continue
        BattleAuthority.request_player_damage(_owner_id(player_node), damage, origin)
        if slow_amount > 0.0 and slow_duration > 0.0:
            BattleAuthority.request_enemy_slow(player_node, slow_amount, slow_duration)
        _impact_hit(player_node.global_position)
        hit_count += 1
    if hit_count > 0:
        _shake_players(7.0)

## Zhangjiao / Zhurong: meteors land on a staggered grid so the safe gaps keep
## moving instead of letting the party stand still in one corner.
func _skill_meteor_barrage() -> void:
    if not _ensure_target():
        return
    var center := target.global_position
    var damage := maxi(int(attack_damage * 0.75), 7)
    var burn_damage := maxi(int(attack_damage * 0.2), 2)
    var last_windup := 0.6
    for index in 5:
        var angle := TAU * float(index) / 5.0 + 0.35
        var radius := 120.0 if index % 2 == 0 else 205.0
        var drop := center + Vector2(cos(angle) * radius, sin(angle) * 42.0)
        var windup := 0.6 + float(index) * 0.14
        last_windup = windup
        _spawn_circle_telegraph(
            drop,
            82.0,
            windup,
            Color(1.0, 0.62, 0.2, 0.6),
            Callable(self, "_apply_circle_damage").bind(
                drop, 82.0, damage, burn_damage, 2.0
            )
        )
    _prepare_skill(last_windup)
    AudioDirector.play_varied("telegraph", -5.0)

## Wenchou / Zuoci: two volleys converge from both sides of the arena, so the
## party has to move out of the middle rather than just dodge one line.
func _skill_crossfire() -> void:
    if not _ensure_target():
        return
    _prepare_skill(0.8)
    var center := target.global_position
    var direction := Vector2(_direction_to_target(), 0.0)
    var damage := maxi(int(attack_damage * 0.5), 6)
    for side in [-1.0, 1.0]:
        var origin := center + Vector2(side * 430.0, -30.0)
        _spawn_line_telegraph(
            origin,
            Vector2(-side, 0.0),
            880.0,
            90.0,
            0.8,
            Color(0.55, 0.85, 1.0, 0.5),
            Callable(self, "_fire_crossfire_arrows").bind(
                origin, Vector2(-side, 0.0), damage
            )
        )
    AudioDirector.play_varied("telegraph", -5.0)

func _fire_crossfire_arrows(origin: Vector2, direction: Vector2, damage: int) -> void:
    if not BattleAuthority.is_authority:
        return
    for index in 3:
        var offset := (float(index) - 1.0) * 0.08
        _spawn_arrow(origin, direction.rotated(offset), damage)

## A ring of ground pillars: the centre stays safe for a beat, then the ring
## closes in, forcing the party to commit to a side instead of turtling.
func _skill_pillar_ring() -> void:
    _prepare_skill(0.9)
    var damage := maxi(int(attack_damage * 0.7), 7)
    var count := 8
    for index in count:
        var angle := TAU * float(index) / float(count)
        var pillar := global_position + Vector2(cos(angle) * 190.0, sin(angle) * 60.0)
        _spawn_circle_telegraph(
            pillar,
            70.0,
            0.9,
            Color(0.72, 0.5, 1.0, 0.55),
            Callable(self, "_apply_circle_damage").bind(pillar, 70.0, damage, 0, 0.0)
        )
    AudioDirector.play_varied("boss_roar", -9.0)

## Ground spikes that march from the boss toward the target in sequence. The
## stagger means the safe play is to sidestep, not to backpedal: the last ring
## lands where a retreating player would end up.
func _skill_spike_wave() -> void:
    if not _ensure_target():
        return
    var direction := Vector2(_direction_to_target(), 0.0)
    var start := global_position + Vector2(0.0, 12.0)
    var damage := maxi(int(attack_damage * 0.72), 7)
    var last_windup := 0.7
    var steps := 5 if _phase < 2 else 6
    for index in steps:
        var center := start + direction * (110.0 + float(index) * 118.0)
        center.y = clampf(center.y + sin(float(index) * 1.1) * 34.0, 470.0, 700.0)
        var windup := 0.7 + float(index) * 0.16
        last_windup = windup
        _spawn_circle_telegraph(
            center,
            86.0,
            windup,
            Color(0.95, 0.72, 0.28, 0.55),
            Callable(self, "_apply_circle_damage").bind(center, 86.0, damage, 0, 0.0)
        )
    _prepare_skill(last_windup)
    AudioDirector.play_varied("boss_roar", -9.0)

## Radial arrow volley: fires outward in a ring so the player has to read the
## gap instead of dodging a single aimed line.
func _skill_ring_barrage() -> void:
    _prepare_skill(0.85)
    var tint := (
        Color(0.55, 0.78, 1.0, 0.5)
        if boss_id == "wenchou" or boss_id == "simayi"
        else Color(1.0, 0.58, 0.12, 0.5)
    )
    _spawn_circle_telegraph(
        global_position,
        240.0,
        0.85,
        tint,
        Callable(self, "_fire_ring_barrage")
    )
    AudioDirector.play_varied("telegraph", -5.0)

func _fire_ring_barrage() -> void:
    if not BattleAuthority.is_authority:
        return
    var count := 10 if _phase < 2 else 14
    var damage := maxi(int(attack_damage * 0.45), 5)
    var burn := 0
    var burn_time := 0.0
    if boss_id == "zhurong" or boss_id == "zhouyu":
        burn = maxi(int(attack_damage * 0.18), 2)
        burn_time = 2.0
    var origin := global_position + Vector2(0.0, -18.0)
    for index in count:
        var angle := TAU * float(index) / float(count) + 0.2
        _spawn_arrow(origin, Vector2(cos(angle), sin(angle) * 0.55), damage, burn, burn_time)
    AudioDirector.play_varied("bow_release", -5.0)

## A wide frontal sweep with a long wind-up: readable enough to jump or walk
## behind the boss, punishing enough that standing in front is not an option.
func _skill_sweep_beam() -> void:
    if not _ensure_target():
        return
    var direction := Vector2(_direction_to_target(), 0.0)
    var windup := 0.85
    var beam_length := 620.0
    var beam_thickness := 150.0
    var damage_scale := 1.0
    var tint := Color(0.45, 0.9, 1.0, 0.5)
    if boss_id == "lvbu" and _phase >= 2:
        windup = 0.78
        beam_length = 680.0
        beam_thickness = 170.0
        damage_scale = 1.15
        tint = Color(1.0, 0.32, 0.12, 0.62)
    _prepare_skill(windup)
    var damage := maxi(int(float(attack_damage) * damage_scale), 9)
    _spawn_line_telegraph(
        global_position + Vector2(0, -20),
        direction,
        beam_length,
        beam_thickness,
        windup,
        tint,
        Callable(self, "_apply_line_damage").bind(
            global_position + Vector2(0, -20), direction, beam_length, beam_thickness, damage
        )
    )
    AudioDirector.play_varied("telegraph", -4.0)

## Short lunge that drags the target: damage plus a heavy slow so the follow-up
## swing lands unless the player dashes out.
func _skill_grab_lunge() -> void:
    if not _ensure_target():
        return
    _prepare_skill(0.6)
    var direction := Vector2(_direction_to_target(), 0.0)
    var damage := maxi(int(attack_damage * 0.85), 8)
    _spawn_line_telegraph(
        global_position + Vector2(0, -10),
        direction,
        210.0,
        90.0,
        0.6,
        Color(1.0, 0.35, 0.2, 0.55),
        Callable(self, "_finish_grab_lunge").bind(direction, damage)
    )
    AudioDirector.play_varied("telegraph", -4.0)

func _finish_grab_lunge(direction: Vector2, damage: int) -> void:
    if not BattleAuthority.is_authority or current_health <= 0:
        return
    global_position.x += direction.x * 120.0
    _apply_line_damage(
        global_position + Vector2(0, -10), direction, 190.0, 96.0, damage, 0.55, 1.6
    )
    AudioDirector.play_varied("stagger", -4.0)

func _skill_pincer_volley() -> void:
    if not _ensure_target():
        return
    _prepare_skill(0.7)
    var direction := (target.global_position - global_position).normalized()
    if direction == Vector2.ZERO:
        direction = Vector2(_direction_to_target(), 0.0)
    _spawn_line_telegraph(
        global_position + Vector2(0, -10),
        direction,
        560.0,
        140.0,
        0.7,
        Color(0.45, 0.8, 1.0, 0.55),
        Callable(self, "_fire_pincer_arrows").bind(direction)
    )
    AudioDirector.play_varied("telegraph", -5.0)

func _fire_pincer_arrows(direction: Vector2) -> void:
    if not BattleAuthority.is_authority:
        return
    var damage := maxi(int(attack_damage * 0.5), 6)
    _fire_arrows(direction, 3, 0.15, damage)
    for side in [-1.0, 1.0]:
        _spawn_arrow(
            global_position + Vector2(side * 165.0, -18.0),
            direction.rotated(side * 0.1),
            damage
        )

## Zhangjiao / Zuoci: a bolt that hops between the nearest players. Four
## travellers have to spread out instead of stacking behind one shield, and the
## damage is low enough per hop that it reads as "move apart", not "wipe".
func _skill_chain_bolt() -> void:
    if not _ensure_target():
        return
    _prepare_skill(0.75)
    var origin := global_position + Vector2(0.0, -18.0)
    _spawn_line_telegraph(
        origin,
        Vector2(_direction_to_target(), 0.0),
        520.0,
        90.0,
        0.75,
        Color(0.6, 0.9, 1.0, 0.55),
        Callable(self, "_fire_chain_bolt").bind(origin)
    )
    AudioDirector.play_varied("telegraph", -5.0)

func _fire_chain_bolt(origin: Vector2) -> void:
    if not BattleAuthority.is_authority or current_health <= 0:
        return
    var damage := maxi(int(attack_damage * 0.4), 5)
    var victims: Array = []
    for player_node in get_tree().get_nodes_in_group("players"):
        if _player_alive(player_node):
            victims.append(player_node)
    if victims.is_empty():
        return
    var from := origin
    var hops := mini(victims.size(), 3 if _phase < 2 else 4)
    var used := {}
    for _hop in hops:
        var best: Node = null
        var best_distance := INF
        for player_node in victims:
            if used.has(player_node):
                continue
            var distance: float = from.distance_to(player_node.global_position)
            if distance < best_distance and distance <= 460.0:
                best = player_node
                best_distance = distance
        if best == null:
            break
        used[best] = true
        _spawn_arrow(
            from,
            (best.global_position - from).normalized(),
            damage
        )
        _impact_hit(best.global_position, "crit")
        from = best.global_position
    AudioDirector.play_varied("telegraph", -2.0)

## Menghuo / Zhurong: leap onto the target with a small landing shockwave. The
## jump is telegraphed at the destination, so backing off or rolling through the
## boss both work; standing still does not.
func _skill_pounce_slam() -> void:
    if not _ensure_target():
        return
    _prepare_skill(0.75)
    var destination := target.global_position + Vector2(0.0, -12.0)
    var damage := maxi(int(attack_damage * 0.9), 8)
    _spawn_circle_telegraph(
        destination,
        120.0,
        0.75,
        Color(1.0, 0.5, 0.22, 0.58),
        Callable(self, "_finish_pounce_slam").bind(destination, damage)
    )
    AudioDirector.play_varied("boss_roar", -8.0)

func _finish_pounce_slam(destination: Vector2, damage: int) -> void:
    if not BattleAuthority.is_authority or current_health <= 0:
        return
    _spawn_afterimage(global_position)
    global_position = destination + Vector2(0.0, -6.0)
    _spawn_afterimage(global_position)
    _apply_circle_damage(destination, 135.0, damage)
    var parent := get_parent()
    if parent != null:
        VfxDirector.impact(parent, destination, "crit")
    _shake_players(11.0)
    AudioDirector.play_varied("stagger", -3.0)

## Lvbu / Yanliang: slam that cracks the ground into two half-rings, leaving the
## near side and the far side safe for one beat. Punishes the obvious "back up
## from the first ring" reflex.
func _skill_quake_split() -> void:
    _prepare_skill(0.9)
    var damage := maxi(int(attack_damage * 0.65), 7)
    var front := global_position + Vector2(facing * 175.0, 30.0)
    var back := global_position - Vector2(facing * 175.0, -30.0)
    _spawn_circle_telegraph(
        front,
        105.0,
        0.9,
        Color(0.95, 0.78, 0.35, 0.58),
        Callable(self, "_apply_circle_damage").bind(front, 105.0, damage, 0, 0.0)
    )
    _spawn_circle_telegraph(
        back,
        105.0,
        1.05,
        Color(0.95, 0.78, 0.35, 0.58),
        Callable(self, "_apply_circle_damage").bind(back, 105.0, damage, 0, 0.0)
    )
    AudioDirector.play_varied("boss_roar", -9.0)

## Zhouyu: a wall of water that travels across the arena in one direction. It
## is slow but tall, so the answer is to roll through it or jump the timing, not
## to outrun it.
func _skill_tidal_sweep() -> void:
    _prepare_skill(0.85)
    var direction := Vector2(facing, 0.0)
    var damage := maxi(int(attack_damage * 0.7), 7)
    _spawn_line_telegraph(
        global_position + Vector2(0.0, -10.0),
        direction,
        900.0,
        150.0,
        0.85,
        Color(0.35, 0.72, 1.0, 0.55),
        Callable(self, "_finish_tidal_sweep").bind(direction, damage)
    )
    AudioDirector.play_varied("telegraph", -4.0)

func _finish_tidal_sweep(direction: Vector2, damage: int) -> void:
    if not BattleAuthority.is_authority or current_health <= 0:
        return
    var start := global_position + Vector2(0.0, -10.0)
    _apply_line_damage(start, direction, 900.0, 150.0, damage, 0.45, 2.0)
    var parent := get_parent()
    if parent == null:
        return
    for index in 4:
        var splash := start + direction * (110.0 + float(index) * 210.0)
        VfxDirector.impact(parent, splash, "hit")

## Simayi / Zuoci: brands the ground under every player, then detonates all of
## it a beat later. The mark follows the player only while it is being placed,
## so moving after the cast is the counter.
func _skill_blood_mark() -> void:
    if not _ensure_target():
        return
    _prepare_skill(1.1)
    var damage := maxi(int(attack_damage * 0.6), 7)
    var count := 0
    for player_node in get_tree().get_nodes_in_group("players"):
        if not _player_alive(player_node):
            continue
        count += 1
        var mark: Vector2 = player_node.global_position
        _spawn_circle_telegraph(
            mark,
            95.0,
            1.1,
            Color(0.85, 0.18, 0.3, 0.6),
            Callable(self, "_apply_circle_damage").bind(mark, 95.0, damage, 0, 0.0)
        )
    if count == 0:
        _spawn_circle_telegraph(
            global_position + Vector2(facing * 130.0, 20.0),
            95.0,
            1.1,
            Color(0.85, 0.18, 0.3, 0.6),
            Callable(self, "_apply_circle_damage").bind(
                global_position + Vector2(facing * 130.0, 20.0), 95.0, damage, 0, 0.0
            )
        )
    AudioDirector.play_varied("boss_roar", -9.0)

## Yanliang Wenchou / Menghuo: calls two shield bearers that body-block the lane
## while the boss keeps pressure. Killing the boss is faster than clearing them,
## so it is a tempo tax rather than a wall.
func _skill_summon_guardians() -> void:
    _prepare_skill(0.85)
    var count := 2 if _phase < 2 else 3
    _spawn_circle_telegraph(
        global_position,
        165.0,
        0.85,
        Color(0.6, 0.72, 0.95, 0.55),
        Callable(self, "_spawn_guardians").bind(count)
    )
    AudioDirector.play_varied("telegraph", -6.0)

func _spawn_guardians(count: int) -> void:
    for index in count:
        var side := -1.0 if index % 2 == 0 else 1.0
        _spawn_boss_minion(
            "shieldman",
            Vector2(side * (110.0 + float(index) * 40.0), 0.0),
            maxi(int(maximum_health * 0.16), 80),
            maxi(int(attack_damage * 0.45), 6),
            "shield_guardian",
            Color(0.78, 0.86, 1.0, 1.0)
        )

func _spawn_boss_minion(
    kind: String,
    offset: Vector2,
    minion_health: int,
    minion_damage: int,
    enemy_id: String,
    tint: Color
) -> void:
    if not BattleAuthority.is_authority:
        return
    _create_minion(kind, offset, minion_health, minion_damage, enemy_id, tint)
    if NetworkManager.is_network_active() and multiplayer.is_server():
        _spawn_minion_remote.rpc(
            kind, offset, minion_health, minion_damage, enemy_id, tint
        )

@rpc("authority", "call_remote", "reliable")
func _spawn_minion_remote(
    kind: String,
    offset: Vector2,
    minion_health: int,
    minion_damage: int,
    enemy_id: String,
    tint: Color
) -> void:
    _create_minion(kind, offset, minion_health, minion_damage, enemy_id, tint)

func _create_minion(
    kind: String,
    offset: Vector2,
    minion_health: int,
    minion_damage: int,
    enemy_id: String,
    tint: Color
) -> Node:
    var parent := get_parent()
    if parent == null:
        return null
    var scene := _resolve_minion_scene(kind)
    var minion := scene.instantiate()
    _minion_serial += 1
    minion.name = "BossMinion_%s_%d" % [boss_id, _minion_serial]
    minion.set_meta("enemy_id", enemy_id)
    if "maximum_health" in minion:
        minion.set("maximum_health", minion_health)
        minion.set("current_health", minion_health)
    if "attack_damage" in minion:
        minion.set("attack_damage", minion_damage)
    if "coin_count" in minion:
        minion.set("coin_count", 0)
    if "art_tint" in minion:
        minion.set("art_tint", tint)
    if enemy_id == "yellow_turban" and "art_id" in minion:
        minion.set("art_id", "infantry_yellow")
    parent.add_child(minion)
    if minion is Node2D:
        (minion as Node2D).global_position = global_position + offset
    return minion

func _resolve_minion_scene(kind: String) -> PackedScene:
    if kind == "archer":
        return ARCHER_SCENE
    if kind == "shieldman":
        return SHIELDMAN_SCENE
    if kind == "beast" and ResourceLoader.exists(BEAST_SCENE_PATH):
        var beast_scene := load(BEAST_SCENE_PATH)
        if beast_scene is PackedScene:
            return beast_scene as PackedScene
    return ENEMY_SCENE

func _spawn_illusion(offset: Vector2) -> void:
    var art := get_node_or_null("Sprite2D") as Sprite2D
    if art == null or art.texture == null:
        return
    var clone := Sprite2D.new()
    clone.texture = art.texture
    clone.hframes = art.hframes
    clone.vframes = art.vframes
    clone.frame = art.frame
    clone.flip_h = art.flip_h
    clone.scale = art.scale
    clone.position = art.position + offset
    clone.modulate = Color(0.66, 0.86, 1.0, 0.7)
    clone.z_index = z_index
    add_child(clone)
    var tween := create_tween()
    tween.tween_property(clone, "modulate:a", 0.0, 1.1)
    tween.tween_callback(clone.queue_free)

func _spawn_afterimage(origin: Vector2) -> void:
    var art := get_node_or_null("Sprite2D") as Sprite2D
    if art == null or art.texture == null or get_parent() == null:
        return
    var clone := Sprite2D.new()
    clone.texture = art.texture
    clone.hframes = art.hframes
    clone.vframes = art.vframes
    clone.frame = art.frame
    clone.flip_h = art.flip_h
    clone.scale = art.scale
    clone.modulate = Color(0.42, 0.28, 0.72, 0.55)
    clone.z_index = z_index
    get_parent().add_child(clone)
    clone.global_position = origin
    var tween := create_tween()
    tween.tween_property(clone, "modulate:a", 0.0, 0.38)
    tween.tween_callback(clone.queue_free)

func _check_phase_from_health() -> void:
    if _phase >= 2 or current_health <= 0 or maximum_health <= 0:
        return
    var ratio := float(current_health) / float(maximum_health)
    if ratio <= phase_threshold:
        _enter_phase_two()

func _enter_phase_two(visual_only: bool = false) -> void:
    _phase = 2
    _skill_index = 0
    _phase_flash_timer = PHASE_FLASH_DURATION
    queue_redraw()
    if not visual_only:
        move_speed *= 1.1
        attack_damage = maxi(
            int(float(attack_damage) * float(BalanceConfig.BOSS_PHASE["damage_multiplier"])),
            attack_damage
        )
        skill_interval = maxf(
            skill_interval * float(BalanceConfig.BOSS_PHASE["skill_interval_multiplier"]),
            MIN_SKILL_INTERVAL
        )
    _ability_timer = maxf(minf(_ability_timer, 2.0), MIN_SKILL_INTERVAL)
    if sprite != null:
        _base_modulate = _base_modulate * PHASE_TINT
        sprite.modulate = _base_modulate
    var visual_node := get_node_or_null("Visual") as Polygon2D
    if visual_node != null:
        visual_node.color = visual_node.color.lerp(Color(1.0, 0.32, 0.28), 0.4)
    var label := get_node_or_null("NameLabel") as Label
    if label != null:
        label.modulate = Color(1.0, 0.72, 0.48, 1.0)
        if boss_id == "lvbu" and not label.text.contains("无双"):
            label.text += " · 无双"
        elif boss_id == "zhangjiao" and not label.text.contains("雷法"):
            label.text += " · 雷法"
    if not visual_only:
        if boss_id == "lvbu":
            _unrivaled_next = true
            _unrivaled_sweep_pending = false
            _ability_timer = maxf(minf(skill_interval * 0.45, 1.3), 0.8)
        elif boss_id == "zhangjiao":
            _ritual_next = true
            _ability_timer = maxf(minf(skill_interval * 0.45, 1.3), 0.8)
    var start_scale := scale
    var tween := create_tween()
    tween.tween_property(self, "scale", start_scale * 1.12, 0.12)
    tween.tween_property(self, "scale", start_scale, 0.18)
    var parent := get_parent()
    if parent != null:
        var burst := CRIT_SHOCKWAVE.instantiate()
        parent.add_child(burst)
        if burst is Node2D:
            (burst as Node2D).global_position = global_position
    _spawn_screen_flash(Color(1.0, 0.86, 0.62))
    AudioDirector.play("boss_roar", -2.0)
    InputSetup.vibrate(0.8, 1.0, 0.3)
    _shake_players(12.0)
    boss_phase_changed.emit(2)

func _spawn_screen_flash(tint: Color) -> void:
    var host := get_tree().current_scene
    if host == null:
        host = get_parent()
    if host == null:
        return
    var layer := CanvasLayer.new()
    layer.layer = 95
    var rect := ColorRect.new()
    rect.color = Color(tint.r, tint.g, tint.b, 0.32)
    rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(rect)
    rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.add_child(layer)
    var tween := create_tween()
    tween.tween_property(rect, "color:a", 0.0, PHASE_FLASH_DURATION)
    tween.tween_callback(layer.queue_free)

func receive_authority_damage(amount: int, source_position: Vector2) -> void:
    var was_alive := current_health > 0
    super.receive_authority_damage(amount, source_position)
    if was_alive and current_health > 0:
        _check_phase_from_health()
    if was_alive and current_health <= 0:
        _spawn_relic_reward()
        boss_defeated.emit()

## Bosses are the only source of relics. Prefer the boss's own signature relic
## so each kill has a readable payoff, then fall back to any unclaimed relic
## so the drop is still a real upgrade instead of a duplicate pickup.
func _spawn_relic_reward() -> void:
    if not BattleAuthority.is_authority:
        return
    var preferred: Array = []
    var config: Dictionary = BossDatabase.get_boss(boss_id)
    var signature := str(config.get("relic", ""))
    if signature != "":
        preferred.append(signature)
    var relic := ItemDatabase.get_unclaimed_relic_prefer(preferred, _owned_item_ids())
    if relic.is_empty():
        return
    var pickup := ITEM_PICKUP_SCENE.instantiate()
    get_parent().add_child(pickup)
    pickup.global_position = global_position + Vector2(0.0, -20.0)
    pickup.set("item", relic)

## Collects every item id currently held by any player so the relic roll can skip
## duplicates.
func _owned_item_ids() -> Array:
    var owned: Array = []
    for player in get_tree().get_nodes_in_group("players"):
        var runtime: Node = player.get("item_runtime")
        if runtime == null:
            continue
        if runtime.has_method("get_owned_item_ids"):
            owned.append_array(runtime.get_owned_item_ids())
    return owned
