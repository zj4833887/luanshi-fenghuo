extends Node

## Guards the relic economy: relics (rarity 金) must never appear in the ordinary
## drop pool, and a boss must hand out one the party does not already own.

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const BOSS_SCENE := preload("res://game/scenes/enemies/boss_generic.tscn")

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    _check_relic_list()
    _check_normal_pool_excludes_relics()
    _check_unclaimed_skips_owned()
    _check_unclaimed_exhausted()
    await _check_boss_drops_relic()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check_relic_list() -> void:
    var relics: Array = ItemDatabase.get_relics()
    _check("relic_count_is_eight", relics.size() == 8)
    var ids := []
    for r in relics:
        ids.append(str(r.get("id", "")))
    for expected in ["R01", "R02", "R03", "R04", "R05", "R06", "R07", "R08"]:
        _check("relic_%s_present" % expected, ids.has(expected))
    _check("relics_are_gold_rarity", str(relics[0].get("rarity", "")) == "金")

func _check_normal_pool_excludes_relics() -> void:
    # 抽 400 次，普通池绝不能出金
    var leaked := 0
    for _i in range(400):
        var item: Dictionary = ItemDatabase.get_random_normal_item()
        if ItemDatabase.is_relic(item):
            leaked += 1
    _check("normal_pool_never_drops_relic", leaked == 0)

func _check_unclaimed_skips_owned() -> void:
    var relic := ItemDatabase.get_unclaimed_relic([])
    _check("unclaimed_returns_relic_when_none_owned", not relic.is_empty())
    _check("unclaimed_is_relic", ItemDatabase.is_relic(relic))

    # 已持有 7 个，必须只返回剩下那个
    var owned := ["R01", "R02", "R03", "R04", "R05", "R06", "R07"]
    var last: Dictionary = ItemDatabase.get_unclaimed_relic(owned)
    _check("unclaimed_returns_the_remaining", str(last.get("id", "")) == "R08")

func _check_unclaimed_exhausted() -> void:
    var owned := ["R01", "R02", "R03", "R04", "R05", "R06", "R07", "R08"]
    var none: Dictionary = ItemDatabase.get_unclaimed_relic(owned)
    _check("unclaimed_empty_when_all_owned", none.is_empty())

func _check_boss_drops_relic() -> void:
    BattleAuthority.setup_host()
    var host := Node2D.new()
    add_child(host)

    var boss: Node2D = BOSS_SCENE.instantiate()
    host.add_child(boss)
    boss.global_position = Vector2(800, 600)
    await get_tree().process_frame

    var before := _count_item_pickups(host)
    boss.call("receive_authority_damage", 999999, boss.global_position + Vector2(50, 0))
    await get_tree().process_frame
    await get_tree().process_frame
    var after := _count_item_pickups(host)

    _check("boss_death_spawns_pickup", after == before + 1)
    if after > before:
        var pickup := _find_last_item_pickup(host)
        var dropped: Dictionary = pickup.get("item")
        _check("boss_pickup_is_relic", ItemDatabase.is_relic(dropped))
        _check("boss_pickup_has_name", str(dropped.get("name", "")) != "")

    host.queue_free()

func _count_item_pickups(root: Node) -> int:
    var count := 0
    for child in root.get_children():
        if child.get_script() != null and str(child.get_script().resource_path).ends_with("item_pickup.gd"):
            count += 1
    return count

func _find_last_item_pickup(root: Node) -> Node:
    var found: Node = null
    for child in root.get_children():
        if child.get_script() != null and str(child.get_script().resource_path).ends_with("item_pickup.gd"):
            found = child
    return found

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
