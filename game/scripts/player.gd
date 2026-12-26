extends CharacterBody2D

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const ItemRuntime := preload("res://game/scripts/combat/item_runtime.gd")
const HexRuntime := preload("res://game/scripts/combat/hex_runtime.gd")
const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const LightingPipeline := preload("res://game/scripts/environment/lighting_pipeline.gd")
const GuanyuSkills := preload("res://game/scripts/characters/skills/guanyu_skills.gd")
const ZhaoyunSkills := preload("res://game/scripts/characters/skills/zhaoyun_skills.gd")
const ZhangfeiSkills := preload("res://game/scripts/characters/skills/zhangfei_skills.gd")
const HuangzhongSkills := preload("res://game/scripts/characters/skills/huangzhong_skills.gd")
const ZhugeliangSkills := preload("res://game/scripts/characters/skills/zhugeliang_skills.gd")
const HuaxiongSkills := preload("res://game/scripts/characters/skills/huaxiong_skills.gd")

const SKILL_SCRIPTS := {
    "guanyu": GuanyuSkills,
    "zhaoyun": ZhaoyunSkills,
    "zhangfei": ZhangfeiSkills,
    "huangzhong": HuangzhongSkills,
    "zhugeliang": ZhugeliangSkills,
    "huaxiong": HuaxiongSkills,
}
const HitStopRestorer := preload("res://game/scripts/combat/hit_stop_restorer.gd")
const SKILL_SLOT_COUNT := 4
const SKILL_SLOT_ACTIONS := ["skill_1", "skill_2", "skill_3", "skill_4"]

## Fall rescue is measured against the floor the hero is standing in, not a
## fixed world Y: branch rooms sit on a vertical grid (RoomGraph offsets them by
## whole 900px bands), so a fixed line treats every room below the entry room as
## a bottomless pit and teleports the hero upward on every physics frame, which
## reads as endless bouncing. Numbers keep the legacy room's exact thresholds.
const FLOOR_WORLD_Y_FALLBACK := 670.0
const FALL_RESCUE_BELOW_FLOOR := 190.0
const FALL_RESCUE_LIFT := 110.0

## How far one unit of depth_offset shifts the sprite/shadow on screen. Shared
## by the visual offset, the attack area and hit-depth maths so they never drift.
## 0.82 over a +/-190 band gives a ~310px walkable strip, which reads as a real
## room instead of a single lane.
const DEPTH_Y_SCALE := 0.82
## Melee only connects when the attacker and target stand within this many
## depth units of each other. Wide enough to feel forgiving, tight enough that
## walking to another lane actually dodges a swing.
const DEPTH_HIT_TOLERANCE := 70.0
## A slightly tighter camera so heroes read at the same scale as the reference
## co-op action games instead of looking like tiny board pieces.
const CAMERA_ZOOM_MULTIPLIER := 1.12
## Heroes were drawn at 150px tall inside a 1080p frame, which read as a board
## piece. 200 puts the character at roughly a quarter of the screen height,
## matching the reference co-op brawlers, while staying clear of the HUD.
const HERO_DISPLAY_HEIGHT := 200.0
## Keeps the walk line around 65% of the frame height: high enough that the
## front depth lane still clears the HUD card, low enough to leave sky for the
## painted backdrop.
const CAMERA_VERTICAL_BIAS := 0.0
## Co-op brawlers pull the frame back as the fight widens. Without it three
## enemies converging from both sides leave the player unable to see who is
## winding up, which is what makes a crowd read as noise instead of a fight.
const CROWD_ZOOM_RADIUS := 520.0
const CROWD_ZOOM_STEPS := [1.0, 0.94, 0.88, 0.82]
const CROWD_ZOOM_LERP := 2.4
const JUMP_BUFFER_TIME := 0.12
const COYOTE_TIME := 0.10
const ATTACK_BUFFER_TIME := 0.18
const DASH_BUFFER_TIME := 0.15
## Rolling through a committed enemy swing opens a short counter window.
const COUNTER_WINDOW := 0.7
const COUNTER_DAMAGE_MULTIPLIER := 1.4

signal health_changed(current: int, maximum: int)
signal shield_changed(current: int)
signal died
signal gold_changed(current: int)
signal item_acquired(item_id: String, item_name: String)
signal rage_changed(current: int, maximum: int)
signal ultimate_used
signal owner_ready(is_local: bool)
signal downed_state_changed(is_downed: bool, remaining: float, revive_progress: float)
## Fires whenever the three-hit chain advances or drops back to zero, so the
## HUD can show the current chain without polling player internals.
signal combo_changed(step: int)
signal revived(health_restored: int)
signal roll_started(direction: int)
signal roll_finished
signal counter_window_opened
signal hex_changed(hex_ids: Array)

const ULT_COOLDOWN := 8.0

@export var move_speed: float = 320.0
@export var jump_speed: float = 620.0
@export var maximum_health: int = 1200
@export var attack_damage: int = 40
@export var attack_range: float = 64.0
@export var attack_cooldown: float = 0.45
## Three-hit chain: swing 1 and 2 are quick, the third is a heavier finisher
## with a forward lunge. Without the chain every press produced the same arc
## on the same rhythm, which is what made melee feel like a placeholder.
@export var combo_window: float = 0.62
@export var combo_finisher_multiplier: float = 1.45
@export var attack_lunge_speed: float = 190.0
@export var dash_speed: float = 900.0
@export var dash_duration: float = 0.28
@export var dash_cooldown: float = 0.85
@export var skill_damage: int = 90
@export var skill_cooldown: float = 8.0
@export var skill_range_x: float = 96.0
@export var skill_range_y: float = 40.0
@export var ultimate_damage: int = 120
@export var ultimate_rage_cost: int = 100
@export var ultimate_radius: float = 160.0
@export var ultimate_hit_delay: float = 0.25
@export var downed_duration: float = 30.0
@export var solo_downed_duration: float = 3.0
@export var revive_duration: float = 3.0
@export var revive_range: float = 110.0
@export var revive_health_ratio: float = 0.3
@export var revive_invulnerability: float = 1.5
@export var depth_speed: float = 320.0
## Depth band half-height. 150 keeps the whole strip on screen above the HUD
## card once the camera bias and zoom are applied; the old 190 let the front
## lane walk down behind the HUD.
## Walkable depth half-band, measured toward the back of the room. 150 put only
## ~246px of vertical travel on a 1080p screen, which still read as a single
## line; 230 gives ~377px so the hero can visibly stand behind a tent.
@export var depth_limit: float = 300.0
## The front half is shorter on purpose. Walking toward the camera is what the
## player does to read as "in front of the fight", but past ~120 the hero drops
## behind the bottom-left HUD card and the skill dock, which is exactly the
## "I moved down and disappeared" report. Clamping the front lane keeps the
## silhouette above the HUD while still giving a full body-length of travel.
@export var depth_front_limit: float = 170.0
@export var depth_dodge_threshold: float = 40.0

var current_health: int
var shield_points: int = 0
var gold: int = 0
var items: Array[String] = []
var can_attack: bool = true
var combo_step: int = 0
var _combo_time_left: float = 0.0
var can_dash: bool = true
var is_dashing: bool = false
var can_skill: bool = true
var is_ultimate_active: bool = false
var rage: int = 0
var facing: int = 1
## 局外天赋带来的局内经济/怒气倍率，默认 1.0 表示未加成。
var meta_gold_multiplier: float = 1.0
var meta_rage_multiplier: float = 1.0
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var attack_area: Area2D = $AttackArea
@onready var attack_collision: CollisionShape2D = $AttackArea/CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D
@onready var visual: Polygon2D = get_node_or_null("Visual") as Polygon2D
@onready var camera: Camera2D = $Camera2D

const HIT_EFFECT_SCENE := preload("res://game/scenes/vfx/hit_effect.tscn")
const DAMAGE_NUMBER_SCENE := preload("res://game/scenes/vfx/damage_number.tscn")
const VfxDirector := preload("res://game/scripts/vfx/vfx_director.gd")
const SKILL_SLASH_SCENE := preload("res://game/scenes/vfx/skill_slash.tscn")
const ULTIMATE_SLASH_SCENE := preload("res://game/scenes/vfx/ultimate_slash.tscn")
const SCREEN_GRADE_SCENE := preload("res://game/scenes/vfx/screen_grade.tscn")
const HERO_BOLT_SCENE := preload("res://game/scenes/vfx/hero_bolt.tscn")
const HeroSkillVfx := preload("res://game/scripts/vfx/hero_skill_vfx.gd")

var _shake_trauma: float = 0.0
var _shake_decay: float = 48.0
var _shake_clock: float = 0.0
var _look_ahead: float = 0.0
var _base_camera_zoom: Vector2 = Vector2.ONE
var _zoom_punch: float = 0.0
var _crowd_zoom: float = 1.0
var _jump_buffer: float = 0.0
var _coyote: float = 0.0
var _jump_lock: float = 0.0
var _attack_buffer: float = 0.0
var _dash_buffer: float = 0.0
var _hit_stop_active: bool = false
var _counter_window_left: float = 0.0
var _counter_ready: bool = false
var _pending_counter: bool = false
var _counter_fx_tween: Tween = null
var _skill_timer: float = 0.0
var _ultimate_timer: float = 0.0
var _slot_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _slot_durations: Array[float] = [0.0, 0.0, 0.0, 0.0]
var character_id: String = "guanyu"
var character_name: String = "关羽"
var character_role: String = "近战重型"
var network_owner_id: int = 1
var is_local_player: bool = false
var _position_sync_timer: float = 0.0
var _active_attack_id: int = 0
var _fall_rescue_cooldown: float = 0.0
var _active_proc: float = 1.0

