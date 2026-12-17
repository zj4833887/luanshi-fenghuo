extends Node

## Verifies the host-leave handoff in two modes:
##   - no LUANSHI_NET_ROLE: offline snapshot/merge/restore unit checks
##   - host/client roles (via tests/run_pair.ps1): a real ENet host broadcasts a
##     snapshot and leaves; the client persists an offline-continuable run.

const PLAYER_SCENE := preload("res://game/scenes/characters/player.tscn")
const SESSION_HANDOFF := preload("res://game/scripts/network/session_handoff.gd")
const DEFAULT_PORT := 24936

var checks: Array[String] = []
var tree: SceneTree
var _host_left_seen: bool = false
var _snapshot_seen: bool = false
var _original_chapter: String = "chapter1"
var _original_character: String = "guanyu"
var _original_difficulty: int = 2
var _original_seed: int = 0
var _original_cycle: int = 0
var _original_layer: int = 0

func _ready() -> void:
    await get_tree().process_frame
    tree = get_tree()
    var parent := get_parent()
    if parent != tree.root:
        parent.remove_child(self)
        tree.root.add_child(self)
    name = "HostLeaveSmoke"
    var role := OS.get_environment("LUANSHI_NET_ROLE")
    var port := DEFAULT_PORT
    if OS.get_environment("LUANSHI_NET_PORT") != "":
        port = int(OS.get_environment("LUANSHI_NET_PORT"))
    if role == "host":
        await _run_host(port)
    elif role == "client":
        await _run_client(port)
    else:
        await _run_offline()
    _finish()

func _save_globals() -> void:
    _original_chapter = GameState.selected_chapter
    _original_character = GameState.selected_character
    _original_difficulty = GameState.selected_difficulty
    _original_seed = GameState.run_seed
    _original_cycle = GameState.cycle_count
    _original_layer = Progression.get_chapter_layer("chapter2")

func _restore_globals() -> void:
    GameState.selected_chapter = _original_chapter
    GameState.selected_character = _original_character
    GameState.selected_difficulty = _original_difficulty
    GameState.run_seed = _original_seed
    GameState.cycle_count = _original_cycle
    if _original_layer > 0:
        Progression.chapter_layer_progress["chapter2"] = _original_layer
    else:
        Progression.chapter_layer_progress.erase("chapter2")

func _run_offline() -> void:
    _save_globals()
    RunState.clear_save()
    GameState.selected_chapter = "chapter2"
    GameState.selected_character = "zhaoyun"
    GameState.selected_difficulty = 3
    GameState.run_seed = 424242
    GameState.cycle_count = 2
    Progression.chapter_layer_progress["chapter2"] = 4
    RunState.begin_run()
    RunState.gold = 111
    RunState.item_ids.append("G01")
    RunState.levels_cleared = 4
    RunState.chapter_layer = 4

    var local_player := PLAYER_SCENE.instantiate()
    tree.root.add_child(local_player)
    local_player.setup_network_owner(77, true)
    local_player.gold = 321
    local_player.items.append("G01")
    local_player.items.append("W01")
    local_player.talisman = {"id": "T01", "name": "Test Talisman"}
    await tree.process_frame

    var snapshot := SESSION_HANDOFF.build_host_snapshot()
    _check("snapshot_version", int(snapshot.get("version", 0)) == 1)
    _check("snapshot_chapter", str(snapshot.get("chapter_id", "")) == "chapter2")
    _check("snapshot_layer", int(snapshot.get("chapter_layer", 0)) >= 4)
    _check("snapshot_seed", int(snapshot.get("run_seed", 0)) == 424242)

    var run := SESSION_HANDOFF.build_local_handoff(snapshot)
    _check("handoff_active", bool(run.get("active", false)))
    _check("handoff_prefers_local_gold", int(run.get("gold", 0)) == 321)
    _check("handoff_prefers_local_items", (run.get("item_ids", []) as Array).size() == 2)
    _check("handoff_keeps_host_levels", int(run.get("levels_cleared", 0)) == 4)
    _check("handoff_keeps_layer", int(run.get("chapter_layer", 0)) == 4)
    _check("handoff_keeps_character", str(run.get("character_id", "")) == "zhaoyun")
    _check("handoff_keeps_difficulty", int(run.get("difficulty", 0)) == 3)
    _check("handoff_keeps_talisman",
        str((run.get("talisman", {}) as Dictionary).get("id", "")) == "T01")

    _check("handoff_saved", SESSION_HANDOFF.apply_handoff_snapshot(run, true))
    _check("handoff_save_file_exists", RunState.has_save())
    var saved := RunState.peek_save()
    _check("saved_gold", int(saved.get("gold", 0)) == 321)
    _check("saved_items", (saved.get("item_ids", []) as Array).size() == 2)
    _check("saved_chapter", str(saved.get("chapter_id", "")) == "chapter2")
    _check("saved_layer", int(saved.get("chapter_layer", 0)) == 4)

    GameState.selected_chapter = "chapter1"
    GameState.selected_character = "guanyu"
    GameState.run_seed = 0
    Progression.chapter_layer_progress.erase("chapter2")
    _check("continue_load_ok", RunState.load_run())
    _check("continue_restores_gold", RunState.gold == 321)
    _check("continue_restores_items", RunState.item_ids.size() == 2)
    _check("continue_restores_chapter", GameState.selected_chapter == "chapter2")
    _check("continue_restores_character", GameState.selected_character == "zhaoyun")
    _check("continue_restores_layer", Progression.get_chapter_layer("chapter2") == 4)

    var fallback := SESSION_HANDOFF.build_local_handoff({
        "chapter_id": "chapter3",
        "character_id": "zhangfei",
        "difficulty": 4,
        "run_seed": 777,
        "cycle_count": 1,
        "chapter_layer": 2,
        "run": {"active": false, "levels_cleared": 2},
    })
    _check("fallback_uses_local_player", bool(fallback.get("active", false))
        and int(fallback.get("gold", 0)) == 321)
    _check("fallback_uses_host_chapter", str(fallback.get("chapter_id", "")) == "chapter3")

    local_player.queue_free()
    RunState.clear_save()
    _restore_globals()

