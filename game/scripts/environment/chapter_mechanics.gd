extends Node2D

const FIRE_SPREAD := preload("res://game/scripts/environment/fire_spread.gd")
const NIGHT_VISION := preload("res://game/scripts/environment/night_vision.gd")
const WIND_ZONE := preload("res://game/scripts/environment/wind_zone.gd")
const POISON_ZONE := preload("res://game/scripts/environment/poison_zone.gd")
const SIEGE_BARRAGE := preload("res://game/scripts/environment/siege_barrage.gd")
const FROST_FIELD := preload("res://game/scripts/environment/frost_field.gd")

const MECHANIC_CONFIG := {
    "chapter2": {
        "fire": {
            "enabled": true,
            "sources": [
                Vector2(720, 590), Vector2(1160, 600), Vector2(1560, 590),
                Vector2(1980, 610), Vector2(2380, 595),
            ],
            "spread_radius": 230.0,
            "spread_interval": 3.2,
            "max_fires": 10,
            "fire_radius": 92.0,
            "damage_interval": 1.0,
            "player_damage": 16,
            "enemy_damage": 14,
        },
    },
    "chapter3": {
        "night": {
            "enabled": true,
            "vision_radius": 500.0,
            "enemy_fade_radius": 120.0,
        },
    },
    "chapter4": {
        "wind": {
            "enabled": true,
            "initial_angle_degrees": -16.0,
            "strength": 105.0,
            "change_interval": 9.0,
            "angle_variance_degrees": 32.0,
        },
    },
    "chapter5": {
        "siege": {
            "enabled": true,
            "volley_interval": 4.4,
            "telegraph_time": 1.15,
            "volley_radius": 120.0,
            "arrows_per_volley": 8,
            "player_damage": 24,
            "enemy_damage": 15,
            "max_pending": 5,
        },
    },
    "hidden_nazhong": {
        "poison": {
            "enabled": true,
            "zones": [Vector2(720, 600), Vector2(1320, 600), Vector2(2020, 600)],
            "zone_radius": 210.0,
            "damage_interval": 1.0,
            "damage_per_tick": 12,
            "slow_ratio": 0.32,
            "slow_duration": 1.4,
        },
    },
    "hidden_beimang": {
        "frost": {
            "enabled": true,
            "zone_count": 3,
            "zone_radius": 195.0,
            "damage_interval": 1.2,
            "damage_per_tick": 9,
            "slow_ratio": 0.42,
            "slow_duration": 1.2,
            "drift_speed": 28.0,
            "drift_interval": 3.5,
            "projectile_drag": 0.45,
        },
    },
}

## Base tuning shared by every level that mounts a mechanic. Chapter and level
## tables below are layered on top so combos do not need copy-pasted configs.
const MECHANIC_DEFAULTS := {
    "fire": {
        "enabled": true,
        "sources": [
            Vector2(720, 590), Vector2(1160, 600), Vector2(1560, 590),
            Vector2(1980, 610), Vector2(2380, 595),
        ],
        "spread_radius": 230.0,
        "spread_interval": 3.2,
        "max_fires": 10,
        "fire_radius": 92.0,
        "damage_interval": 1.0,
        "player_damage": 16,
        "enemy_damage": 14,
    },
    "night": {
        "enabled": true,
        "vision_radius": 500.0,
        "enemy_fade_radius": 120.0,
    },
    "wind": {
        "enabled": true,
        "initial_angle_degrees": -16.0,
        "strength": 105.0,
        "change_interval": 9.0,
        "angle_variance_degrees": 32.0,
    },
    "poison": {
        "enabled": true,
        "zones": [Vector2(720, 600), Vector2(1320, 600), Vector2(2020, 600)],
        "zone_radius": 210.0,
        "damage_interval": 1.0,
        "damage_per_tick": 12,
        "slow_ratio": 0.32,
        "slow_duration": 1.4,
    },
    "siege": {
        "enabled": true,
        "volley_interval": 4.4,
        "telegraph_time": 1.15,
        "volley_radius": 120.0,
        "arrows_per_volley": 8,
        "player_damage": 24,
        "enemy_damage": 15,
        "max_pending": 5,
    },
    "frost": {
        "enabled": true,
        "zone_count": 3,
        "zone_radius": 195.0,
        "damage_interval": 1.2,
        "damage_per_tick": 9,
        "slow_ratio": 0.42,
        "slow_duration": 1.2,
        "drift_speed": 28.0,
        "drift_interval": 3.5,
        "projectile_drag": 0.45,
    },
}