func _rescue_from_fall() -> void:
    var floor_y := _current_floor_world_y()
    var x := global_position.x
    if camera != null:
        var half_view := get_viewport().get_visible_rect().size.x * 0.5 / maxf(camera.zoom.x, 0.01)
        x = clampf(
            x,
            camera.get_screen_center_position().x - half_view + 120.0,
            camera.get_screen_center_position().x + half_view - 120.0
        )
    global_position = Vector2(x, floor_y - FALL_RESCUE_LIFT)
    velocity = Vector2.ZERO
    if _fall_rescue_cooldown <= 0.0:
        _fall_rescue_cooldown = 1.0
        invulnerable_time_left = maxf(invulnerable_time_left, 1.0)
        AudioDirector.play_varied("dash")

## World Y of the walkable surface in the room the hero is currently in.
## RoomManager moves Ground onto each branch room's origin, so the fall line has
## to come from the floor geometry instead of one fixed world Y.
func _current_floor_world_y() -> float:
    var controller := get_parent()
    if controller != null and is_instance_valid(controller):
        var ground := controller.get_node_or_null("Ground") as Node2D
        if ground != null:
            var shape_node := ground.get_node_or_null("CollisionShape2D") as CollisionShape2D
            if shape_node != null and shape_node.shape is RectangleShape2D:
                var half_height := (shape_node.shape as RectangleShape2D).size.y * 0.5
                return ground.global_position.y - half_height
    return FLOOR_WORLD_Y_FALLBACK
var _item_runtime: Node
var _hex_runtime: Node
var hex_ids: Array[String] = []
var _hex_double_cast_mult: float = 1.0
var _ult_cooldown_left: float = 0.0
var talisman: Dictionary = {}
var talisman_ready_at: float = 0.0
var _syncing_item_snapshot: bool = false
var _burn_tick_damage: int = 0
var _burn_time_left: float = 0.0
var _burn_tick_accum: float = 0.0
var is_downed: bool = false
var downed_time_left: float = 0.0
var revive_progress: float = 0.0
var reviver_owner_id: int = 0
var invulnerable_time_left: float = 0.0
var _revive_target_owner: int = 0
var _last_revive_request_msec: int = 0
var depth_offset: float = 0.0
var _depth_target: float = 0.0
var _shadow: Polygon2D
var _base_sprite_position: Vector2 = Vector2.ZERO
var _base_sprite_scale: Vector2 = Vector2.ONE
var _base_visual_position: Vector2 = Vector2.ZERO
var _base_attack_position: Vector2 = Vector2.ZERO
var _atmosphere_ready: bool = false
var _screen_grade: CanvasLayer = null

func _ready() -> void:
    current_health = maximum_health
    health_changed.emit(current_health, maximum_health)
    _base_sprite_position = sprite.position
    _base_sprite_scale = sprite.scale
    if visual != null:
        _base_visual_position = visual.position
    _base_attack_position = attack_area.position
    _base_camera_zoom = camera.zoom * CAMERA_ZOOM_MULTIPLIER
    camera.zoom = _base_camera_zoom
    camera.offset = Vector2(0.0, CAMERA_VERTICAL_BIAS)
    _build_depth_shadow()
    _setup_hero_fill_light()
    _item_runtime = ItemRuntime.new()
    _item_runtime.name = "ItemRuntime"
    add_child(_item_runtime)
    _item_runtime.setup(self)
    _hex_runtime = HexRuntime.new()
    _hex_runtime.name = "HexRuntime"
    add_child(_hex_runtime)
    _hex_runtime.setup(self)

func _build_depth_shadow() -> void:
    _shadow = Polygon2D.new()
    _shadow.name = "DepthShadow"
    _shadow.color = Color(0.05, 0.04, 0.03, 0.35)
    var points := PackedVector2Array()
    for step in 16:
        var angle := TAU * float(step) / 16.0
        points.append(Vector2(cos(angle) * 30.0, sin(angle) * 9.0))
    _shadow.polygon = points
    _shadow.position = Vector2(0.0, 44.0)
    _shadow.z_index = -1
    add_child(_shadow)

## A small fill light that only affects the hero (light layer 2). The painted
## frames are baked with deep self-shadows, so in dusk chapters the scene key
## light left the hero as a black cut-out with a bright rim. This keeps the
## silhouette readable without brightening the ground or the enemies.
func _setup_hero_fill_light() -> void:
    if sprite != null:
        sprite.light_mask = sprite.light_mask | 2
    if visual != null:
        visual.light_mask = visual.light_mask | 2
    var fill := PointLight2D.new()
    fill.name = "HeroFillLight"
    fill.texture = LightingPipeline.radial_texture()
    fill.color = Color(1.0, 0.95, 0.88)
    fill.energy = 0.30
    fill.texture_scale = 1.25
    fill.position = Vector2(0.0, -62.0)
    fill.shadow_enabled = false
    fill.range_item_cull_mask = 2
    add_child(fill)

func setup_network_owner(owner_id: int, local: bool) -> void:
    network_owner_id = owner_id
    is_local_player = local
    var camera_node := get_node_or_null("Camera2D")
    if camera_node != null:
        camera_node.enabled = local
        if local:
            camera_node.make_current()
    if not local:
        set_physics_process(false)
    else:
        _setup_atmosphere()
    owner_ready.emit(local)

## Local-only presentation pass: a warm canvas tint, drifting dust motes and a
## cheap screen grade so the battlefield stops looking like flat vector art.
## Everything hangs off the local player, so remote peers never spawn it.
func _setup_atmosphere() -> void:
    if _atmosphere_ready:
        return
    _atmosphere_ready = true
    var host := get_parent()
    if host == null:
        return
    if host.get_node_or_null("BattleCanvasModulate") == null:
        var tint := CanvasModulate.new()
        tint.name = "BattleCanvasModulate"
        tint.color = Color(1.0, 0.975, 0.94)
        host.add_child(tint)
    if camera.get_node_or_null("BattleDust") == null:
        camera.add_child(_make_dust())
    if _screen_grade == null:
        _screen_grade = SCREEN_GRADE_SCENE.instantiate() as CanvasLayer
        add_child(_screen_grade)
        if _screen_grade.has_method("set_low_health"):
            health_changed.connect(func(current: int, maximum: int) -> void:
                _screen_grade.call("set_low_health", float(current) / maxf(float(maximum), 1.0))
            )
            _screen_grade.call("set_low_health", float(current_health) / maxf(float(maximum_health), 1.0))
    if _screen_grade.has_method("set_chapter"):
        var chapter_value: Variant = host.get("chapter_id")
        var chapter_id := "" if chapter_value == null else str(chapter_value)
        _screen_grade.call("set_chapter", chapter_id)

func _make_dust() -> CPUParticles2D:
    var dust := CPUParticles2D.new()
    dust.name = "BattleDust"
    dust.amount = 40
    dust.lifetime = 7.0
    dust.preprocess = 4.0
    dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
    dust.emission_rect_extents = Vector2(780.0, 360.0)
    dust.position = Vector2(0.0, -80.0)
    dust.direction = Vector2(0.35, -1.0)
    dust.spread = 28.0
    dust.gravity = Vector2(5.0, -7.0)
    dust.initial_velocity_min = 5.0
    dust.initial_velocity_max = 20.0
    # Big bright motes read as lens bokeh over the dark plates and as a
    # snowstorm over the bright ones. Keep them small and dim; they should be
    # felt, not counted.
    dust.scale_amount_min = 0.35
    dust.scale_amount_max = 1.05
    dust.color = Color(1.0, 0.87, 0.68, 0.11)
    dust.local_coords = false
    dust.z_index = -2
    dust.texture = _make_soft_dot_texture()
    return dust

func _make_soft_dot_texture() -> GradientTexture2D:
    var gradient := Gradient.new()
    gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
    gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
    var texture := GradientTexture2D.new()
    texture.width = 32
    texture.height = 32
    texture.gradient = gradient
    texture.fill = GradientTexture2D.FILL_RADIAL
    texture.fill_from = Vector2(0.5, 0.5)
    texture.fill_to = Vector2(1.0, 0.5)
    return texture

func apply_character_data(character: Dictionary) -> void:
    character_id = character.get("id", character_id)
    character_name = character.get("name", character_name)
    character_role = character.get("role", character_role)
    maximum_health = int(character.get("health", maximum_health))
    attack_damage = int(character.get("damage", attack_damage))
    move_speed = float(character.get("speed", move_speed))
    skill_damage = int(character.get("skill_damage", skill_damage))
    skill_cooldown = float(character.get("skill_cooldown", skill_cooldown))
    skill_range_x = float(character.get("skill_range_x", skill_range_x))
    skill_range_y = float(character.get("skill_range_y", skill_range_y))
    ultimate_damage = int(character.get("ultimate_damage", ultimate_damage))
    ultimate_radius = float(character.get("ultimate_radius", ultimate_radius))
    _apply_meta_progression()
    current_health = maximum_health
    _slot_durations = _skill_cooldowns_for_character()
    _slot_cooldowns = [0.0, 0.0, 0.0, 0.0]
    _apply_character_art()
    health_changed.emit(current_health, maximum_health)


