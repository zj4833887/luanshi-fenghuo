extends Node

## Guards that elite affixes do what their names promise: a summoner actually
## spawns minions through the replicated spawner path, and fire-arrow archers
## actually set the player alight instead of only gaining damage.

const ENEMY_SCENE := preload("res://game/scenes/enemies/enemy.tscn")
const ARCHER_SCENE := preload("res://game/scenes/enemies/archer.tscn")
const EnemyAffix := preload("res://game/scripts/enemies/enemy_affix.gd")
const EnemySpawner := preload("res://game/scripts/enemy_spawner.gd")

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    await _check_summoner()
    await _check_fire_arrows()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_summoner() -> void:
    var host := Node2D.new()
    add_child(host)
    var spawner: Node = EnemySpawner.new()
    spawner.name = "EnemySpawner"
    spawner.set("enemy_scene", ENEMY_SCENE)
    spawner.set("use_budget_director", false)
    spawner.set("spawn_timer", 9999.0)
    host.add_child(spawner)

    var enemy: Node2D = ENEMY_SCENE.instantiate()
    host.add_child(enemy)
    EnemyAffix.apply(enemy, {"id": "summoner", "name": "召唤"})
    _check("summoner_meta", str(enemy.get_meta("affix_id", "")) == "summoner")
    _check("summoner_health_scaled", int(enemy.maximum_health) > 80)

    var before := spawner.get_child_count()
    spawner.call("spawn_affix_minion", Vector2(100, 500), 40, 6)
    await get_tree().process_frame
    _check("summoner_spawns_minion", spawner.get_child_count() == before + 1)
    var minion: Node = spawner.get_child(spawner.get_child_count() - 1)
    _check("summoner_minion_is_enemy", minion.is_in_group("enemies"))
    _check("summoner_minion_health", int(minion.get("maximum_health")) == 40)

    host.queue_free()
    await get_tree().process_frame

func _check_fire_arrows() -> void:
    var host := Node2D.new()
    add_child(host)
    var dummy := Node2D.new()
    dummy.global_position = Vector2(300, 500)
    host.add_child(dummy)

    var plain: Node2D = ARCHER_SCENE.instantiate()
    host.add_child(plain)
    plain.set("target", dummy)
    plain.call("_attack")
    var plain_arrow: Node = host.get_child(host.get_child_count() - 1)
    _check("plain_arrow_no_burn", int(plain_arrow.get("burn_damage")) == 0)

    var fire: Node2D = ARCHER_SCENE.instantiate()
    host.add_child(fire)
    EnemyAffix.apply(fire, {"id": "fire_arrows", "name": "火矢"})
    fire.set("target", dummy)
    fire.call("_attack")
    var fire_arrow: Node = host.get_child(host.get_child_count() - 1)
    _check("fire_arrow_burn_damage", int(fire_arrow.get("burn_damage")) > 0)
    _check("fire_arrow_burn_duration", float(fire_arrow.get("burn_duration")) > 0.0)

    host.queue_free()
    await get_tree().process_frame

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
        print("FAIL " + label)