const CHAPTER_MECHANIC_IDS := {
    "chapter2": ["fire"],
    "chapter3": ["night"],
    "chapter4": ["wind"],
    "chapter5": ["siege"],
    "hidden_nazhong": ["poison"],
    "hidden_beimang": ["frost"],
}

## Per-level overrides. A level can add a second mechanic (fire ships get wind
## plus fire, Qishan's last stand gets siege plus fire) without changing the
## chapter's default identity.
const LEVEL_MECHANIC_IDS := {
    "c2_night": ["fire", "night"],
    "c4_fire_ship": ["wind", "fire"],
    "c4_chain": ["wind", "fire"],
    "c5_final": ["siege", "fire"],
}

const LEVEL_CONFIG_OVERRIDES := {
    "c2_hulao": {"fire": {"max_fires": 12, "spread_interval": 2.8}},
    "c2_night": {"fire": {"max_fires": 8}, "night": {"vision_radius": 420.0}},
    "c3_night": {"night": {"vision_radius": 360.0, "enemy_fade_radius": 90.0}},
    "c4_fire_ship": {
        "wind": {"strength": 145.0},
        "fire": {"max_fires": 12, "fire_radius": 104.0},
    },
    "c4_chain": {
        "wind": {"change_interval": 7.0},
        "fire": {"spread_interval": 2.2, "max_fires": 14},
    },
    "c5_final": {
        "siege": {
            "volley_interval": 3.4,
            "arrows_per_volley": 10,
            "max_pending": 7,
        },
        "fire": {"max_fires": 8, "spread_interval": 3.0},
    },
    "n1_poison": {"poison": {"damage_per_tick": 14, "zone_radius": 225.0}},
    "b1_ritual": {"frost": {"zone_count": 4, "projectile_drag": 0.6}},
}

## Short in-game tips copied from docs/tutorial-tips.md. Each mechanic has one
## trigger line and one response line, both kept under 20 characters.
const TUTORIAL_TIPS := {
    "fire": {"trigger": "火起！别站在火里", "response": "火会扩散，边打边挪"},
    "night": {"trigger": "夜袭，视野受限", "response": "靠近敌人才能看清"},
    "wind": {"trigger": "风向变了，箭会飘", "response": "瞄的时候留出偏移"},
    "siege": {"trigger": "箭雨来袭，看红圈", "response": "见圈就闪，落地再上"},
    "poison": {"trigger": "瘴气！掉血还减速", "response": "绕开绿雾，别久留"},
    "frost": {"trigger": "冰雾伤身又冻箭", "response": "避开冰区，留位移"},
}

var _mechanic_nodes: Dictionary = {}
var _objective_manager: Node
var _hint_cooldown: float = 0.0
var _tips_shown: Dictionary = {}

static func get_mechanic_ids(chapter_value: String, level_value: String = "") -> Array[String]:
    var result: Array[String] = []
    var source: Array = LEVEL_MECHANIC_IDS.get(
        level_value, CHAPTER_MECHANIC_IDS.get(chapter_value, [])
    )
    for mechanic_id in source:
        result.append(str(mechanic_id))
    return result

static func get_mechanic_config(
    chapter_value: String, level_value: String, mechanic_id: String
) -> Dictionary:
    var result: Dictionary = {}
    var defaults: Dictionary = MECHANIC_DEFAULTS.get(mechanic_id, {})
    for key in defaults.keys():
        result[key] = defaults[key]
    var chapter_config: Dictionary = MECHANIC_CONFIG.get(chapter_value, {}).get(mechanic_id, {})
    for key in chapter_config.keys():
        result[key] = chapter_config[key]
    var level_config: Dictionary = LEVEL_CONFIG_OVERRIDES.get(level_value, {}).get(mechanic_id, {})
    for key in level_config.keys():
        result[key] = level_config[key]
    return result

func setup(chapter_value: String, level_value: String, objective_manager_value: Node = null, seed_value: int = 0) -> void:
    _objective_manager = objective_manager_value
    for mechanic_id in get_mechanic_ids(chapter_value, level_value):
        if _mechanic_nodes.has(mechanic_id):
            continue
        var config: Dictionary = get_mechanic_config(chapter_value, level_value, mechanic_id)
        if not bool(config.get("enabled", false)):
            continue
        match str(mechanic_id):
            "fire":
                _setup_fire(config, seed_value)
            "night":
                _setup_night(config)
            "wind":
                _setup_wind(config, seed_value)
            "poison":
                _setup_poison(config)
            "siege":
                _setup_siege(config, seed_value)
            "frost":
                _setup_frost(config, seed_value)