## 把局外天赋（魂火）的倍率乘到基础属性上。局外成长只影响开局数值，
## 不改变角色本身的定位，所以这里全部走乘法而不是加法。
func _apply_meta_progression() -> void:
    var meta_node: Node = get_node_or_null("/root/MetaProgression")
    if meta_node == null or not meta_node.has_method("get_run_modifiers"):
        return
    var modifiers: Dictionary = meta_node.get_run_modifiers()
    maximum_health = int(round(maximum_health * float(modifiers.get("max_health_pct", 1.0))))
    attack_damage = int(round(attack_damage * float(modifiers.get("attack_pct", 1.0))))
    skill_damage = int(round(skill_damage * float(modifiers.get("attack_pct", 1.0))))
    ultimate_damage = int(round(ultimate_damage * float(modifiers.get("attack_pct", 1.0))))
    move_speed *= float(modifiers.get("move_speed_pct", 1.0))
    skill_cooldown *= float(modifiers.get("cooldown_pct", 1.0))
    meta_gold_multiplier = float(modifiers.get("gold_pct", 1.0))
    meta_rage_multiplier = float(modifiers.get("rage_pct", 1.0))

func _skill_cooldowns_for_character() -> Array[float]:
    var character := CharacterDatabase.get_character(character_id)
    var actives: Array = character.get("actives", [])
    var result: Array[float] = []
    for index in SKILL_SLOT_COUNT:
        var duration := skill_cooldown
        if index < actives.size():
            duration = float(actives[index].get("cooldown", skill_cooldown))
        result.append(maxf(duration, 0.1))
    return result

func _apply_character_art() -> void:
    if sprite.has_method("set_actor_id"):
        sprite.display_height = HERO_DISPLAY_HEIGHT
        sprite.set_actor_id(character_id)
        _base_sprite_scale = sprite.scale
        if sprite.has_method("has_art") and sprite.has_art():
            if visual != null:
                visual.visible = false
            return
    var texture_path := "res://assets/characters/%s.png" % character_id
    if not ResourceLoader.exists(texture_path):
        return
    var texture := load(texture_path) as Texture2D
    if texture == null:
        return
    sprite.texture = texture
    sprite.hframes = 1
    sprite.vframes = 1
    sprite.centered = true
    # Source art is 560x940 with the feet near the bottom; scale to ~1.6m tall.
    var target_height := HERO_DISPLAY_HEIGHT
    var art_scale := target_height / float(texture.get_height())
    sprite.scale = Vector2(art_scale, art_scale)
    _base_sprite_scale = sprite.scale
    var body_half := 48.0
    var body_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
    if body_shape != null and body_shape.shape is RectangleShape2D:
        body_half = (body_shape.shape as RectangleShape2D).size.y * 0.5
    sprite.position = Vector2(0.0, body_half - target_height * 0.5)
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    if visual != null:
        visual.visible = false

func _physics_process(delta: float) -> void:
    if not is_local_player:
        return
    # Fell out of the arena (past the ground strip): put the player back on
    # the walkable surface with a short grace window instead of soft-locking.
    if global_position.y > _current_floor_world_y() + FALL_RESCUE_BELOW_FLOOR:
        _rescue_from_fall()
        return
    if is_downed:
        velocity.x = 0.0
        if not is_on_floor():
            velocity.y += gravity * delta
        move_and_slide()
        return
    if _counter_window_left > 0.0:
        _counter_window_left = maxf(_counter_window_left - delta, 0.0)
        if _counter_window_left <= 0.0:
            _counter_ready = false
    _process_revive_input()
    if _ultimate_timer > 0.0:
        _ultimate_timer = maxf(_ultimate_timer - delta, 0.0)
    if _ult_cooldown_left > 0.0:
        _ult_cooldown_left = maxf(_ult_cooldown_left - delta, 0.0)
    if is_dashing:
        velocity.y += gravity * delta * 0.25
        _update_depth(0.0, delta)
        move_and_slide()
        _apply_roll_depth_visual()
        return

    var direction := Input.get_axis("move_left", "move_right")
    var depth_axis := 0.0
    if InputMap.has_action("move_up") and InputMap.has_action("move_down"):
        depth_axis = Input.get_axis("move_up", "move_down")
    if is_ultimate_active:
        direction = 0.0
    velocity.x = direction * move_speed * _hex_move_multiplier()
    _update_depth(depth_axis, delta)

    _jump_lock = maxf(_jump_lock - delta, 0.0)
    _coyote = COYOTE_TIME if is_on_floor() else maxf(_coyote - delta, 0.0)
    if Input.is_action_just_pressed("jump"):
        _jump_buffer = JUMP_BUFFER_TIME
    if not is_on_floor():
        velocity.y += gravity * delta
    if _jump_buffer > 0.0 and _coyote > 0.0 and _jump_lock <= 0.0 and not is_dashing:
        velocity.y = -jump_speed
        _jump_buffer = 0.0
        _coyote = 0.0
        _jump_lock = 0.16
        AudioDirector.play("jump", -6.0)
    _jump_buffer = maxf(_jump_buffer - delta, 0.0)
    # Variable jump height: tapping jump gives a short hop, holding gives the
    # full arc. This is one of the cheapest ways to make movement feel modern.
    if Input.is_action_just_released("jump") and velocity.y < -jump_speed * 0.35:
        velocity.y *= 0.55

    if direction != 0:
        facing = 1 if direction > 0 else -1
        if sprite.has_method("set_facing"):
            sprite.set_facing(facing)
        else:
            sprite.flip_h = facing < 0
        attack_area.position.x = absf(_base_attack_position.x) * facing

    if sprite.has_method("play_walk"):
        # Vertical lane movement should animate too, otherwise pressing up/down
        # looks like the character is sliding on a single line.
        var is_moving := absf(direction) > 0.05 or absf(depth_axis) > 0.15
        if is_moving and is_on_floor():
            sprite.play_walk()
        else:
            sprite.play_idle()

    if Input.is_action_just_pressed("ultimate") \
            and (rage >= ultimate_rage_cost or _hex_ult_is_free()) \
            and _ult_cooldown_left <= 0.0 and not is_ultimate_active:
        _use_ultimate()
    if Input.is_action_just_pressed("talisman") and not talisman.is_empty():
        _use_talisman()

    if Input.is_action_just_pressed("dash"):
        _dash_buffer = DASH_BUFFER_TIME
    if Input.is_action_just_pressed("attack"):
        _attack_buffer = ATTACK_BUFFER_TIME
    if can_dash and _dash_buffer > 0.0:
        _dash_buffer = 0.0
        _start_dash()
    elif can_attack and _attack_buffer > 0.0:
        _attack_buffer = 0.0
        _attack()
    _dash_buffer = maxf(_dash_buffer - delta, 0.0)
    _attack_buffer = maxf(_attack_buffer - delta, 0.0)
    if _combo_time_left > 0.0:
        _combo_time_left = maxf(_combo_time_left - delta, 0.0)
        if _combo_time_left <= 0.0:
            combo_step = 0
            combo_changed.emit(0)

    if Input.is_action_just_pressed("skill"):
        _use_skill()
    else:
        for slot in SKILL_SLOT_COUNT:
            if Input.is_action_just_pressed(SKILL_SLOT_ACTIONS[slot]):
                _use_skill_slot(slot + 1)
                break

    move_and_slide()
    _apply_depth_visual()
    _position_sync_timer -= delta
    if (
        _position_sync_timer <= 0.0
        and NetworkManager.is_network_active()
        and NetworkManager.is_connection_ready()
    ):
        _position_sync_timer = 0.05
        var controller := get_parent()
        if controller != null and controller.has_method("broadcast_player_position"):
            controller.broadcast_player_position(network_owner_id, global_position)

func _update_depth(axis: float, delta: float) -> void:
    # Depth is a persistent lane position, not a spring back to centre. Releasing
    # the up/down key must keep the player where they stopped, otherwise every
    # input snaps back to one line and depth dodging is impossible.
    if absf(axis) >= 0.15:
        _depth_target = clampf(
            _depth_target + axis * depth_speed * delta, -depth_limit, depth_front_limit
        )
    depth_offset = move_toward(depth_offset, _depth_target, depth_speed * 2.0 * delta)

func _apply_depth_visual() -> void:
    var offset := Vector2(0.0, depth_offset * DEPTH_Y_SCALE)
    var depth_ratio := absf(depth_offset) / maxf(depth_limit, 1.0)
    if sprite.has_method("set_depth_scale"):
        sprite.call("set_depth_scale", 1.0 - depth_ratio * 0.10)
    if sprite.has_method("set_depth_shade"):
        sprite.call("set_depth_shade", depth_offset / maxf(depth_limit, 1.0))
    sprite.position = _base_sprite_position + offset
    if visual != null:
        visual.position = _base_visual_position + offset
    if _shadow != null:
        # The shadow has to travel with the feet, otherwise a back-lane player
        # looks like they are floating above the ground.
        _shadow.position = Vector2(0.0, 44.0 + depth_offset * DEPTH_Y_SCALE * 0.92)
        var shrink := 1.0 - depth_ratio * 0.20
        _shadow.scale = Vector2(shrink, shrink)
        _shadow.modulate.a = 0.35 * (1.0 - depth_ratio * 0.25)
    attack_area.position.y = _base_attack_position.y + depth_offset * DEPTH_Y_SCALE
    z_index = int(depth_offset)

