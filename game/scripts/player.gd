extends CharacterBody2D

const ItemDatabase := preload("res://game/scripts/item_database.gd")

signal health_changed(current: int, maximum: int)
signal died
signal gold_changed(current: int)
signal item_acquired(item_id: String, item_name: String)
signal rage_changed(current: int, maximum: int)
signal ultimate_used
signal owner_ready(is_local: bool)

@export var move_speed: float = 320.0
@export var jump_speed: float = 620.0
@export var maximum_health: int = 1200
@export var attack_damage: int = 40
@export var attack_range: float = 64.0
@export var attack_cooldown: float = 0.45
@export var dash_speed: float = 900.0
@export var dash_duration: float = 0.12
@export var dash_cooldown: float = 1.2
@export var skill_damage: int = 90
@export var skill_cooldown: float = 8.0
@export var skill_range_x: float = 96.0
@export var skill_range_y: float = 40.0
@export var ultimate_damage: int = 120
@export var ultimate_rage_cost: int = 100
@export var ultimate_radius: float = 160.0
@export var ultimate_hit_delay: float = 0.25

var current_health: int
var gold: int = 0
var items: Array[String] = []
var can_attack: bool = true
var can_dash: bool = true
var is_dashing: bool = false
var can_skill: bool = true
var is_ultimate_active: bool = false
var rage: int = 0
var facing: int = 1
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var attack_area: Area2D = $AttackArea
@onready var attack_collision: CollisionShape2D = $AttackArea/CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D
@onready var camera: Camera2D = $Camera2D

const HIT_EFFECT_SCENE := preload("res://game/scenes/vfx/hit_effect.tscn")
const DAMAGE_NUMBER_SCENE := preload("res://game/scenes/vfx/damage_number.tscn")
const SKILL_SLASH_SCENE := preload("res://game/scenes/vfx/skill_slash.tscn")
const ULTIMATE_SLASH_SCENE := preload("res://game/scenes/vfx/ultimate_slash.tscn")

var _shake_strength: float = 0.0
var _hit_stop_active: bool = false
var _skill_timer: float = 0.0
var _ultimate_timer: float = 0.0
var character_id: String = "guanyu"
var character_name: String = "关羽"
var character_role: String = "近战重型"
var network_owner_id: int = 1
var is_local_player: bool = false
var _position_sync_timer: float = 0.0

func _ready() -> void:
    current_health = maximum_health
    health_changed.emit(current_health, maximum_health)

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
    owner_ready.emit(local)

func apply_character_data(character: Dictionary) -> void:
    character_id = character.get("id", character_id)
    character_name = character.get("name", character_name)
    character_role = character.get("role", character_role)
    maximum_health = int(character.get("health", maximum_health))
    current_health = maximum_health
    attack_damage = int(character.get("damage", attack_damage))
    move_speed = float(character.get("speed", move_speed))
    skill_damage = int(character.get("skill_damage", skill_damage))
    skill_cooldown = float(character.get("skill_cooldown", skill_cooldown))
    skill_range_x = float(character.get("skill_range_x", skill_range_x))
    skill_range_y = float(character.get("skill_range_y", skill_range_y))
    ultimate_damage = int(character.get("ultimate_damage", ultimate_damage))
    ultimate_radius = float(character.get("ultimate_radius", ultimate_radius))
    health_changed.emit(current_health, maximum_health)

func _physics_process(delta: float) -> void:
    if not is_local_player:
        return
    if _ultimate_timer > 0.0:
        _ultimate_timer = maxf(_ultimate_timer - delta, 0.0)
    if is_dashing:
        velocity.y += gravity * delta * 0.25
        move_and_slide()
        return

    var direction := Input.get_axis("move_left", "move_right")
    if is_ultimate_active:
        direction = 0.0
    velocity.x = direction * move_speed

    if not is_on_floor():
        velocity.y += gravity * delta
    elif Input.is_action_just_pressed("jump"):
        velocity.y = -jump_speed

    if direction != 0:
        facing = 1 if direction > 0 else -1
        sprite.flip_h = facing < 0
        attack_area.position.x = absf(attack_area.position.x) * facing

    if Input.is_action_just_pressed("ultimate") and rage >= ultimate_rage_cost and not is_ultimate_active:
        _use_ultimate()

    if Input.is_action_just_pressed("dash") and can_dash:
        _start_dash()
    elif Input.is_action_just_pressed("attack") and can_attack:
        _attack()
    elif Input.is_action_just_pressed("skill") and can_skill:
        _use_skill()

    move_and_slide()
    _position_sync_timer -= delta
    if _position_sync_timer <= 0.0 and NetworkManager.is_network_active():
        _position_sync_timer = 0.05
        var controller := get_parent()
        if controller != null and controller.has_method("broadcast_player_position"):
            controller.broadcast_player_position(network_owner_id, global_position)

