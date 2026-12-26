extends RefCounted

## Visible spell/arrow read for ranged heroes. Each skill already resolves its
## damage through SkillEffects -> BattleAuthority, so this only draws the
## launch, flight and arrival VFX that used to be missing.

const BOLT_SCENE := preload("res://game/scenes/vfx/hero_bolt.tscn")
const CRIT_SHOCKWAVE := preload("res://game/scenes/vfx/crit_shockwave.tscn")
const SKILL_SLASH := preload("res://game/scenes/vfx/skill_slash.tscn")
const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")

const ARCHER_GOLD := Color(1.0, 0.86, 0.52, 1.0)
const ARCHER_ARC := Color(1.0, 0.96, 0.82, 1.0)
const ARCHER_EMBER := Color(1.0, 0.55, 0.22, 1.0)
const MAGE_JADE := Color(0.38, 0.95, 0.82, 1.0)
const MAGE_ARC := Color(0.82, 1.0, 0.94, 1.0)
const MAGE_FIRE := Color(1.0, 0.48, 0.2, 1.0)

static func play(player: Node, character_id: String, slot: int) -> void:
    if player == null or not player.is_inside_tree() or slot < 1 or slot > 4:
        return
    var host := player.get_parent()
    if host == null or not host.is_inside_tree():
        host = player.get_tree().root
    var character := CharacterDatabase.get_character(character_id)
    var actives: Array = character.get("actives", [])
    var key := ""
    if slot - 1 < actives.size():
        key = str(actives[slot - 1].get("key", ""))
    if key.is_empty():
        key = "skill_%d" % slot
    match character_id:
        "huangzhong":
            _play_huangzhong(player, host, key, slot)
        "zhugeliang":
            _play_zhugeliang(player, host, key, slot)

static func _origin(player: Node) -> Vector2:
    var depth := 0.0
    var raw = player.get("depth_offset")
    if raw != null:
        depth = float(raw)
    return player.global_position + Vector2(float(player.get("facing")) * 36.0, -110.0 + depth * 0.82)

static func _ground(player: Node) -> Vector2:
    var depth := 0.0
    var raw = player.get("depth_offset")
    if raw != null:
        depth = float(raw)
    return player.global_position + Vector2(0.0, depth * 0.82)

static func _spawn_bolt(
    player: Node,
    host: Node,
    from: Vector2,
    to: Vector2,
    properties: Dictionary,
    delay: float = 0.0
) -> void:
    var bolt := BOLT_SCENE.instantiate()
    for key in properties.keys():
        bolt.set(key, properties[key])
    host.add_child(bolt)
    if delay > 0.0:
        bolt.visible = false
        var tree := player.get_tree()
        await tree.create_timer(delay, true, false, true).timeout
        if not is_instance_valid(bolt):
            return
        bolt.visible = true
    bolt.launch(from, to)

static func _spawn_ring(host: Node, position: Vector2, color: Color, arc_color: Color, scale: float, intensity: float = 1.0) -> void:
    var ring := CRIT_SHOCKWAVE.instantiate()
    ring.set("ring_color", color)
    ring.set("arc_color", arc_color)
    ring.set("ring_scale", scale)
    ring.set("arc_scale", maxf(scale * 0.62, 0.04))
    ring.set("intensity", intensity)
    ring.add_to_group("skill_vfx")
    host.add_child(ring)
    ring.global_position = position