func has_mechanic(mechanic_id: String) -> bool:
    return _mechanic_nodes.has(mechanic_id)

func get_mechanic(mechanic_id: String) -> Node:
    return _mechanic_nodes.get(mechanic_id, null)

func get_active_mechanic_ids() -> Array[String]:
    var result: Array[String] = []
    for mechanic_id in _mechanic_nodes.keys():
        result.append(str(mechanic_id))
    return result

func get_wind_offset(delta: float) -> Vector2:
    var wind := get_mechanic("wind")
    if wind == null or not is_instance_valid(wind):
        return Vector2.ZERO
    return wind.get_wind_offset(delta)

func get_wind_state() -> Dictionary:
    var wind := get_mechanic("wind")
    if wind == null or not is_instance_valid(wind):
        return {}
    return wind.get_wind_state()

func _process(delta: float) -> void:
    _hint_cooldown = maxf(_hint_cooldown - delta, 0.0)

func _setup_fire(config: Dictionary, seed_value: int) -> void:
    var fire := FIRE_SPREAD.new()
    fire.name = "FireSpread"
    fire.spread_radius = float(config.get("spread_radius", 220.0))
    fire.spread_interval = float(config.get("spread_interval", 2.8))
    fire.max_fires = int(config.get("max_fires", 9))
    fire.fire_radius = float(config.get("fire_radius", 96.0))
    fire.damage_interval = float(config.get("damage_interval", 1.0))
    fire.player_damage = int(config.get("player_damage", 18))
    fire.enemy_damage = int(config.get("enemy_damage", 14))
    fire.setup(config.get("sources", []), seed_value)
    add_child(fire)
    _mechanic_nodes["fire"] = fire
    fire.fire_ignited.connect(_on_fire_ignited)

func _setup_night(config: Dictionary) -> void:
    var night := NIGHT_VISION.new()
    night.name = "NightVision"
    night.vision_radius = float(config.get("vision_radius", 360.0))
    night.enemy_fade_radius = float(config.get("enemy_fade_radius", 80.0))
    add_child(night)
    _mechanic_nodes["night"] = night
    var local_player := BattleAuthority.find_local_player()
    if local_player != null and local_player is Node2D:
        night.set_vision_target(local_player)
    _maybe_show_tip_sequence("night", 2.2, 2.4)

func _setup_wind(config: Dictionary, seed_value: int) -> void:
    var wind := WIND_ZONE.new()
    wind.name = "WindZone"
    wind.initial_angle_degrees = float(config.get("initial_angle_degrees", -18.0))
    wind.strength = float(config.get("strength", 110.0))
    wind.change_interval = float(config.get("change_interval", 8.0))
    wind.angle_variance_degrees = float(config.get("angle_variance_degrees", 28.0))
    wind.setup(seed_value)
    add_child(wind)
    _mechanic_nodes["wind"] = wind
    _maybe_show_tip_sequence("wind", 2.2, 2.4)
    wind.wind_changed.connect(_on_wind_changed)

func _setup_poison(config: Dictionary) -> void:
    var poison := POISON_ZONE.new()
    poison.name = "PoisonZone"
    poison.zone_radius = float(config.get("zone_radius", 220.0))
    poison.damage_interval = float(config.get("damage_interval", 1.0))
    poison.damage_per_tick = int(config.get("damage_per_tick", 14))
    poison.slow_ratio = float(config.get("slow_ratio", 0.35))
    poison.slow_duration = float(config.get("slow_duration", 1.4))
    poison.setup(config.get("zones", []))
    add_child(poison)
    _mechanic_nodes["poison"] = poison
    poison.local_zone_changed.connect(_on_poison_changed)

func _setup_siege(config: Dictionary, seed_value: int) -> void:
    var siege := SIEGE_BARRAGE.new()
    siege.name = "SiegeBarrage"
    siege.volley_interval = float(config.get("volley_interval", 4.6))
    siege.telegraph_time = float(config.get("telegraph_time", 1.15))
    siege.volley_radius = float(config.get("volley_radius", 120.0))
    siege.arrows_per_volley = int(config.get("arrows_per_volley", 7))
    siege.player_damage = int(config.get("player_damage", 22))
    siege.enemy_damage = int(config.get("enemy_damage", 14))
    siege.max_pending = int(config.get("max_pending", 5))
    siege.setup(seed_value)
    add_child(siege)
    _mechanic_nodes["siege"] = siege
    siege.volley_telegraphed.connect(_on_volley_telegraphed)

