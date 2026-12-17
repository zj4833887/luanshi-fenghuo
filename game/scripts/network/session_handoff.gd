extends RefCounted

## Host-leave handoff for cooperative runs.
##
## The host remains the single authority while a session is alive. Every second
## it broadcasts a small, serialisable snapshot (campaign layer, run metadata and
## scene context). When the host leaves -- or a client finally gives up on
## reconnecting -- the client merges that snapshot with its own local hero loot
## and writes a normal offline save, so "Continue" resumes from the campaign map
## at the last cleared layer instead of throwing the whole run away.

const SNAPSHOT_VERSION := 1

static func _tree() -> SceneTree:
    return Engine.get_main_loop() as SceneTree

static func find_local_player() -> Node:
    var tree := _tree()
    if tree == null:
        return null
    for player_node in tree.get_nodes_in_group("players"):
        if is_instance_valid(player_node) and player_node.get("is_local_player") == true:
            return player_node
    return null

static func _snapshot_from_network() -> Dictionary:
    var tree := _tree()
    if tree == null or tree.root == null:
        return {}
    var manager := tree.root.get_node_or_null("NetworkManager")
    if manager == null:
        return {}
    var stored = manager.get("last_handoff_snapshot")
    return stored.duplicate(true) if stored is Dictionary else {}

static func build_host_snapshot() -> Dictionary:
    var snapshot := {
        "version": SNAPSHOT_VERSION,
        "sent_at_msec": Time.get_ticks_msec(),
        "run": {},
        "scene": {},
        "chapter_layer": 0,
        "chapter_id": "chapter1",
        "character_id": "guanyu",
        "difficulty": 2,
        "run_seed": 0,
        "cycle_count": 0,
    }
    if RunState != null:
        snapshot["run"] = RunState.to_dict()
    if GameState != null:
        snapshot["chapter_id"] = str(GameState.selected_chapter)
        snapshot["character_id"] = str(GameState.selected_character)
        snapshot["difficulty"] = int(GameState.selected_difficulty)
        snapshot["run_seed"] = int(GameState.run_seed)
        snapshot["cycle_count"] = int(GameState.cycle_count)
    var chapter_id := str(snapshot["chapter_id"])
    var run_data: Dictionary = snapshot["run"] if snapshot["run"] is Dictionary else {}
    var layer := int(run_data.get("chapter_layer", 0))
    if Progression != null:
        layer = maxi(layer, Progression.get_chapter_layer(chapter_id))
    snapshot["chapter_layer"] = layer
    var tree := _tree()
    var scene: Node = tree.current_scene if tree != null else null
    if scene != null and is_instance_valid(scene):
        var scene_data := {"path": scene.scene_file_path}
        for key in ["level_id", "level_type", "chapter_id", "objective_type", "map_layer", "is_boss_level"]:
            if key in scene:
                scene_data[key] = scene.get(key)
        snapshot["scene"] = scene_data
        if scene_data.has("chapter_id") and str(scene_data["chapter_id"]) != "":
            snapshot["chapter_id"] = str(scene_data["chapter_id"])
            chapter_id = str(snapshot["chapter_id"])
            if Progression != null:
                snapshot["chapter_layer"] = maxi(
                    int(snapshot["chapter_layer"]),
                    Progression.get_chapter_layer(chapter_id)
                )
    return snapshot

## Builds the run dictionary a client should persist when the host disappears.
## Host snapshot supplies authoritative campaign state; the local player supplies
## this client's own gold, items and talisman.
static func build_local_handoff(host_snapshot: Dictionary = {}) -> Dictionary:
    var source: Dictionary = host_snapshot.duplicate(true) if host_snapshot is Dictionary else {}
    var run: Dictionary = {}
    if source.get("run") is Dictionary:
        run = (source.get("run") as Dictionary).duplicate(true)
    if run.is_empty() and RunState != null and RunState.active:
        run = RunState.to_dict()
    var local_player := find_local_player()
    if run.is_empty() and local_player == null:
        return {}
    if run.is_empty():
        run = {
            "active": true,
            "gold": 0,
            "item_ids": [],
            "talisman": {},
            "levels_cleared": 0,
            "chapter_id": str(GameState.selected_chapter) if GameState != null else "chapter1",
            "character_id": str(GameState.selected_character) if GameState != null else "guanyu",
            "difficulty": int(GameState.selected_difficulty) if GameState != null else 2,
            "run_seed": int(GameState.run_seed) if GameState != null else 0,
            "cycle_count": int(GameState.cycle_count) if GameState != null else 0,
            "chapter_layer": 0,
        }
    for key in ["chapter_id", "character_id", "difficulty", "run_seed", "cycle_count"]:
        if source.has(key):
            run[key] = source[key]
        elif GameState != null and not run.has(key):
            match key:
                "chapter_id":
                    run[key] = str(GameState.selected_chapter)
                "character_id":
                    run[key] = str(GameState.selected_character)
                "difficulty":
                    run[key] = int(GameState.selected_difficulty)
                "run_seed":
                    run[key] = int(GameState.run_seed)
                "cycle_count":
                    run[key] = int(GameState.cycle_count)
    var layer := maxi(int(source.get("chapter_layer", 0)), int(run.get("chapter_layer", 0)))
    if layer > 0:
        run["chapter_layer"] = layer
    run["active"] = true
    if local_player != null and is_instance_valid(local_player):
        run["gold"] = maxi(int(local_player.get("gold")), 0)
        var items: Array = []
        var raw_items = local_player.get("items")
        if raw_items is Array:
            for raw_id in raw_items:
                items.append(str(raw_id))
        run["item_ids"] = items
        var raw_talisman = local_player.get("talisman")
        run["talisman"] = raw_talisman.duplicate(true) if raw_talisman is Dictionary else {}
    if not run.has("item_ids"):
        run["item_ids"] = []
    if not run.has("talisman"):
        run["talisman"] = {}
    if not run.has("levels_cleared"):
        run["levels_cleared"] = int(run.get("chapter_layer", 0))
    return run

static func apply_handoff_snapshot(run: Dictionary, force_save: bool = true) -> bool:
    if RunState == null or run.is_empty():
        return false
    RunState.from_dict(run)
    if not RunState.active:
        RunState.active = true
    return RunState.save_run(force_save)

static func persist_on_host_left() -> bool:
    var host_snapshot := _snapshot_from_network()
    var run := build_local_handoff(host_snapshot)
    if run.is_empty():
        return false
    return apply_handoff_snapshot(run, true)

static func snapshot_layer(snapshot: Dictionary) -> int:
    if not (snapshot is Dictionary):
        return 0
    var layer := int(snapshot.get("chapter_layer", 0))
    var run_data = snapshot.get("run")
    if run_data is Dictionary:
        layer = maxi(layer, int((run_data as Dictionary).get("chapter_layer", 0)))
    return layer
