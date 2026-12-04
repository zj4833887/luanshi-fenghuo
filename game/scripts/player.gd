extends CharacterBody2D

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const ItemRuntime := preload("res://game/scripts/combat/item_runtime.gd")
const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")

signal health_changed(current: int, maximum: int)
signal shield_changed(current: int)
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
var shield_points: int = 0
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
@onready var visual: Polygon2D = get_node_or_null("Visual") as Polygon2D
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
var _active_attack_id: int = 0
var _active_proc: float = 1.0
var _item_runtime: Node
var talisman: Dictionary = {}
var talisman_ready_at: float = 0.0
var _syncing_item_snapshot: bool = false
var _burn_tick_damage: int = 0
var _burn_time_left: float = 0.0
var _burn_tick_accum: float = 0.0

func _ready() -> void:
    current_health = maximum_health
    health_changed.emit(current_health, maximum_health)
    _item_runtime = ItemRuntime.new()
    _item_runtime.name = "ItemRuntime"
    add_child(_item_runtime)
    _item_runtime.setup(self)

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
    _apply_character_art()
    health_changed.emit(current_health, maximum_health)

func _apply_character_art() -> void:
    if sprite.has_method("set_actor_id"):
        sprite.display_height = 150.0
        sprite.set_actor_id(character_id)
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
    # Source art is 560x940 with the feet near the bottom; scale to ~1.35m tall.
    var target_height := 150.0
    var art_scale := target_height / float(texture.get_height())
    sprite.scale = Vector2(art_scale, art_scale)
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
        AudioDirector.play("jump", -6.0)

    if direction != 0:
        facing = 1 if direction > 0 else -1
        if sprite.has_method("set_facing"):
            sprite.set_facing(facing)
        else:
            sprite.flip_h = facing < 0
        attack_area.position.x = absf(attack_area.position.x) * facing

    if sprite.has_method("play_walk"):
        if absf(direction) > 0.05 and is_on_floor():
            sprite.play_walk()
        else:
            sprite.play_idle()

    if Input.is_action_just_pressed("ultimate") and rage >= ultimate_rage_cost and not is_ultimate_active:
        _use_ultimate()
    if Input.is_action_just_pressed("talisman") and not talisman.is_empty():
        _use_talisman()

    if Input.is_action_just_pressed("dash") and can_dash:
        _start_dash()
    elif Input.is_action_just_pressed("attack") and can_attack:
        _attack()
    elif Input.is_action_just_pressed("skill") and can_skill:
        _use_skill()

    move_and_slide()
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

func _process(delta: float) -> void:
    _tick_burn(delta)
    if _shake_strength > 0.0:
        _shake_strength = maxf(_shake_strength - 48.0 * delta, 0.0)
        camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_strength
    else:
        camera.offset = Vector2.ZERO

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
    _active_attack_id = BattleAuthority.begin_attack()
    _active_proc = 1.0
    if sprite.has_method("play_attack"):
        sprite.play_attack(maxf(attack_cooldown * 0.9, 0.22))
    AudioDirector.play_varied("slash")
    _spawn_attack_slash()
    _deal_damage("basic")
    await get_tree().create_timer(attack_cooldown, true, false, true).timeout
    can_attack = true

func _deal_damage(attack_kind: String = "basic") -> void:
    var hit_any: bool = false
    var targets: Array[Node] = []
    for body in attack_area.get_overlapping_bodies():
        if body == self:
            continue
        targets.append(body)
    for body in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(body) or targets.has(body):
            continue
        if body.has_method("take_damage") and _in_attack_arc(body.global_position):
            targets.append(body)
    for body in targets:
        if body.has_method("take_damage"):
            body.take_damage(attack_damage, global_position)
            _spawn_hit_effect(body.global_position)
            _spawn_damage_number(body.global_position, attack_damage)
            _emit_hit_event(body, attack_damage, attack_kind)
            hit_any = true
    if hit_any:
        _shake_camera()
        _start_hit_stop()
        AudioDirector.play_varied("hit")
        InputSetup.vibrate(0.35, 0.55, 0.08)
    add_rage(3)

func _in_attack_arc(target_position: Vector2) -> bool:
    var offset: Vector2 = target_position - global_position
    if offset.x * float(facing) < -12.0:
        return false
    return absf(offset.x) <= attack_range + 40.0 and absf(offset.y) <= attack_range

func _spawn_attack_slash() -> void:
    var slash := SKILL_SLASH_SCENE.instantiate()
    slash.lifetime = 0.14
    slash.scale = Vector2(facing * 0.8, 0.8)
    slash.modulate = Color(1.0, 0.95, 0.75, 0.85)
    get_parent().add_child(slash)
    slash.global_position = global_position + Vector2(facing * 50.0, -42.0)

func _emit_hit_event(target: Node, amount: int, attack_kind: String) -> void:
    if CombatEventBus == null:
        return
    var target_id := int(target.get_instance_id())
    var is_crit := attack_kind == "skill" and character_id == "huangzhong"
    if BattleAuthority.is_authority:
        CombatEventBus.emit_event("hit", self, {
            "target": target,
            "target_id": target_id,
            "amount": amount,
            "attack_kind": attack_kind,
            "attack_id": _active_attack_id,
            "proc": _active_proc,
            "crit": is_crit,
            "position": target.global_position
        })
        if is_crit:
            CombatEventBus.emit_event("crit", self, {
                "target": target,
                "target_id": target_id,
                "amount": amount,
                "attack_kind": attack_kind,
                "attack_id": _active_attack_id,
                "proc": _active_proc,
                "position": target.global_position
            })
    else:
        BattleAuthority.request_hit_event(
            network_owner_id,
            str(target.get_path()),
            amount,
            attack_kind,
            _active_attack_id,
            _active_proc,
            is_crit
        )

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
    _shake_strength = 9.0