func _setup_frost(config: Dictionary, seed_value: int) -> void:
    var frost := FROST_FIELD.new()
    frost.name = "FrostField"
    frost.zone_count = int(config.get("zone_count", 3))
    frost.zone_radius = float(config.get("zone_radius", 195.0))
    frost.damage_interval = float(config.get("damage_interval", 1.2))
    frost.damage_per_tick = int(config.get("damage_per_tick", 9))
    frost.slow_ratio = float(config.get("slow_ratio", 0.42))
    frost.slow_duration = float(config.get("slow_duration", 1.2))
    frost.drift_speed = float(config.get("drift_speed", 28.0))
    frost.drift_interval = float(config.get("drift_interval", 3.5))
    frost.projectile_drag = float(config.get("projectile_drag", 0.45))
    frost.setup(seed_value)
    add_child(frost)
    _mechanic_nodes["frost"] = frost
    frost.local_frost_changed.connect(_on_frost_changed)

func _on_volley_telegraphed(_index: int, _position_value: Vector2) -> void:
    if not BattleAuthority.is_authority:
        return
    if _hint_cooldown > 0.0:
        return
    _maybe_show_tip_sequence("siege", 2.0, 2.4)

func _on_frost_changed(zone_index: int) -> void:
    if zone_index >= 0:
        _maybe_show_tip_sequence("frost", 2.2, 2.4)

func _on_fire_ignited(_index: int, position_value: Vector2) -> void:
    if not BattleAuthority.is_authority:
        return
    if position_value.distance_to(_get_player_focus()) > 900.0:
        return
    _maybe_show_tip_sequence("fire", 2.2, 2.4)

func _on_wind_changed(direction: Vector2, strength_value: float) -> void:
    if not BattleAuthority.is_authority:
        return
    if _tips_shown.has("wind"):
        _show_hint(str(TUTORIAL_TIPS["wind"]["trigger"]), 2.0)
    else:
        _maybe_show_tip_sequence("wind", 2.2, 2.4)

func _on_poison_changed(zone_index: int) -> void:
    if zone_index >= 0:
        _maybe_show_tip_sequence("poison", 2.2, 2.4)
    else:
        _show_hint(str(TUTORIAL_TIPS["poison"]["response"]), 1.8)

func _maybe_show_tip_sequence(
    mechanic_id: String, trigger_duration: float = 2.2, response_duration: float = 2.4
) -> void:
    if _tips_shown.has(mechanic_id):
        return
    var tip: Dictionary = TUTORIAL_TIPS.get(mechanic_id, {})
    if tip.is_empty():
        return
    _tips_shown[mechanic_id] = true
    _show_hint(str(tip.get("trigger", "")), trigger_duration)
    _show_tip_response_later(mechanic_id, response_duration)

func _show_tip_response_later(mechanic_id: String, duration: float) -> void:
    if not is_inside_tree():
        return
    await get_tree().create_timer(2.4).timeout
    if not is_inside_tree():
        return
    var tip: Dictionary = TUTORIAL_TIPS.get(mechanic_id, {})
    if tip.is_empty():
        return
    _show_hint(str(tip.get("response", "")), duration)

func _show_hint(text: String, duration: float) -> void:
    if _objective_manager == null or not is_instance_valid(_objective_manager):
        return
    if not _objective_manager.has_method("notify_mechanic_progress"):
        return
    if _hint_cooldown > 0.0 and text.begins_with("火起"):
        return
    _hint_cooldown = 1.0
    _objective_manager.notify_mechanic_progress(text, duration)

func _get_player_focus() -> Vector2:
    var local_player := BattleAuthority.find_local_player()
    if local_player != null and is_instance_valid(local_player):
        return local_player.global_position
    return Vector2(960.0, 540.0)

func _wind_label(angle_value: float) -> String:
    var normalized := fposmod(angle_value, 360.0)
    if normalized < 45.0 or normalized >= 315.0:
        return "东"
    if normalized < 135.0:
        return "南"
    if normalized < 225.0:
        return "西"
    return "北"

func _direction_label(direction: Vector2) -> String:
    if absf(direction.x) >= absf(direction.y):
        return "东风" if direction.x >= 0.0 else "西风"
    return "南风" if direction.y >= 0.0 else "北风"