func depth_distance_to(target_position: Vector2) -> float:
    return absf((target_position.y - global_position.y) - depth_offset * DEPTH_Y_SCALE)

func _process(delta: float) -> void:
    if _fall_rescue_cooldown > 0.0:
        _fall_rescue_cooldown = maxf(_fall_rescue_cooldown - delta, 0.0)
    if invulnerable_time_left > 0.0:
        invulnerable_time_left = maxf(invulnerable_time_left - delta, 0.0)
    for index in SKILL_SLOT_COUNT:
        if _slot_cooldowns[index] > 0.0:
            _slot_cooldowns[index] = maxf(_slot_cooldowns[index] - delta, 0.0)
    if is_downed:
        return
    _tick_burn(delta)
    _update_camera_feel(delta)

## Trauma-based shake (Squirrel Eiserloh style): impulses accumulate as trauma,
## and the actual offset uses trauma squared so small hits stay subtle while
## finishers kick hard. Look-ahead follows facing so the camera sees the fight.
func _update_camera_feel(delta: float) -> void:
    _shake_clock += delta
    var look_target := float(facing) * 46.0
    if is_downed:
        look_target = 0.0
    _look_ahead = lerpf(_look_ahead, look_target, clampf(delta * 3.6, 0.0, 1.0))
    if _shake_trauma > 0.0:
        _shake_trauma = maxf(_shake_trauma - (_shake_decay / 100.0) * delta, 0.0)
    var shake_amount := _shake_trauma * _shake_trauma * 26.0
    var shake := Vector2(
        sin(_shake_clock * 63.0) * shake_amount,
        cos(_shake_clock * 47.0) * shake_amount * 0.75
    )
    camera.offset = shake + Vector2(_look_ahead, CAMERA_VERTICAL_BIAS)
    if _screen_grade != null and _screen_grade.has_method("set_aberration"):
        _screen_grade.call("set_aberration", _shake_trauma * _shake_trauma * 0.008)
    if _zoom_punch > 0.0001:
        _zoom_punch = move_toward(_zoom_punch, 0.0, delta * 0.22)
    _crowd_zoom = lerpf(
        _crowd_zoom, _crowd_zoom_target(), clampf(delta * CROWD_ZOOM_LERP, 0.0, 1.0)
    )
    camera.zoom = _base_camera_zoom * _crowd_zoom * (1.0 + _zoom_punch)

## Counts living enemies inside the fight radius and maps them onto the zoom
## ladder. Only the local player drives the camera; remote peers keep the zoom
## their own client computed.
func _crowd_zoom_target() -> float:
    if not is_local_player:
        return _crowd_zoom
    var nearby := 0
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if not (enemy is Node2D) or not is_instance_valid(enemy):
            continue
        var health_value: Variant = enemy.get("current_health")
        if health_value != null and int(health_value) <= 0:
            continue
        if (enemy as Node2D).global_position.distance_to(global_position) > CROWD_ZOOM_RADIUS:
            continue
        nearby += 1
        if nearby >= CROWD_ZOOM_STEPS.size():
            break
    return float(CROWD_ZOOM_STEPS[clampi(nearby, 0, CROWD_ZOOM_STEPS.size() - 1)])

func _process_revive_input() -> void:
    if not InputMap.has_action("revive"):
        return
    if not is_local_player or is_downed or current_health <= 0:
        return
    var target := _find_revive_target()
    var target_owner := int(target.get("network_owner_id")) if target != null else 0
    var active := Input.is_action_pressed("revive") and target_owner > 0
    if target_owner != _revive_target_owner:
        if _revive_target_owner > 0:
            BattleAuthority.request_revive(network_owner_id, _revive_target_owner, false)
        _revive_target_owner = target_owner
        _last_revive_request_msec = 0
    if not active:
        if _last_revive_request_msec > 0:
            BattleAuthority.request_revive(network_owner_id, _revive_target_owner, false)
            _last_revive_request_msec = 0
        return
    var now := Time.get_ticks_msec()
    if now - _last_revive_request_msec >= 100:
        _last_revive_request_msec = now
        BattleAuthority.request_revive(network_owner_id, target_owner, true)

func _find_revive_target() -> Node:
    var nearest: Node = null
    var nearest_distance := revive_range
    for candidate in get_tree().get_nodes_in_group("players"):
        if candidate == self or not bool(candidate.get("is_downed")):
            continue
        var distance := global_position.distance_to(candidate.global_position)
        if distance <= nearest_distance:
            nearest = candidate
            nearest_distance = distance
    return nearest

func begin_downed_authority(duration: float) -> void:
    if is_downed or current_health > 0:
        return
    is_downed = true
    downed_time_left = maxf(duration, 0.0)
    revive_progress = 0.0
    reviver_owner_id = 0
    _revive_target_owner = 0
    _last_revive_request_msec = 0
    _set_downed_visual(true)
    downed_state_changed.emit(true, downed_time_left, revive_progress)

func receive_authority_downed_state(
    downed: bool, remaining: float, progress: float, reviver_id: int = 0
) -> void:
    if downed and not is_downed:
        is_downed = true
        _set_downed_visual(true)
    is_downed = downed
    downed_time_left = maxf(remaining, 0.0)
    revive_progress = clampf(progress, 0.0, 1.0)
    reviver_owner_id = reviver_id
    if not downed:
        _set_downed_visual(false)
    downed_state_changed.emit(is_downed, downed_time_left, revive_progress)

func receive_authority_revived(health_restored: int) -> void:
    is_downed = false
    downed_time_left = 0.0
    revive_progress = 0.0
    reviver_owner_id = 0
    invulnerable_time_left = revive_invulnerability
    current_health = clampi(health_restored, 1, maximum_health)
    _set_downed_visual(false)
    if sprite.has_method("revive_to_idle"):
        sprite.revive_to_idle()
    health_changed.emit(current_health, maximum_health)
    downed_state_changed.emit(false, 0.0, 0.0)
    revived.emit(current_health)

func finalize_death_authority() -> void:
    if not is_downed and current_health > 0:
        return
    is_downed = false
    downed_time_left = 0.0
    revive_progress = 0.0
    _set_downed_visual(false)
    AudioDirector.play("death")
    died.emit()
    queue_free()

func _set_downed_visual(downed: bool) -> void:
    if downed:
        if sprite != null:
            sprite.modulate = Color(0.48, 0.48, 0.48, 0.55)
            sprite.rotation = deg_to_rad(-72.0)
        if visual != null:
            visual.modulate = Color(0.48, 0.48, 0.48, 0.55)
            visual.rotation = deg_to_rad(-72.0)
        return
    if sprite != null:
        sprite.modulate = Color.WHITE
        sprite.rotation = 0.0
    if visual != null:
        visual.modulate = Color.WHITE
        visual.rotation = 0.0

func _tick_burn(delta: float) -> void:
    if _burn_time_left <= 0.0 or _burn_tick_damage <= 0:
        return
    if not BattleAuthority.is_authority:
        return
    _burn_time_left = maxf(_burn_time_left - delta, 0.0)
    _burn_tick_accum += delta
    if _burn_tick_accum < 1.0:
        return
    _burn_tick_accum = 0.0
    BattleAuthority.request_player_damage(
        network_owner_id, _burn_tick_damage, global_position
    )
    if _burn_time_left <= 0.0:
        _burn_tick_damage = 0

func apply_burn(tick_damage: int, duration: float) -> void:
    if tick_damage <= 0 or duration <= 0.0:
        return
    _burn_tick_damage = maxi(_burn_tick_damage, tick_damage)
    _burn_time_left = maxf(_burn_time_left, duration)

func _attack() -> void:
    can_attack = false
    var counter_strike := _counter_ready
    if counter_strike:
        _counter_ready = false
        _counter_window_left = 0.0
    _active_attack_id = BattleAuthority.begin_attack()
    _active_proc = 1.0
    var attack_interval := attack_cooldown * _hex_attack_interval_multiplier()
    if _hex_runtime != null and is_instance_valid(_hex_runtime):
        _hex_runtime.call("notify_basic_attack")
    if _combo_time_left <= 0.0:
        combo_step = 0
    var step := combo_step
    combo_step = (combo_step + 1) % 3
    _combo_time_left = combo_window
    # 1-based for display: the first swing is 连击 1, the finisher is 连击 3.
    combo_changed.emit(step + 1)
    if sprite.has_method("play_attack"):
        sprite.play_attack(maxf(attack_interval * 0.9, 0.22))
    var heavy_swing := step == 2 or counter_strike
    if character_id == "huangzhong" or character_id == "zhugeliang":
        var profile: Dictionary = HeroSkillVfx.basic_bolt_profile(self)
        _fire_ranged_basic(profile, step, counter_strike)
        if step == 2 and _hex_runtime != null and is_instance_valid(_hex_runtime):
            _hex_runtime.call("notify_combo_finisher", global_position, facing)
        await get_tree().create_timer(attack_interval, true, false, true).timeout
        can_attack = true
        return
    AudioDirector.play_varied("slash_heavy" if heavy_swing else "slash", -2.0 if heavy_swing else 0.0)
    _spawn_attack_slash(step, counter_strike)
    # The lunge is what carries the body into the swing; without it the hero
    # plants and the chain reads as a turret firing arcs.
    if is_on_floor() and not is_dashing:
        velocity.x = facing * attack_lunge_speed * (1.6 if heavy_swing else 1.0)
    _deal_damage("basic", step, counter_strike)
    if step == 2 and _hex_runtime != null and is_instance_valid(_hex_runtime):
        _hex_runtime.call("notify_combo_finisher", global_position, facing)
    await get_tree().create_timer(attack_interval, true, false, true).timeout
    can_attack = true