func _start_hit_stop() -> void:
    if _hit_stop_active:
        return
    _hit_stop_active = true
    Engine.time_scale = 0.05
    await get_tree().create_timer(0.05, true, false, true).timeout
    Engine.time_scale = 1.0
    _hit_stop_active = false

func _shake_camera_strong() -> void:
    _shake_strength = 15.0

func _start_dash() -> void:
    can_dash = false
    is_dashing = true
    velocity = Vector2(facing * dash_speed, 0)
    AudioDirector.play_varied("dash", -4.0)
    InputSetup.vibrate(0.15, 0.25, 0.06)
    await get_tree().create_timer(dash_duration, true, false, true).timeout
    is_dashing = false
    await get_tree().create_timer(dash_cooldown, true, false, true).timeout
    can_dash = true

func _use_skill() -> void:
    can_skill = false
    _skill_timer = skill_cooldown
    AudioDirector.play_varied("slash_heavy", -2.0)
    var hit_any: bool = false
    _active_attack_id = BattleAuthority.begin_attack()
    _active_proc = 0.8
    _emit_skill_cast("skill")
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
                    _emit_hit_event(body, skill_damage, "skill")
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
                    _emit_hit_event(body, skill_damage, "skill")
                    hit_any = true
        "zhangfei":
            var roar_radius := 140.0
            for body in get_tree().get_nodes_in_group("enemies"):
                var offset: Vector2 = body.global_position - global_position
                if offset.length() <= roar_radius:
                    body.take_damage(skill_damage, global_position)
                    _spawn_hit_effect(body.global_position)
                    _spawn_damage_number(body.global_position, skill_damage)
                    _emit_hit_event(body, skill_damage, "skill")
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
                    _emit_hit_event(body, skill_damage, "skill")
                    hit_any = true
        "zhugeliang":
            var burn_radius := 110.0
            for body in get_tree().get_nodes_in_group("enemies"):
                var offset: Vector2 = body.global_position - global_position
                if offset.length() <= burn_radius:
                    body.take_damage(skill_damage, global_position)
                    _spawn_hit_effect(body.global_position)
                    _spawn_damage_number(body.global_position, skill_damage)
                    _emit_hit_event(body, skill_damage, "skill")
                    hit_any = true
        "huaxiong":
            var smash_radius := 150.0
            for body in get_tree().get_nodes_in_group("enemies"):
                var offset: Vector2 = body.global_position - global_position
                if absf(offset.x) <= smash_radius and absf(offset.y) <= 110.0:
                    body.take_damage(skill_damage, global_position)
                    _spawn_hit_effect(body.global_position)
                    _spawn_damage_number(body.global_position, skill_damage)
                    _emit_hit_event(body, skill_damage, "skill")
                    hit_any = true

    if hit_any:
        _shake_camera()
        _start_hit_stop()
        AudioDirector.play("hit_crit", -2.0)
        InputSetup.vibrate(0.5, 0.8, 0.12)
    add_rage(12)

    await get_tree().create_timer(skill_cooldown, true, false, true).timeout
    can_skill = true

func get_skill_progress() -> float:
    if can_skill:
        return 1.0
    return clampf(1.0 - _skill_timer / skill_cooldown, 0.0, 1.0)

func _use_ultimate() -> void:
    is_ultimate_active = true
    _active_attack_id = BattleAuthority.begin_attack()
    _active_proc = 1.0
    AudioDirector.play("slash_heavy", 0.0)
    AudioDirector.play("boss_roar", -10.0)
    InputSetup.vibrate(0.8, 1.0, 0.4)
    _emit_skill_cast("ultimate")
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
                body.take_damage(ultimate_damage, global_position)
                _spawn_hit_effect(body.global_position)
                _spawn_damage_number(body.global_position, ultimate_damage)
                _emit_hit_event(body, ultimate_damage, "ultimate")
                hit_any = true
        if hit_any:
            _shake_camera()
            _start_hit_stop()
            AudioDirector.play("hit_crit", -1.0)

    is_ultimate_active = false

func _emit_skill_cast(skill_name: String) -> void:
    BattleAuthority.request_skill_cast(
        network_owner_id, character_id, skill_name, global_position
    )

func take_damage(amount: int, source_position: Vector2 = global_position) -> void:
    if _syncing_item_snapshot:
        return
    BattleAuthority.request_player_damage(network_owner_id, amount, source_position)

func receive_authority_player_damage(amount: int, source_position: Vector2) -> void:
    if current_health <= 0 or is_ultimate_active:
        return
    if shield_points > 0:
        var absorbed := mini(shield_points, amount)
        shield_points -= absorbed
        amount -= absorbed
        shield_changed.emit(shield_points)
        BattleAuthority.broadcast_player_shield(network_owner_id, shield_points)
    if amount <= 0:
        return
    current_health = maxi(current_health - amount, 0)
    health_changed.emit(current_health, maximum_health)
    AudioDirector.play_varied("hurt", -3.0)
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
        AudioDirector.play("death")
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

func add_shield(amount: int) -> void:
    if current_health <= 0 or amount <= 0:
        return
    shield_points = mini(shield_points + amount, get_shield_cap())
    shield_changed.emit(shield_points)

func get_shield_cap() -> int:
    return maxi(int(maximum_health * 0.4), 1)

func receive_authority_shield(current: int) -> void:
    shield_points = clampi(current, 0, get_shield_cap())
    shield_changed.emit(shield_points)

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
    _syncing_item_snapshot = false
    health_changed.emit(current_health, maximum_health)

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