func _process(delta: float) -> void:
    if _shake_strength > 0.0:
        _shake_strength = maxf(_shake_strength - 48.0 * delta, 0.0)
        camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_strength
    else:
        camera.offset = Vector2.ZERO

func _attack() -> void:
    can_attack = false
    _deal_damage()
    await get_tree().create_timer(attack_cooldown).timeout
    can_attack = true

func _deal_damage() -> void:
    var hit_any: bool = false
    for body in attack_area.get_overlapping_bodies():
        if body == self:
            continue
        if body.has_method("take_damage"):
            body.take_damage(attack_damage, global_position)
            _spawn_hit_effect(body.global_position)
            _spawn_damage_number(body.global_position, attack_damage)
            hit_any = true
    if hit_any:
        _shake_camera()
        _start_hit_stop()
    add_rage(3)

func add_rage(amount: int) -> void:
    rage = clampi(rage + amount, 0, 100)
    rage_changed.emit(rage, 100)

func _spawn_hit_effect(position: Vector2) -> void:
    var effect := HIT_EFFECT_SCENE.instantiate()
    get_parent().add_child(effect)
    effect.global_position = position

func _spawn_damage_number(position: Vector2, amount: int) -> void:
    var damage_number := DAMAGE_NUMBER_SCENE.instantiate()
    get_parent().add_child(damage_number)
    damage_number.global_position = position + Vector2(0, -48)
    damage_number.set_amount(amount)

func _shake_camera() -> void:
    _shake_strength = 7.0

func _start_hit_stop() -> void:
    if _hit_stop_active:
        return
    _hit_stop_active = true
    Engine.time_scale = 0.05
    await get_tree().create_timer(0.05, true, false, true).timeout
    Engine.time_scale = 1.0
    _hit_stop_active = false

func _start_dash() -> void:
    can_dash = false
    is_dashing = true
    velocity = Vector2(facing * dash_speed, 0)
    await get_tree().create_timer(dash_duration).timeout
    is_dashing = false
    await get_tree().create_timer(dash_cooldown).timeout
    can_dash = true

func _use_skill() -> void:
    can_skill = false
    _skill_timer = skill_cooldown
    var hit_any: bool = false
    match character_id:
        "guanyu":
            var slash := SKILL_SLASH_SCENE.instantiate()
            get_parent().add_child(slash)
            slash.global_position = global_position + Vector2(facing * 48.0, 0)
            slash.scale.x = facing
            for body in get_tree().get_nodes_in_group("enemies"):
                var offset: Vector2 = body.global_position - global_position
                if offset.x * facing < 0.0:
                    continue
                if absf(offset.x) <= skill_range_x + 48.0 and absf(offset.y) <= skill_range_y + 40.0:
                    body.take_damage(skill_damage, global_position)
                    _spawn_hit_effect(body.global_position)
                    _spawn_damage_number(body.global_position, skill_damage)
                    hit_any = true
        "zhaoyun":
            var pierce_width := 40.0
            var pierce_length := 220.0
            for body in get_tree().get_nodes_in_group("enemies"):
                var offset: Vector2 = body.global_position - global_position
                if offset.x * facing < 0.0:
                    continue
                if absf(offset.x) <= pierce_length and absf(offset.y) <= pierce_width:
                    body.take_damage(skill_damage, global_position)
                    _spawn_hit_effect(body.global_position)
                    _spawn_damage_number(body.global_position, skill_damage)
                    hit_any = true
        "zhangfei":
            var roar_radius := 140.0
            for body in get_tree().get_nodes_in_group("enemies"):
                var offset: Vector2 = body.global_position - global_position
                if offset.length() <= roar_radius:
                    body.take_damage(skill_damage, global_position)
                    _spawn_hit_effect(body.global_position)
                    _spawn_damage_number(body.global_position, skill_damage)
                    hit_any = true
        "huangzhong":
            var arrow_width := 36.0
            var arrow_length := 380.0
            for body in get_tree().get_nodes_in_group("enemies"):
                var offset: Vector2 = body.global_position - global_position
                if offset.x * facing < 0.0:
                    continue
                if absf(offset.x) <= arrow_length and absf(offset.y) <= arrow_width:
                    body.take_damage(skill_damage, global_position)
                    _spawn_hit_effect(body.global_position)
                    _spawn_damage_number(body.global_position, skill_damage)
                    hit_any = true
        "zhugeliang":
            var burn_radius := 110.0
            for body in get_tree().get_nodes_in_group("enemies"):
                var offset: Vector2 = body.global_position - global_position
                if offset.length() <= burn_radius:
                    body.take_damage(skill_damage, global_position)
                    _spawn_hit_effect(body.global_position)
                    _spawn_damage_number(body.global_position, skill_damage)
                    hit_any = true
        "huatuo":
            var heal_radius := 120.0
            heal(skill_damage)
            for body in get_tree().get_nodes_in_group("enemies"):
                var offset: Vector2 = body.global_position - global_position
                if offset.length() <= heal_radius:
                    body.take_damage(int(skill_damage * 0.3), global_position)
                    _spawn_hit_effect(body.global_position)
                    hit_any = true

    if hit_any:
        _shake_camera()
        _start_hit_stop()
    add_rage(12)

    await get_tree().create_timer(skill_cooldown).timeout
    can_skill = true