func _fire_ranged_basic(profile: Dictionary, combo_index: int, counter_strike: bool) -> void:
    var face := float(facing)
    var range_x := float(profile.get("range", 480.0))
    var depth_tolerance := float(profile.get("depth_tolerance", 95.0))
    var origin := global_position + Vector2(face * 36.0, -110.0 + depth_offset * DEPTH_Y_SCALE)
    var target: Node = null
    var best_score := INF
    for body in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(body) or not body.has_method("take_damage"):
            continue
        var offset: Vector2 = body.global_position - global_position
        if offset.x * face < -12.0 or absf(offset.x) > range_x:
            continue
        if absf(_body_depth(body) - depth_offset) > depth_tolerance:
            continue
        var score := absf(offset.x) + absf(offset.y - depth_offset * DEPTH_Y_SCALE) * 0.6
        if score < best_score:
            best_score = score
            target = body
    var target_position: Vector2 = target.global_position if target != null \
        else global_position + Vector2(face * range_x, depth_offset * DEPTH_Y_SCALE)
    var impact_y: float = target_position.y - 48.0 if target != null else target_position.y - 110.0
    var impact_position := Vector2(target_position.x, impact_y)
    var attack_id := _active_attack_id
    var proc := _active_proc
    var bolt := HERO_BOLT_SCENE.instantiate()
    var properties: Dictionary = profile.get("properties", {})
    for key in properties.keys():
        bolt.set(key, properties[key])
    bolt.set("lifetime", 1.0)
    if counter_strike:
        bolt.set("size_scale", float(bolt.get("size_scale")) * 1.25)
        bolt.set("arrival_intensity", float(bolt.get("arrival_intensity")) * 1.35)
    var host := get_parent()
    if host == null or not is_instance_valid(host):
        host = get_tree().root
    host.add_child(bolt)
    bolt.on_arrival = Callable()
    bolt.arrival_target = target
    bolt.callable_owner = self
    bolt.callable_method = "_on_ranged_basic_arrival"
    bolt.callable_args = [
        target, combo_index, counter_strike, attack_id, proc, str(profile.get("sound", "bow_release"))
    ]
    bolt.launch(origin, impact_position)
    AudioDirector.play_varied(str(profile.get("sound", "bow_release")), -3.0)
    add_rage(3)

func _on_ranged_basic_arrival(args: Array) -> void:
    if args.size() < 6:
        return
    var target: Node = args[0]
    var combo_index: int = int(args[1])
    var counter_strike: bool = bool(args[2])
    var attack_id: int = int(args[3])
    var proc: float = float(args[4])
    var sound: String = str(args[5])
    if target == null or not is_instance_valid(target) or not target.is_inside_tree():
        AudioDirector.play_varied(sound, -8.0)
        return
    if not target.has_method("take_damage"):
        return
    var swing_damage := attack_damage
    if combo_index == 2:
        swing_damage = int(round(float(attack_damage) * combo_finisher_multiplier))
    if counter_strike:
        swing_damage = int(round(float(swing_damage) * COUNTER_DAMAGE_MULTIPLIER))
    var dash_empower := 0.0
    if _hex_runtime != null and is_instance_valid(_hex_runtime):
        dash_empower = float(_hex_runtime.call("consume_dash_empower"))
        swing_damage = int(round(float(swing_damage) * float(_hex_runtime.call("damage_multiplier", target))))
    if dash_empower > 0.0:
        swing_damage = int(round(float(swing_damage) * (1.0 + dash_empower)))
    var is_crit := counter_strike or combo_index == 2
    if _hex_runtime != null and is_instance_valid(_hex_runtime):
        var crit_chance := float(_hex_runtime.call("bonus_crit_chance"))
        if crit_chance > 0.0 and randf() < crit_chance:
            is_crit = true
            swing_damage = int(round(float(swing_damage) * 1.5))
    target.take_damage(swing_damage, global_position)
    VfxDirector.impact(get_parent(), target.global_position, "crit" if is_crit else "hit", 1.25 if is_crit else 1.0, "arrow" if character_id == "huangzhong" else "magic")
    _spawn_damage_number(target.global_position, swing_damage, is_crit)
    _emit_hit_event(target, swing_damage, "basic", is_crit, attack_id, proc)
    AudioDirector.play_varied(sound, -8.0)
    _hit_feedback("crit" if is_crit else ("heavy" if counter_strike else "hit"))

func _deal_damage(attack_kind: String = "basic", combo_index: int = 0, counter_strike: bool = false) -> void:
    var swing_damage := attack_damage
    if combo_index == 2:
        swing_damage = int(round(float(attack_damage) * combo_finisher_multiplier))
    if counter_strike:
        swing_damage = int(round(float(swing_damage) * COUNTER_DAMAGE_MULTIPLIER))
    var dash_empower := 0.0
    if attack_kind == "basic" and _hex_runtime != null and is_instance_valid(_hex_runtime):
        dash_empower = float(_hex_runtime.call("consume_dash_empower"))
    var hit_any: bool = false
    var any_crit: bool = false
    var targets: Array[Node] = []
    for body in attack_area.get_overlapping_bodies():
        if body == self:
            continue
        # Enemies can stand on another depth lane inside the Area2D footprint;
        # only structures (granary, gate, ...) keep the pure Area2D hit.
        if body.is_in_group("enemies"):
            if _in_attack_arc(body):
                targets.append(body)
        else:
            targets.append(body)
    for body in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(body) or targets.has(body):
            continue
        if body.has_method("take_damage") and _in_attack_arc(body):
            targets.append(body)
    for body in targets:
        if body.has_method("take_damage"):
            var damage_value := swing_damage
            if _hex_runtime != null and is_instance_valid(_hex_runtime):
                damage_value = int(round(float(damage_value) * float(_hex_runtime.call("damage_multiplier", body))))
            if dash_empower > 0.0:
                damage_value = int(round(float(damage_value) * (1.0 + dash_empower)))
            var is_crit := attack_kind == "skill" and character_id == "huangzhong"
            if _hex_runtime != null and is_instance_valid(_hex_runtime):
                var crit_chance := float(_hex_runtime.call("bonus_crit_chance"))
                if crit_chance > 0.0 and randf() < crit_chance:
                    is_crit = true
                    damage_value = int(round(float(damage_value) * 1.5))
            var impact_kind := "crit" if is_crit else "hit"
            var impact_weight := 1.0
            if counter_strike:
                impact_weight = 1.35
            elif combo_index == 2:
                impact_weight = 1.2
            body.take_damage(damage_value, global_position)
            VfxDirector.impact(get_parent(), body.global_position, impact_kind, impact_weight)
            _spawn_damage_number(body.global_position, damage_value, is_crit)
            _emit_hit_event(body, damage_value, attack_kind, is_crit)
            hit_any = true
            any_crit = any_crit or is_crit
    if hit_any:
        _hit_feedback("crit" if any_crit else ("heavy" if counter_strike else ("finisher" if combo_index == 2 else "hit")))
    else:
        # Whiffing must still read as a swing, just a lighter one.
        AudioDirector.play_varied("whiff", -12.0)
    add_rage(3)

## Shared feedback bundle for a landed strike: camera kick, hit-stop, audio and
## rumble all scale off the same tier so the punch feels consistent.
func _hit_feedback(tier: String) -> void:
    match tier:
        "crit":
            _shake_camera(16.0, 90.0)
            _punch_zoom(0.022)
            _start_hit_stop(0.11)
            AudioDirector.play_varied("hit_crit", -2.0)
            InputSetup.vibrate(0.55, 0.9, 0.14)
        "heavy":
            _shake_camera(15.0, 88.0)
            _punch_zoom(0.026)
            _start_hit_stop(0.10)
            AudioDirector.play_varied("parry", -2.0)
            InputSetup.vibrate(0.6, 0.95, 0.16)
        "finisher":
            _shake_camera(12.0, 74.0)
            _punch_zoom(0.018)
            _start_hit_stop(0.085)
            AudioDirector.play_varied("hit_crit", -5.0)
            InputSetup.vibrate(0.45, 0.75, 0.12)
        "ultimate":
            _shake_camera(20.0, 100.0)
            _punch_zoom(0.042)
            _start_hit_stop(0.15)
            AudioDirector.play_varied("hit_crit", 0.0)
            InputSetup.vibrate(0.8, 1.0, 0.22)
        _:
            _shake_camera(9.0, 60.0)
            _punch_zoom(0.012)
            _start_hit_stop(0.06)
            AudioDirector.play_varied("hit_flesh", -1.0)
            InputSetup.vibrate(0.35, 0.55, 0.08)

func _in_attack_arc(target: Node) -> bool:
    return _in_attack_arc_at(target.global_position, _body_depth(target))

## Overload kept for tests/probes that still pass a bare position.
func _in_attack_arc_at(target_position: Vector2, target_depth: float) -> bool:
    var offset: Vector2 = target_position - global_position
    if offset.x * float(facing) < -12.0:
        return false
    if absf(offset.x) > attack_range + 40.0:
        return false
    return absf(target_depth - depth_offset) <= DEPTH_HIT_TOLERANCE