func _run_host(port: int) -> void:
    NetworkManager.auto_reconnect_enabled = false
    var error := NetworkManager.host_game(port)
    _check("host_started", error == OK)
    if error != OK:
        return
    var connected := await _wait_until(func() -> bool:
        return NetworkManager.connected_players.size() >= 2 \
            and multiplayer.get_peers().size() >= 1
    , 20.0)
    _check("host_client_connected", connected)
    if not connected:
        return

    GameState.selected_chapter = "chapter3"
    GameState.selected_character = "zhangfei"
    GameState.selected_difficulty = 4
    GameState.run_seed = 555111
    GameState.cycle_count = 1
    Progression.chapter_layer_progress["chapter3"] = 3
    # Keep the host's own RunState inactive so both processes sharing user:// in
    # this automated pair test do not race to write the same save file. The
    # snapshot still carries the full run payload; the client activates it.
    RunState.active = false
    RunState.gold = 420
    RunState.item_ids.clear()
    RunState.item_ids.append("G01")
    RunState.item_ids.append("G03")
    RunState.talisman = {"id": "T01"}
    RunState.levels_cleared = 3
    RunState.chapter_layer = 3

    var snapshot := SESSION_HANDOFF.build_host_snapshot()
    NetworkManager.broadcast_handoff_snapshot(snapshot)
    await tree.create_timer(0.8).timeout
    await NetworkManager.leave_game()
    await tree.create_timer(2.5).timeout
    _check("host_left_network", not NetworkManager.is_network_active())

func _run_client(port: int) -> void:
    NetworkManager.auto_reconnect_enabled = false
    RunState.clear_save()
    NetworkManager.host_left.connect(func() -> void: _host_left_seen = true)
    NetworkManager.handoff_snapshot_received.connect(func(_snapshot: Dictionary) -> void:
        _snapshot_seen = true
    )
    var error := NetworkManager.join_game("127.0.0.1", port)
    _check("client_join_started", error == OK)
    if error != OK:
        return
    var left := await _wait_until(func() -> bool:
        return _host_left_seen
    , 20.0)
    _check("client_host_left_signal", left)
    _check("client_snapshot_received", _snapshot_seen)
    _check("client_handoff_saved", RunState.has_save())
    var saved := RunState.peek_save()
    _check("client_saved_active", bool(saved.get("active", false)))
    _check("client_saved_gold", int(saved.get("gold", 0)) == 420)
    _check("client_saved_items", (saved.get("item_ids", []) as Array).size() == 2)
    _check("client_saved_chapter", str(saved.get("chapter_id", "")) == "chapter3")
    _check("client_saved_character", str(saved.get("character_id", "")) == "zhangfei")
    _check("client_saved_difficulty", int(saved.get("difficulty", 0)) == 4)
    _check("client_saved_seed", int(saved.get("run_seed", 0)) == 555111)
    _check("client_saved_cycle", int(saved.get("cycle_count", 0)) == 1)
    _check("client_saved_levels", int(saved.get("levels_cleared", 0)) == 3)
    _check("client_saved_layer", int(saved.get("chapter_layer", 0)) == 3)
    _check("client_progression_layer", Progression.get_chapter_layer("chapter3") >= 3)
    RunState.clear_save()

func _wait_until(condition: Callable, timeout: float) -> bool:
    var waited := 0.0
    while waited < timeout:
        if condition.call():
            return true
        await tree.create_timer(0.1).timeout
        waited += 0.1
    return false

func _check(label: String, passed: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if passed else "FAIL"])
    print("%s %s" % ["PASS" if passed else "FAIL", label])

func _finish() -> void:
    var failed := 0
    for entry in checks:
        if entry.ends_with(":FAIL"):
            failed += 1
    print("RESULT total=%d failed=%d" % [checks.size(), failed])
    tree.quit(0 if failed == 0 else 1)
