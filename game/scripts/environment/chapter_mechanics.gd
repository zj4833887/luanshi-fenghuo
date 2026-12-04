extends Node2D

const FIRE_SPREAD := preload("res://game/scripts/environment/fire_spread.gd")
const NIGHT_VISION := preload("res://game/scripts/environment/night_vision.gd")
const WIND_ZONE := preload("res://game/scripts/environment/wind_zone.gd")
const POISON_ZONE := preload("res://game/scripts/environment/poison_zone.gd")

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
}

const CHAPTER_MECHANIC_IDS := {
    "chapter2": ["fire"],
    "chapter3": ["night"],
    "chapter4": ["wind"],
    "hidden_nazhong": ["poison"],
}

var _mechanic_nodes: Dictionary = {}
var _objective_manager: Node
var _hint_cooldown: float = 0.0

func setup(chapter_value: String, level_value: String, objective_manager_value: Node = null, seed_value: int = 0) -> void:
    _objective_manager = objective_manager_value
    for mechanic_id in CHAPTER_MECHANIC_IDS.get(chapter_value, []):
        if _mechanic_nodes.has(mechanic_id):
            continue
        var config: Dictionary = MECHANIC_CONFIG.get(chapter_value, {}).get(mechanic_id, {})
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

func has_mechanic(mechanic_id: String) -> bool:
    return _mechanic_nodes.has(mechanic_id)

func get_mechanic(mechanic_id: String) -> Node:
    return _mechanic_nodes.get(mechanic_id, null)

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
    _show_hint("夜袭：视野受限，靠近以辨识敌情", 3.0)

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
    _show_hint("风向：%s 风，投射物将随风偏移" % _wind_label(wind.wind_angle_degrees), 3.0)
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

func _on_fire_ignited(_index: int, position_value: Vector2) -> void:
    if not BattleAuthority.is_authority:
        return
    if position_value.distance_to(_get_player_focus()) > 900.0:
        return
    _show_hint("火势蔓延！避开火区", 2.2)

func _on_wind_changed(direction: Vector2, strength_value: float) -> void:
    if not BattleAuthority.is_authority:
        return
    _show_hint(
        "风向转为%s，强度 %d" % [_direction_label(direction), int(strength_value)], 2.6
    )

func _on_poison_changed(zone_index: int) -> void:
    if zone_index >= 0:
        _show_hint("瘴气侵蚀：持续掉血并减速", 2.8)
    else:
        _show_hint("离开瘴气区域", 1.8)

func _show_hint(text: String, duration: float) -> void:
    if _objective_manager == null or not is_instance_valid(_objective_manager):
        return
    if not _objective_manager.has_method("notify_mechanic_progress"):
        return
    if _hint_cooldown > 0.0 and text.begins_with("火势"):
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