func _body_depth(node: Node) -> float:
    var raw = node.get("depth_offset")
    return float(raw) if raw != null else 0.0

func _spawn_attack_slash(combo_index: int = 0, counter_strike: bool = false) -> void:
    var slash := SKILL_SLASH_SCENE.instantiate()
    slash.lifetime = 0.14
    slash.variant = 2 if counter_strike else combo_index
    slash.scale = Vector2(facing * 0.8, 0.8) * (1.18 if counter_strike else 1.0)
    slash.modulate = Color(1.0, 0.86, 0.55, 0.95) if counter_strike else Color(1.0, 0.95, 0.75, 0.85)
    get_parent().add_child(slash)
    slash.global_position = global_position + Vector2(facing * 55.0, -100.0)

func _emit_hit_event(
    target: Node,
    amount: int,
    attack_kind: String,
    crit_override: bool = false,
    attack_id_override: int = -1,
    proc_override: float = -1.0
) -> void:
    if CombatEventBus == null:
        return
    var target_id := int(target.get_instance_id())
    var is_crit := crit_override or (attack_kind == "skill" and character_id == "huangzhong")
    var attack_id := _active_attack_id if attack_id_override < 0 else attack_id_override
    var proc := _active_proc if proc_override < 0.0 else proc_override
    if BattleAuthority.is_authority:
        CombatEventBus.emit_event("hit", self, {
            "target": target,
            "target_id": target_id,
            "amount": amount,
            "attack_kind": attack_kind,
            "attack_id": attack_id,
            "proc": proc,
            "crit": is_crit,
            "position": target.global_position
        })
        if is_crit:
            CombatEventBus.emit_event("crit", self, {
                "target": target,
                "target_id": target_id,
                "amount": amount,
                "attack_kind": attack_kind,
                "attack_id": attack_id,
                "proc": proc,
                "position": target.global_position
            })
    else:
        BattleAuthority.request_hit_event(
            network_owner_id,
            str(target.get_path()),
            amount,
            attack_kind,
            attack_id,
            proc,
            is_crit
        )

func add_rage(amount: int) -> void:
    var scaled := int(round(float(amount) * meta_rage_multiplier * _hex_rage_multiplier()))
    rage = clampi(rage + scaled, 0, 100)
    rage_changed.emit(rage, 100)

func _spawn_hit_effect(position: Vector2) -> void:
    var effect := HIT_EFFECT_SCENE.instantiate()
    get_parent().add_child(effect)
    effect.global_position = position

func _spawn_damage_number(position: Vector2, amount: int, crit: bool = false) -> void:
    var damage_number := DAMAGE_NUMBER_SCENE.instantiate()
    # Crits pop bigger and gold; normal hits stay small and white so the
    # screen does not turn into a wall of text.
    if damage_number.has_method("set_hit_style"):
        damage_number.set_hit_style(crit)
    if crit:
        damage_number.scale = Vector2(1.35, 1.35)
        damage_number.set("lifetime", 0.8)
    get_parent().add_child(damage_number)
    damage_number.global_position = position + Vector2(0, -48)
    damage_number.set_amount(amount)

func _shake_camera(strength: float = 9.0, decay: float = 60.0) -> void:
    # 24px of raw strength maps to full trauma; repeated hits within the decay
    # window accumulate instead of replacing each other.
    _shake_trauma = clampf(maxf(_shake_trauma, strength / 24.0), 0.0, 1.0)
    _shake_decay = decay

func _punch_zoom(amount: float) -> void:
    _zoom_punch = maxf(_zoom_punch, amount)

## Freezes the frame briefly on impact. Longer stops read as heavier hits, so
## duration is scaled per attack tier instead of a flat value.
func _start_hit_stop(duration: float = 0.06) -> void:
    if _hit_stop_active:
        return
    _hit_stop_active = true
    Engine.time_scale = 0.04
    # A dedicated wall-clock timer node restores speed. SceneTimers created
    # with ignore_time_scale still run slow in Godot 4.2, and _process on the
    # player is itself scaled, so neither can be trusted to unfreeze.
    var restorer: Node = HitStopRestorer.new()
    restorer.duration_msec = int(duration * 1000.0)
    restorer.player = self
    get_tree().root.add_child(restorer)

func _restore_from_hit_stop() -> void:
    Engine.time_scale = 1.0
    _hit_stop_active = false

func _exit_tree() -> void:
    # Never leave the whole engine frozen if the player dies mid hit-stop.
    if _hit_stop_active:
        Engine.time_scale = 1.0
        _hit_stop_active = false

func _shake_camera_strong() -> void:
    _shake_camera(18.0, 95.0)

func _start_dash() -> void:
    if is_dashing:
        return
    var horizontal := Input.get_axis("move_left", "move_right")
    var direction := facing
    if absf(horizontal) >= 0.15:
        direction = 1 if horizontal > 0.0 else -1
    var depth_axis := 0.0
    if InputMap.has_action("move_up") and InputMap.has_action("move_down"):
        depth_axis = Input.get_axis("move_up", "move_down")

    can_dash = false
    is_dashing = true
    facing = direction
    if sprite.has_method("set_facing"):
        sprite.set_facing(facing)
    else:
        sprite.flip_h = facing < 0
    attack_area.position.x = absf(_base_attack_position.x) * facing
    velocity = Vector2(direction * dash_speed, 0)
    # Restore to the authored scale, with the current lane's perspective
    # factor reapplied so a back-lane roll does not pop to full size.
    var roll_scale: Vector2 = _base_sprite_scale * _current_lane_scale()
    sprite.scale = Vector2(roll_scale.x, roll_scale.y * 0.88)
    invulnerable_time_left = maxf(invulnerable_time_left, 0.20)
    if absf(depth_axis) >= 0.15:
        var depth_roll := dash_speed * dash_duration * 0.45
        _depth_target = clampf(
            _depth_target + depth_axis * depth_roll, -depth_limit, depth_front_limit
        )
    AudioDirector.play_varied("dash", -2.0)
    if InputSetup.has_method("vibrate"):
        InputSetup.vibrate(0.35, 0.6, 0.12)
    # The read is judged at roll start, while the enemy is still committed to
    # a swing that would have connected; the reward window opens when the roll
    # lands, so the counter strike comes from a clean stance instead of firing
    # mid-roll, when the hero is already past the enemy.
    _pending_counter = _is_countering_threat()
    _spawn_roll_afterimage(direction)
    roll_started.emit(direction)
    await get_tree().create_timer(dash_duration, true, false, true).timeout
    sprite.scale = _base_sprite_scale * _current_lane_scale()
    is_dashing = false
    invulnerable_time_left = maxf(invulnerable_time_left, 0.05)
    if _pending_counter:
        _begin_counter_window()
    roll_finished.emit()
    await get_tree().create_timer(dash_cooldown * _hex_dash_cooldown_multiplier(), true, false, true).timeout
    can_dash = true

## A roll counts as a read when an enemy is committed to a swing that would
## have connected on the hero's current spot. The reward is local feedback and
## a short damage window, so it works identically in offline and authoritative
## multiplayer without changing who computes damage.
func _is_countering_threat() -> bool:
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(enemy) or int(enemy.get("current_health")) <= 0:
            continue
        if float(enemy.get("_attack_windup_left")) <= 0.0:
            continue
        var reach := float(enemy.get("attack_range"))
        if reach <= 0.0:
            continue
        if absf(enemy.global_position.x - global_position.x) > reach + 24.0:
            continue
        if enemy.has_method("_is_depth_aligned") and not enemy.call("_is_depth_aligned", self):
            continue
        return true
    return false

func _begin_counter_window() -> void:
    _counter_ready = true
    _counter_window_left = COUNTER_WINDOW
    AudioDirector.play_varied("parry", -6.0)
    InputSetup.vibrate(0.25, 0.45, 0.08)
    if sprite != null:
        if _counter_fx_tween != null and _counter_fx_tween.is_valid():
            _counter_fx_tween.kill()
        var base_modulate: Color = sprite.modulate
        sprite.modulate = Color(1.35, 1.15, 0.75, 1.0)
        _counter_fx_tween = create_tween()
        _counter_fx_tween.tween_property(sprite, "modulate", base_modulate, 0.26)
    counter_window_opened.emit()

## Depth movement during a roll must not touch the actor's depth scale: that
## would fight the squash animation and leave the sprite at the wrong size
## after the roll. Position/shadow updates are enough for a 0.28s dash.
func _apply_roll_depth_visual() -> void:
    var offset := Vector2(0.0, depth_offset * DEPTH_Y_SCALE)
    sprite.position = _base_sprite_position + offset
    var roll_scale: Vector2 = _base_sprite_scale * _current_lane_scale()
    sprite.scale = Vector2(roll_scale.x, roll_scale.y * 0.88)
    if sprite.has_method("set_depth_shade"):
        sprite.call("set_depth_shade", depth_offset / maxf(depth_limit, 1.0))
    if visual != null:
        visual.position = _base_visual_position + offset
    if _shadow != null:
        _shadow.position = Vector2(0.0, 44.0 + depth_offset * DEPTH_Y_SCALE * 0.92)
        var depth_ratio := absf(depth_offset) / maxf(depth_limit, 1.0)
        var shrink := 1.0 - depth_ratio * 0.20
        _shadow.scale = Vector2(shrink, shrink)
        _shadow.modulate.a = 0.35 * (1.0 - depth_ratio * 0.25)
    attack_area.position.y = _base_attack_position.y + depth_offset * DEPTH_Y_SCALE
    z_index = int(depth_offset)

