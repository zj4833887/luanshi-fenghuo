extends RefCounted
class_name VfxDirector

## Unified entry point for impact feedback.
##
## player.gd cannot be edited on this lane, so instead of wiring calls into
## it we expose a public API here that any script can call:
##
##     VfxDirector.impact(get_parent(), hit_position, "crit")
##
## Every spawned effect is responsible for freeing itself.

const HIT_FLASH := preload("res://game/scenes/vfx/hit_flash.tscn")
const HIT_STOP_FLASH := preload("res://game/scenes/vfx/hit_stop_flash.tscn")
const CRIT_SHOCKWAVE := preload("res://game/scenes/vfx/crit_shockwave.tscn")
const KILL_SMOKE := preload("res://game/scenes/vfx/kill_smoke.tscn")
const HIT_EFFECT := preload("res://game/scenes/vfx/hit_effect.tscn")
const DEATH_EFFECT := preload("res://game/scenes/vfx/death_effect.tscn")
const DAMAGE_NUMBER := preload("res://game/scenes/vfx/damage_number.tscn")

const IMPACT_KINDS := ["hit", "crit", "kill", "ultimate", "hurt"]

## Spawns a scene under `parent` at `position`, returning the new node.
## Returns null when the parent is not usable.
static func spawn(parent: Node, scene: PackedScene, position: Vector2) -> Node:
    return spawn_configured(parent, scene, position, {})

## Same as spawn(), but writes exported properties before the node enters the
## tree so _ready() can already use the tuned values. This is what lets one
## impact scene serve light, medium and heavy hits without duplicating scenes.
static func spawn_configured(
    parent: Node, scene: PackedScene, position: Vector2, properties: Dictionary
) -> Node:
    var target := _resolve_parent(parent)
    if target == null or scene == null:
        return null
    var node := scene.instantiate()
    if node == null:
        return null
    for key in properties.keys():
        node.set(key, properties[key])
    if node is Node2D:
        (node as Node2D).global_position = position
    target.add_child(node)
    return node

## White flash on the struck body (60ms of pure white).
static func spawn_hit_flash(parent: Node, position: Vector2, intensity: float = 1.0) -> Node:
    return spawn_configured(parent, HIT_FLASH, position, {
        "intensity": clampf(intensity, 0.4, 1.8),
        "effect_scale": 0.14 * lerpf(0.85, 1.35, clampf((intensity - 0.4) / 1.4, 0.0, 1.0)),
    })

## Black hit-stop punch.
static func spawn_hit_stop_flash(parent: Node, position: Vector2, intensity: float = 1.0) -> Node:
    return spawn_configured(parent, HIT_STOP_FLASH, position, {
        "intensity": clampf(intensity, 0.4, 1.8),
    })

## Extra impact ring reserved for critical hits.
static func spawn_crit_shockwave(parent: Node, position: Vector2, intensity: float = 1.0) -> Node:
    return spawn_configured(parent, CRIT_SHOCKWAVE, position, {
        "intensity": clampf(intensity, 0.4, 1.8),
    })

## Kill smoke / 烟化 on a defeated body.
static func spawn_kill_smoke(parent: Node, position: Vector2) -> Node:
    return spawn(parent, KILL_SMOKE, position)

## Ink impact splash.
static func spawn_hit_effect(parent: Node, position: Vector2) -> Node:
    return spawn(parent, HIT_EFFECT, position)

## Full dissolve on death.
static func spawn_death_effect(parent: Node, position: Vector2) -> Node:
    return spawn(parent, DEATH_EFFECT, position)

## Floating damage number. `amount` below zero renders as a placeholder dash.
static func spawn_damage_number(parent: Node, position: Vector2, amount: int) -> Node:
    var node := spawn(parent, DAMAGE_NUMBER, position)
    if node != null and node.has_method("set_amount"):
        node.call("set_amount", amount)
    return node