func get_skill_progress() -> float:
    if can_skill:
        return 1.0
    return clampf(1.0 - _skill_timer / skill_cooldown, 0.0, 1.0)

func _use_ultimate() -> void:
    is_ultimate_active = true
    rage -= ultimate_rage_cost
    rage_changed.emit(rage, 100)
    ultimate_used.emit()
    _ultimate_timer = 1.5

    var slash := ULTIMATE_SLASH_SCENE.instantiate()
    get_parent().add_child(slash)
    slash.global_position = global_position

    for hit_index in 3:
        await get_tree().create_timer(ultimate_hit_delay).timeout
        if current_health <= 0:
            break
        var hit_any := false
        for body in get_tree().get_nodes_in_group("enemies"):
            var offset: Vector2 = body.global_position - global_position
            if absf(offset.x) <= ultimate_radius and absf(offset.y) <= ultimate_radius:
                body.take_damage(ultimate_damage, global_position)
                _spawn_hit_effect(body.global_position)
                _spawn_damage_number(body.global_position, ultimate_damage)
                hit_any = true
        if hit_any:
            _shake_camera()
            _start_hit_stop()

    is_ultimate_active = false

func take_damage(amount: int, source_position: Vector2 = global_position) -> void:
    BattleAuthority.request_player_damage(network_owner_id, amount, source_position)

func receive_authority_player_damage(amount: int, source_position: Vector2) -> void:
    if current_health <= 0 or is_ultimate_active:
        return
    current_health = maxi(current_health - amount, 0)
    health_changed.emit(current_health, maximum_health)
    var knockback_direction := signf(global_position.x - source_position.x)
    velocity.x += knockback_direction * 160.0
    add_rage(4)
    BattleAuthority.broadcast_player_health(network_owner_id, current_health, maximum_health)
    if current_health == 0:
        died.emit()
        queue_free()

func receive_authority_player_health(current: int, maximum: int) -> void:
    if current_health <= 0:
        return
    maximum_health = maximum
    current_health = current
    health_changed.emit(current_health, maximum_health)
    if current_health == 0:
        died.emit()
        queue_free()

func heal(amount: int) -> void:
    if current_health <= 0:
        return
    current_health = mini(current_health + amount, maximum_health)
    health_changed.emit(current_health, maximum_health)

func add_gold(amount: int) -> void:
    BattleAuthority.request_gold(network_owner_id, amount)

func receive_authority_gold(amount: int) -> void:
    gold += amount
    gold_changed.emit(gold)

func apply_item(item: Dictionary) -> void:
    BattleAuthority.request_item(network_owner_id, item)

func receive_authority_item(item: Dictionary) -> void:
    var item_id: String = item["id"]
    var item_name: String = item["name"]
    items.append(item_id)
    ItemDatabase.apply_item_effects(self, item)
    item_acquired.emit(item_id, item_name)