func _current_lane_scale() -> float:
    var depth_ratio := absf(depth_offset) / maxf(depth_limit, 1.0)
    return 1.0 - depth_ratio * 0.10

## The afterimage lane is authored by another agent and may not exist yet, so
## this stays a soft dependency: a missing script must never break a roll.
func _spawn_roll_afterimage(direction: int) -> void:
    const AFTERIMAGE_PATH := "res://game/scripts/vfx/dash_afterimage.gd"
    if not ResourceLoader.exists(AFTERIMAGE_PATH):
        return
    var afterimage_script := load(AFTERIMAGE_PATH) as Script
    if afterimage_script == null:
        return
    afterimage_script.spawn(self, global_position, direction)

func _use_skill() -> void:
    _use_skill_slot(1)

func use_skill_slot_public(slot: int) -> void:
    await _use_skill_slot(slot)

func _use_skill_slot(slot: int) -> bool:
    if slot < 1 or slot > SKILL_SLOT_COUNT:
        return false
    if _slot_cooldowns[slot - 1] > 0.0:
        AudioDirector.play("ui_denied", -8.0)
        return false
    var script: Script = SKILL_SCRIPTS.get(character_id)
    if script == null:
        return false
    var cast_ok: bool = bool(script.cast(self, slot))
    if not cast_ok:
        return false
    HeroSkillVfx.play(self, character_id, slot)
    _slot_cooldowns[slot - 1] = _slot_durations[slot - 1] * _hex_cooldown_multiplier()
    _active_attack_id = BattleAuthority.begin_attack()
    _active_proc = 0.8
    _emit_skill_cast(_skill_cast_key(slot))
    if _hex_runtime != null and is_instance_valid(_hex_runtime) \
            and bool(_hex_runtime.call("has_effect", "double_cast")):
        _hex_runtime.call("schedule_double_cast", slot)
    if sprite.has_method("play_skill"):
        sprite.play_skill(maxf(_slot_durations[slot - 1] * 0.6, 0.5))
    AudioDirector.play_varied("slash_heavy", -2.0)
    _shake_camera(13.0, 80.0)
    _start_hit_stop(0.09)
    AudioDirector.play("hit_crit", -3.0)
    AudioDirector.play_varied("skill_cast", -6.0)
    InputSetup.vibrate(0.45, 0.7, 0.1)
    add_rage(10)
    if slot == 1:
        can_skill = false
        _skill_timer = _slot_durations[0]
        await get_tree().create_timer(_slot_durations[0], true, false, true).timeout
        can_skill = true
    return true

func _skill_cast_key(slot: int) -> String:
    var character := CharacterDatabase.get_character(character_id)
    var actives: Array = character.get("actives", [])
    if slot - 1 < actives.size():
        return str(actives[slot - 1].get("key", "skill_%d" % slot))
    return "skill_%d" % slot

func get_skill_progress() -> float:
    if can_skill:
        return 1.0
    return clampf(1.0 - _skill_timer / skill_cooldown, 0.0, 1.0)

func get_skill_slot_progress(slot: int) -> float:
    if slot < 1 or slot > SKILL_SLOT_COUNT:
        return 0.0
    var duration := _slot_durations[slot - 1]
    if duration <= 0.0 or _slot_cooldowns[slot - 1] <= 0.0:
        return 1.0
    return clampf(1.0 - _slot_cooldowns[slot - 1] / duration, 0.0, 1.0)

func get_skill_slot_ready(slot: int) -> bool:
    if slot < 1 or slot > SKILL_SLOT_COUNT:
        return false
    return _slot_cooldowns[slot - 1] <= 0.0

func get_skill_loadout() -> Array[Dictionary]:
    var character := CharacterDatabase.get_character(character_id)
    var actives: Array = character.get("actives", [])
    var result: Array[Dictionary] = []
    for index in SKILL_SLOT_COUNT:
        var entry := {"slot": index + 1, "name": "技能 %d" % (index + 1), "desc": "", "ready": true, "progress": 1.0}
        if index < actives.size():
            var active: Dictionary = actives[index]
            entry["name"] = str(active.get("name", entry["name"]))
            entry["desc"] = str(active.get("desc", ""))
            entry["key"] = str(active.get("key", "skill_%d" % (index + 1)))
            entry["cooldown"] = float(active.get("cooldown", skill_cooldown))
        entry["ready"] = get_skill_slot_ready(index + 1)
        entry["progress"] = get_skill_slot_progress(index + 1)
        result.append(entry)
    return result

func get_passive_info() -> Dictionary:
    return CharacterDatabase.get_character(character_id).get("passive", {})

func get_variant_info() -> Dictionary:
    return CharacterDatabase.get_character(character_id).get("variant", {})

func _use_ultimate() -> void:
    is_ultimate_active = true
    _active_attack_id = BattleAuthority.begin_attack()
    _active_proc = 1.0
    AudioDirector.play("slash_heavy", 0.0)
    AudioDirector.play("ultimate_activate", -2.0)
    AudioDirector.play("boss_roar", -12.0)
    InputSetup.vibrate(0.8, 1.0, 0.4)
    _emit_skill_cast("ultimate")
    if not _hex_ult_is_free():
        rage -= ultimate_rage_cost
        rage_changed.emit(rage, 100)
    ultimate_used.emit()
    _ultimate_timer = 1.5

    var slash := ULTIMATE_SLASH_SCENE.instantiate()
    get_parent().add_child(slash)
    slash.global_position = global_position

    for hit_index in 3:
        await get_tree().create_timer(ultimate_hit_delay, true, false, true).timeout
        if current_health <= 0:
            break
        var hit_any := false
        for body in get_tree().get_nodes_in_group("enemies"):
            var offset: Vector2 = body.global_position - global_position
            if absf(offset.x) <= ultimate_radius and absf(offset.y) <= ultimate_radius:
                var ult_damage := ultimate_damage
                if _hex_runtime != null and is_instance_valid(_hex_runtime):
                    ult_damage = int(round(float(ult_damage) * float(_hex_runtime.call("damage_multiplier", body))))
                body.take_damage(ult_damage, global_position)
                VfxDirector.impact(get_parent(), body.global_position, "ultimate")
                _spawn_damage_number(body.global_position, ult_damage, true)
                _emit_hit_event(body, ult_damage, "ultimate", true)
                hit_any = true
        if hit_any:
            _hit_feedback("ultimate")

    is_ultimate_active = false
    _ult_cooldown_left = ULT_COOLDOWN * _hex_ult_cooldown_multiplier()

func _emit_skill_cast(skill_name: String) -> void:
    BattleAuthority.request_skill_cast(
        network_owner_id, character_id, skill_name, global_position
    )

func take_damage(amount: int, source_position: Vector2 = global_position) -> void:
    if _syncing_item_snapshot:
        return
    BattleAuthority.request_player_damage(network_owner_id, amount, source_position)

func receive_authority_player_damage(amount: int, source_position: Vector2) -> void:
    if current_health <= 0 or is_downed or is_ultimate_active or invulnerable_time_left > 0.0:
        return
    if shield_points > 0:
        var absorbed := mini(shield_points, amount)
        shield_points -= absorbed
        amount -= absorbed
        shield_changed.emit(shield_points)
        BattleAuthority.broadcast_player_shield(network_owner_id, shield_points)
        AudioDirector.play_varied("shield_block", -3.0)
        InputSetup.vibrate(0.2, 0.3, 0.06)
    if amount <= 0:
        return
    if _hex_runtime != null and is_instance_valid(_hex_runtime):
        amount = maxi(amount - int(round(float(_hex_runtime.call("armor_flat")))), 1)
        amount = maxi(int(round(float(amount) * float(_hex_runtime.call("damage_taken_multiplier")))), 1)
    var next_health := maxi(current_health - amount, 0)
    if next_health <= 0 and _hex_runtime != null and is_instance_valid(_hex_runtime) \
            and bool(_hex_runtime.call("try_cheat_death")):
        current_health = maxi(int(round(float(maximum_health) * 0.5)), 1)
        invulnerable_time_left = maxf(invulnerable_time_left, 1.5)
        health_changed.emit(current_health, maximum_health)
        BattleAuthority.broadcast_player_health(network_owner_id, current_health, maximum_health)
        AudioDirector.play("ultimate_activate", -4.0)
        InputSetup.vibrate(0.7, 1.0, 0.3)
        return
    current_health = next_health
    health_changed.emit(current_health, maximum_health)
    if sprite.has_method("play_hit"):
        sprite.play_hit(0.22)
    VfxDirector.impact(get_parent(), global_position, "hurt")
    AudioDirector.play_varied("hurt", -3.0)
    _shake_camera(12.0, 85.0)
    _punch_zoom(0.018)
    _start_hit_stop(0.05)
    InputSetup.vibrate(0.6, 0.9, 0.16)
    var knockback_direction := signf(global_position.x - source_position.x)
    velocity.x += knockback_direction * 160.0
    add_rage(4)
    if CombatEventBus != null:
        CombatEventBus.emit_event("hurt", self, {
            "amount": amount,
            "current_health": current_health,
            "position": global_position
        })
    BattleAuthority.broadcast_player_health(network_owner_id, current_health, maximum_health)
    if current_health == 0:
        if sprite.has_method("play_death"):
            sprite.play_death()
        AudioDirector.play("player_death", -2.0)
        BattleAuthority.handle_player_downed(self)