## Full impact bundle: VFX + sound + rumble.
##
## kind is one of IMPACT_KINDS. weight is a 0.4..1.8 intensity dial: light
## jabs stay short and quiet, heavy finishers get extra sparks, a longer
## hit-stop and a low-frequency tail. material picks the contact sound family
## ("flesh", "armor", "wood", "magic").
static func impact(
    parent: Node,
    position: Vector2,
    kind: String = "hit",
    weight: float = 1.0,
    material: String = "flesh"
) -> void:
    var resolved_kind := kind if kind in IMPACT_KINDS else "hit"
    var strength := clampf(weight, 0.4, 1.8)
    var spark_count := 1
    if strength >= 0.85:
        spark_count = 2
    if strength >= 1.3:
        spark_count = 3
    match resolved_kind:
        "crit":
            spawn_hit_flash(parent, position, strength * 1.15)
            spawn_hit_stop_flash(parent, position, strength)
            spawn_crit_shockwave(parent, position, strength)
            _spawn_sparks(parent, position, maxi(spark_count, 3), strength)
            _play_at("hit_crit", position, -2.0, 1.0)
            _play_at("land", position, -11.0, 0.55)
            _vibrate(0.5 * strength, 0.8 * strength, 0.12 + 0.02 * strength)
        "ultimate":
            spawn_hit_flash(parent, position, strength * 1.35)
            spawn_hit_stop_flash(parent, position, strength * 1.2)
            spawn_crit_shockwave(parent, position, strength * 1.25)
            _spawn_sparks(parent, position, maxi(spark_count, 3), strength * 1.2)
            _play_at("hit_crit", position, -1.0, 0.92)
            _play_at("land", position, -9.0, 0.48)
            _vibrate(0.6 * strength, 0.9 * strength, 0.14 + 0.02 * strength)
        "kill":
            spawn_kill_smoke(parent, position)
            spawn_death_effect(parent, position)
            _play_at("enemy_die", position, -6.0, 1.0)
            _play_at("death", position, -14.0, 0.7)
            _vibrate(0.45, 0.7, 0.14)
        "hurt":
            spawn_hit_flash(parent, position, 1.1)
            _play_at("hurt", position, -3.0, 1.0)
            _vibrate(0.6, 0.9, 0.16)
        _:
            spawn_hit_flash(parent, position, strength)
            _spawn_sparks(parent, position, spark_count, strength)
            _play_at(_material_hit_sound(material, strength), position, 0.0, 1.0)
            if strength >= 1.35:
                _play_at("land", position, -13.0, 0.62)
            _vibrate(0.35 * strength, 0.55 * strength, 0.08 + 0.025 * strength)

## Emits one to three ink sparks with a deterministic spread so repeated hits
## never look stamped from the same sprite.
static func _spawn_sparks(
    parent: Node, position: Vector2, count: int, strength: float
) -> void:
    var safe_count := clampi(count, 1, 3)
    for index in range(safe_count):
        var angle := -0.9 + float(index) * 0.9
        var offset := Vector2(cos(angle), sin(angle)) * (8.0 + 4.0 * strength)
        var scale_value := (0.09 + 0.025 * strength) * (1.0 - 0.12 * index)
        spawn_configured(parent, HIT_EFFECT, position + offset, {
            "effect_scale": scale_value,
            "lifetime": 0.18 + 0.035 * strength,
        })

static func _material_hit_sound(material: String, strength: float) -> String:
    match material:
        "armor", "metal", "shield":
            return "hit_clang"
        "wood", "arrow":
            return "arrow_impact"
        "magic", "spirit":
            return "magic_cast"
        _:
            return "hit_flesh" if strength >= 1.0 else "hit"

static func _play_at(
    sound_name: String, position: Vector2, volume_offset: float, pitch: float
) -> void:
    var tree := Engine.get_main_loop() as SceneTree
    if tree == null:
        return
    var director := tree.root.get_node_or_null("AudioDirector")
    if director != null and director.has_method("play_at"):
        director.call("play_at", sound_name, position, volume_offset, pitch)
    elif director != null and director.has_method("play"):
        director.call("play", sound_name, volume_offset)

static func _vibrate(weak: float, strong: float, duration: float) -> void:
    var tree := Engine.get_main_loop() as SceneTree
    if tree == null:
        return
    var setup := tree.root.get_node_or_null("InputSetup")
    if setup != null and setup.has_method("vibrate"):
        setup.call("vibrate", weak, strong, duration)

## Falls back to the current scene, then to the tree root.
static func _resolve_parent(parent: Node) -> Node:
    if parent != null and is_instance_valid(parent) and parent.is_inside_tree():
        return parent
    var tree := Engine.get_main_loop() as SceneTree
    if tree == null:
        return null
    if tree.current_scene != null and is_instance_valid(tree.current_scene):
        return tree.current_scene
    return tree.root