static func _play_huangzhong(player: Node, host: Node, key: String, slot: int) -> void:
    var face := 1.0 if int(player.get("facing")) >= 0 else -1.0
    var origin := _origin(player)
    var ground := _ground(player)
    match key:
        "pierce", "pierce_1", "pierce_2", "pierce_3", "pierce_4":
            var to := ground + Vector2(face * 420.0, 0.0)
            _spawn_bolt(player, host, origin, ground + Vector2(face * 420.0, -48.0), {
                "texture_path": "res://assets/vfx/arrow_04.png",
                "size_scale": 0.22, "speed": 2100.0,
                "tint": ARCHER_GOLD, "arrival_color": ARCHER_EMBER,
                "arrival_arc_color": ARCHER_ARC, "arrival_scale": 0.15,
                "arrival_intensity": 1.25,
            })
            _spawn_ring(host, to, ARCHER_EMBER, ARCHER_ARC, 0.13, 1.2)
        "rain", "rain_1", "rain_2", "rain_3", "rain_4":
            var center := ground + Vector2(face * 140.0, 0.0)
            for index in 5:
                var offset := Vector2(face * (index - 2) * 44.0, 0.0)
                var to := center + offset
                var from := to + Vector2(-face * 60.0, -170.0 - index * 22.0)
                _spawn_bolt(player, host, from, to, {
                    "texture_path": "res://assets/vfx/arrow_04.png",
                    "size_scale": 0.16, "speed": 950.0,
                    "tint": ARCHER_GOLD, "arrival_color": ARCHER_EMBER,
                    "arrival_arc_color": ARCHER_ARC, "arrival_scale": 0.12,
                    "arrival_intensity": 1.0,
                }, index * 0.045)
            _spawn_ring(host, center, ARCHER_EMBER, ARCHER_ARC, 0.22, 1.15)
        "trap", "trap_1", "trap_2", "trap_3", "trap_4":
            var to := ground + Vector2(face * 110.0, 0.0)
            _spawn_bolt(player, host, origin, ground + Vector2(face * 110.0, -48.0), {
                "texture_path": "res://assets/vfx/arrow_04.png",
                "size_scale": 0.18, "speed": 1200.0, "arc_height": 40.0,
                "tint": ARCHER_GOLD, "arrival_color": ARCHER_GOLD,
                "arrival_arc_color": ARCHER_ARC, "arrival_scale": 0.12,
            })
            _spawn_ring(host, to, ARCHER_GOLD, ARCHER_ARC, 0.14, 0.95)
        "aim", "aim_1", "aim_2", "aim_3", "aim_4":
            var to := ground + Vector2(face * 480.0, 0.0)
            _spawn_bolt(player, host, origin, ground + Vector2(face * 480.0, -48.0), {
                "texture_path": "res://assets/vfx/arrow_04.png",
                "size_scale": 0.30, "speed": 2500.0,
                "tint": Color(1.0, 0.95, 0.72, 1.0),
                "arrival_color": ARCHER_EMBER,
                "arrival_arc_color": ARCHER_ARC,
                "arrival_scale": 0.20, "arrival_intensity": 1.6,
            })
            _spawn_ring(host, origin, ARCHER_GOLD, ARCHER_ARC, 0.10, 0.9)
        _:
            _spawn_bolt(player, host, origin, ground + Vector2(face * 420.0, 0.0), {
                "texture_path": "res://assets/vfx/arrow_04.png",
                "size_scale": 0.22, "speed": 2000.0,
                "tint": ARCHER_GOLD, "arrival_color": ARCHER_EMBER,
                "arrival_arc_color": ARCHER_ARC, "arrival_scale": 0.14,
            })