func receive_authority_player_health(current: int, maximum: int) -> void:
    maximum_health = maximum
    current_health = current
    health_changed.emit(current_health, maximum_health)

func heal(amount: int) -> void:
    if current_health <= 0 or is_downed:
        return
    current_health = mini(current_health + amount, maximum_health)
    health_changed.emit(current_health, maximum_health)

func add_shield(amount: int) -> void:
    if current_health <= 0 or is_downed or amount <= 0:
        return
    shield_points = mini(shield_points + amount, get_shield_cap())
    shield_changed.emit(shield_points)

func get_shield_cap() -> int:
    return maxi(int(maximum_health * 0.4), 1)

func receive_authority_shield(current: int) -> void:
    shield_points = clampi(current, 0, get_shield_cap())
    shield_changed.emit(shield_points)

func add_gold(amount: int) -> void:
    var scaled := int(round(float(amount) * meta_gold_multiplier * _hex_gold_multiplier()))
    BattleAuthority.request_gold(network_owner_id, scaled)

func receive_authority_gold(amount: int) -> void:
    gold += amount
    gold_changed.emit(gold)

func apply_item(item: Dictionary) -> void:
    BattleAuthority.request_item(network_owner_id, item)

func receive_authority_item(item: Dictionary) -> void:
    var item_id: String = item["id"]
    var item_name: String = item["name"]
    if Progression != null:
        Progression.discover_item(item_id)
    if item.get("talisman", false):
        talisman = item.duplicate()
        talisman_ready_at = 0.0
        item_acquired.emit(item_id, item_name)
        return
    var accepted: bool = true
    if _item_runtime != null and is_instance_valid(_item_runtime):
        accepted = _item_runtime.add_item(item)
    if not accepted:
        return
    items.append(item_id)
    ItemDatabase.apply_item_effects(self, item)
    if _hex_item_multiplier() > 1.0:
        ItemDatabase.apply_item_effects(self, item)
    item_acquired.emit(item_id, item_name)

func sync_item_snapshot(item_ids: Array, talisman_item: Dictionary) -> void:
    var character := CharacterDatabase.get_character(character_id)
    apply_character_data(character)
    items.clear()
    talisman = talisman_item.duplicate()
    talisman_ready_at = 0.0
    if _item_runtime != null and is_instance_valid(_item_runtime):
        _item_runtime.clear()
    _syncing_item_snapshot = true
    for raw_id in item_ids:
        var item_id := str(raw_id)
        var item := ItemDatabase.get_item(item_id)
        if item.is_empty():
            continue
        items.append(item_id)
        if _item_runtime != null and is_instance_valid(_item_runtime):
            _item_runtime.add_item(item)
        ItemDatabase.apply_item_effects(self, item)
        if _hex_item_multiplier() > 1.0:
            ItemDatabase.apply_item_effects(self, item)
    _syncing_item_snapshot = false
    health_changed.emit(current_health, maximum_health)

## ------------------------------------------------------------ hex augments

func apply_hex(hex_id: String) -> void:
    BattleAuthority.request_hex_choice(network_owner_id, hex_id)

func receive_authority_hex(hex_id: String) -> bool:
    if _hex_runtime == null or not is_instance_valid(_hex_runtime):
        return false
    var accepted := bool(_hex_runtime.call("add_hex", hex_id))
    if not accepted:
        return false
    hex_ids.append(hex_id)
    hex_changed.emit(hex_ids.duplicate())
    return true

func sync_hex_snapshot(ids: Array) -> void:
    hex_ids.clear()
    if _hex_runtime != null and is_instance_valid(_hex_runtime):
        _hex_runtime.call("reset_state")
        for raw_id in ids:
            var hex_id := str(raw_id)
            if bool(_hex_runtime.call("add_hex", hex_id)):
                hex_ids.append(hex_id)
    health_changed.emit(current_health, maximum_health)
    hex_changed.emit(hex_ids.duplicate())

func hex_skill_multiplier() -> float:
    var mult := _hex_double_cast_mult
    if _hex_runtime != null and is_instance_valid(_hex_runtime):
        mult *= float(_hex_runtime.call("skill_multiplier"))
    return mult

func hex_double_cast_slot(slot: int, ratio: float = 0.85) -> void:
    if current_health <= 0 or is_downed:
        return
    var script: Script = SKILL_SCRIPTS.get(character_id)
    if script == null:
        return
    _hex_double_cast_mult = ratio
    var cast_ok: bool = bool(script.cast(self, slot))
    _hex_double_cast_mult = 1.0
    if not cast_ok:
        return
    HeroSkillVfx.play(self, character_id, slot)
    _active_attack_id = BattleAuthority.begin_attack()
    _active_proc = 0.8
    _emit_skill_cast(_skill_cast_key(slot))

func reduce_skill_cooldowns(seconds: float) -> void:
    if seconds <= 0.0:
        return
    for index in _slot_cooldowns.size():
        _slot_cooldowns[index] = maxf(_slot_cooldowns[index] - seconds, 0.0)
    if _skill_timer > 0.0:
        _skill_timer = maxf(_skill_timer - seconds, 0.0)
    if _slot_cooldowns.size() > 0 and _slot_cooldowns[0] <= 0.0:
        can_skill = true

func _hex_attack_interval_multiplier() -> float:
    if _hex_runtime == null or not is_instance_valid(_hex_runtime):
        return 1.0
    return float(_hex_runtime.call("attack_interval_multiplier"))

func _hex_move_multiplier() -> float:
    if _hex_runtime == null or not is_instance_valid(_hex_runtime):
        return 1.0
    return float(_hex_runtime.call("move_speed_multiplier"))

func _hex_rage_multiplier() -> float:
    if _hex_runtime == null or not is_instance_valid(_hex_runtime):
        return 1.0
    return float(_hex_runtime.call("rage_multiplier"))

func _hex_gold_multiplier() -> float:
    if _hex_runtime == null or not is_instance_valid(_hex_runtime):
        return 1.0
    return float(_hex_runtime.call("gold_multiplier"))

func _hex_cooldown_multiplier() -> float:
    if _hex_runtime == null or not is_instance_valid(_hex_runtime):
        return 1.0
    return float(_hex_runtime.call("cooldown_multiplier"))

func _hex_dash_cooldown_multiplier() -> float:
    if _hex_runtime == null or not is_instance_valid(_hex_runtime):
        return 1.0
    return float(_hex_runtime.call("dash_cooldown_multiplier"))

func _hex_ult_is_free() -> bool:
    if _hex_runtime == null or not is_instance_valid(_hex_runtime):
        return false
    return bool(_hex_runtime.call("ult_is_free"))

func _hex_ult_cooldown_multiplier() -> float:
    if _hex_runtime == null or not is_instance_valid(_hex_runtime):
        return 1.0
    return float(_hex_runtime.call("ult_cooldown_multiplier"))

func _hex_item_multiplier() -> float:
    if _hex_runtime == null or not is_instance_valid(_hex_runtime):
        return 1.0
    return float(_hex_runtime.call("item_multiplier"))

func _use_talisman() -> void:
    if talisman.is_empty():
        return
    var now := Time.get_ticks_msec() / 1000.0
    if now < talisman_ready_at:
        return
    BattleAuthority.request_talisman_cast(
        network_owner_id, str(talisman.get("id", "")), global_position, facing
    )
    talisman_ready_at = now + float(talisman.get("cooldown", 15.0))

func get_talisman_progress() -> float:
    if talisman.is_empty():
        return 0.0
    var now := Time.get_ticks_msec() / 1000.0
    if now >= talisman_ready_at:
        return 1.0
    var cooldown := maxf(float(talisman.get("cooldown", 15.0)), 0.1)
    return clampf(1.0 - (talisman_ready_at - now) / cooldown, 0.0, 1.0)

func receive_authority_talisman_effect(item_id: String, position_value: Vector2, direction: int) -> void:
    var data := ItemDatabase.get_talisman(item_id)
    if data.is_empty():
        return
    match str(data.get("effect_type", "")):
        "talisman_heal":
            BattleAuthority.request_heal(network_owner_id, int(data.get("value", 150)))
        "talisman_fire":
            _spawn_talisman_burst(position_value, direction, int(data.get("value", 70)))
        "talisman_dash":
            _talisman_dash(direction, float(data.get("value", 260)))

func _spawn_talisman_burst(position_value: Vector2, direction: int, damage: int) -> void:
    for enemy in get_tree().get_nodes_in_group("enemies"):
        var offset: Vector2 = enemy.global_position - position_value
        if offset.x * direction < -80.0:
            continue
        if absf(offset.x) <= 260.0 and absf(offset.y) <= 140.0:
            BattleAuthority.request_enemy_damage(enemy, damage, position_value)

func _talisman_dash(direction: int, distance: float) -> void:
    var target_position := global_position + Vector2(direction * distance, 0.0)
    global_position = target_position
    var controller := get_parent()
    if controller != null and controller.has_method("broadcast_player_position"):
        controller.broadcast_player_position(network_owner_id, global_position)
