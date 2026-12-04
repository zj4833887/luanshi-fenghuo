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
    var target := _resolve_parent(parent)
    if target == null or scene == null:
        return null
    var node := scene.instantiate()
    if node == null:
        return null
    if node is Node2D:
        (node as Node2D).global_position = position
    target.add_child(node)
    return node

## White flash on the struck body (60ms of pure white).
static func spawn_hit_flash(parent: Node, position: Vector2) -> Node:
    return spawn(parent, HIT_FLASH, position)

## Black hit-stop punch.
static func spawn_hit_stop_flash(parent: Node, position: Vector2) -> Node:
    return spawn(parent, HIT_STOP_FLASH, position)

## Extra impact ring reserved for critical hits.
static func spawn_crit_shockwave(parent: Node, position: Vector2) -> Node:
    return spawn(parent, CRIT_SHOCKWAVE, position)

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
## kind is one of IMPACT_KINDS. "crit" adds the shockwave ring and the
## black hit-stop flash on top of the white flash.
static func impact(parent: Node, position: Vector2, kind: String = "hit") -> void:
    var resolved_kind := kind if kind in IMPACT_KINDS else "hit"
    match resolved_kind:
        "crit":
            spawn_hit_flash(parent, position)
            spawn_hit_stop_flash(parent, position)
            spawn_crit_shockwave(parent, position)
            spawn_hit_effect(parent, position)
            _play("hit_crit", -2.0)
            _vibrate(0.5, 0.8, 0.12)
        "ultimate":
            spawn_hit_flash(parent, position)
            spawn_hit_stop_flash(parent, position)
            spawn_crit_shockwave(parent, position)
            spawn_hit_effect(parent, position)
            _play("hit_crit", -1.0)
            _vibrate(0.6, 0.9, 0.14)
        "kill":
            spawn_kill_smoke(parent, position)
            spawn_death_effect(parent, position)
            _play("enemy_die", -6.0)
            _vibrate(0.45, 0.7, 0.14)
        "hurt":
            spawn_hit_flash(parent, position)
            _play("hurt", -3.0)
            _vibrate(0.6, 0.9, 0.16)
        _:
            spawn_hit_flash(parent, position)
            spawn_hit_effect(parent, position)
            _play("hit", 0.0)
            _vibrate(0.35, 0.55, 0.08)

static func _play(sound_name: String, volume_offset: float) -> void:
    var tree := Engine.get_main_loop() as SceneTree
    if tree == null:
        return
    var director := tree.root.get_node_or_null("AudioDirector")
    if director != null and director.has_method("play"):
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