static func _play_zhugeliang(player: Node, host: Node, key: String, slot: int) -> void:
    var face := 1.0 if int(player.get("facing")) >= 0 else -1.0
    var origin := _origin(player)
    var ground := _ground(player)
    match key:
        "fire", "fire_1", "fire_2", "fire_3", "fire_4":
            var to := ground + Vector2(face * 90.0, 0.0)
            _spawn_bolt(player, host, origin, ground + Vector2(face * 90.0, -48.0), {
                "texture_path": "res://assets/vfx/burst_01.png",
                "size_scale": 0.18, "speed": 1100.0, "spin_speed": 6.0,
                "arc_height": 28.0, "tint": MAGE_FIRE,
                "arrival_color": MAGE_FIRE, "arrival_arc_color": ARCHER_ARC,
                "arrival_scale": 0.20, "arrival_intensity": 1.25,
            })
            _spawn_ring(host, to, MAGE_FIRE, ARCHER_ARC, 0.22, 1.2)
        "formation", "formation_1", "formation_2", "formation_3", "formation_4":
            for index in 4:
                var angle := TAU * float(index) / 4.0 + PI * 0.25
                var to := ground + Vector2(cos(angle) * 110.0, sin(angle) * 34.0)
                _spawn_ring(host, to, MAGE_JADE, MAGE_ARC, 0.13, 0.95 + 0.1 * index)
            _spawn_ring(host, ground, MAGE_JADE, MAGE_ARC, 0.24, 1.15)
        "east_wind", "east_wind_1", "east_wind_2", "east_wind_3", "east_wind_4":
            var to := ground + Vector2(face * 260.0, 0.0)
            _spawn_bolt(player, host, origin, ground + Vector2(face * 260.0, -48.0), {
                "texture_path": "res://assets/vfx/slash_04.png",
                "size_scale": 0.20, "speed": 1500.0,
                "tint": MAGE_JADE, "arrival_color": MAGE_JADE,
                "arrival_arc_color": MAGE_ARC, "arrival_scale": 0.18,
                "arrival_intensity": 1.2,
            })
            var wind := SKILL_SLASH.instantiate()
            wind.set("lifetime", 0.34)
            wind.set("slash_height", 230.0)
            wind.scale = Vector2(face * 1.35, 1.0)
            wind.modulate = Color(0.55, 1.0, 0.88, 0.95)
            host.add_child(wind)
            wind.global_position = ground + Vector2(face * 90.0, -80.0)
            wind.add_to_group("skill_vfx")
            _spawn_ring(host, to, MAGE_JADE, MAGE_ARC, 0.16, 1.0)
        "meditate", "meditate_1", "meditate_2", "meditate_3", "meditate_4":
            _spawn_ring(host, ground, MAGE_JADE, MAGE_ARC, 0.18, 0.85)
            _spawn_ring(host, ground + Vector2(0.0, -60.0), MAGE_ARC, MAGE_JADE, 0.11, 0.8)
        _:
            _spawn_bolt(player, host, origin, ground + Vector2(face * 260.0, 0.0), {
                "texture_path": "res://assets/vfx/burst_01.png",
                "size_scale": 0.16, "speed": 1200.0, "spin_speed": 6.0,
                "tint": MAGE_JADE, "arrival_color": MAGE_JADE,
                "arrival_arc_color": MAGE_ARC, "arrival_scale": 0.14,
            })

static func basic_bolt_profile(player: Node) -> Dictionary:
    var character_id := str(player.get("character_id"))
    if character_id == "huangzhong":
        return {
            "kind": "arrow",
            "range": 520.0,
            "depth_tolerance": 95.0,
            "sound": "bow_release",
            "properties": {
                "texture_path": "res://assets/vfx/arrow_04.png",
                "size_scale": 0.17, "speed": 1450.0,
                "tint": ARCHER_GOLD, "arrival_color": ARCHER_GOLD,
                "arrival_arc_color": ARCHER_ARC,
                "arrival_scale": 0.10, "arrival_intensity": 0.85,
            },
        }
    return {
        "kind": "bolt",
        "range": 430.0,
        "depth_tolerance": 95.0,
        "sound": "magic_cast",
        "properties": {
            "texture_path": "res://assets/vfx/burst_01.png",
            "size_scale": 0.14, "speed": 1200.0, "spin_speed": 6.0,
            "arc_height": 10.0, "tint": MAGE_JADE,
            "arrival_color": MAGE_JADE, "arrival_arc_color": MAGE_ARC,
            "arrival_scale": 0.11, "arrival_intensity": 0.9,
        },
    }
