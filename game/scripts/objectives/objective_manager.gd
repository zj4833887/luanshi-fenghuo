extends Node
const Localization := preload("res://game/scripts/meta/localization.gd")

signal objective_completed
signal objective_failed
signal objective_progress(text: String)

const ESCORT_SCENE := preload("res://game/scenes/objectives/escort_cart.tscn")
const GRANARY_SCENE := preload("res://game/scenes/objectives/granary.tscn")

enum ObjectiveType { SURVIVE, DEFEND, BOSS, ESCAPE, KILL_GENERAL, CAPTURE_FLAG, ESCORT, BURN_GRANARY }

@export var objective_type: ObjectiveType = ObjectiveType.SURVIVE
@export var survive_duration: float = 90.0
@export var defend_duration: float = 60.0
@export var defend_gate_health: int = 1000
@export var defend_gate_max_health: int = 1000
@export var total_waves: int = 3
@export var escape_duration: float = 45.0
@export var escape_distance: float = 900.0
@export var capture_position: Vector2 = Vector2(1200, 520)
@export var capture_radius: float = 90.0
@export var capture_duration: float = 20.0
@export var defend_gate_position: Vector2 = Vector2(960, 560)
@export var defend_gate_radius: float = 150.0
@export var escort_start: Vector2 = Vector2(640, 620)
@export var escort_end: Vector2 = Vector2(2640, 620)
@export var escort_move_speed: float = 55.0
@export var burn_position: Vector2 = Vector2(1500, 620)
@export var burn_duration: float = 75.0
@export var burn_durability: float = 1000.0

var _elapsed: float = 0.0
var _completed: bool = false
var _failed: bool = false
var _current_wave: int = 0
var _capture_progress: float = 0.0
var _sync_timer: float = 0.0
var _last_text_sync_ms: int = 0
var _last_sent_text: String = ""
var _progress_text: String = ""
var _mechanic_hint_text: String = ""
var _mechanic_hint_time_left: float = 0.0
var _escort_objective: Node = null
var _burn_objective: Node = null
## Room-graph levels are multi-room runs, so time-based objectives must not
## expire while the player is still exploring. The controller flips this on
## when it creates a RoomManager, and rooms_finale when the last room is entered.
var rooms_mode: bool = false
var rooms_finale: bool = false

func _physics_process(delta: float) -> void:
    if _completed or _failed:
        return
    if _mechanic_hint_time_left > 0.0:
        _mechanic_hint_time_left = maxf(_mechanic_hint_time_left - delta, 0.0)
        if _mechanic_hint_time_left == 0.0:
            _mechanic_hint_text = ""
            if _progress_text != "":
                objective_progress.emit(_progress_text)
    if not BattleAuthority.is_authority:
        return
    match objective_type:
        ObjectiveType.SURVIVE:
            _elapsed += delta
            if rooms_mode:
                _set_progress_text(Localization.t("obj.survive_clear"))
                return
            _set_progress_text(Localization.format("obj.survive_time", {
                "elapsed": int(_elapsed), "total": int(survive_duration)
            }))
            if _elapsed >= survive_duration:
                _complete()
        ObjectiveType.DEFEND:
            _elapsed += delta
            _apply_gate_pressure(delta)
            if rooms_mode:
                _set_progress_text(Localization.format("obj.defend_gate", {
                    "hp": defend_gate_health, "max": defend_gate_max_health
                }))
                return
            _set_progress_text(Localization.format("obj.defend_timer", {
                "elapsed": int(_elapsed), "total": int(defend_duration),
                "hp": defend_gate_health, "max": defend_gate_max_health
            }))
            if _elapsed >= defend_duration:
                _complete()
        ObjectiveType.ESCAPE:
            if rooms_mode and not rooms_finale:
                _set_progress_text(Localization.t("obj.escape_clear"))
                return
            _elapsed += delta
            _set_progress_text(Localization.format("obj.escape_left", {
                "seconds": maxi(int(escape_duration - _elapsed), 0)
            }))
            if _elapsed >= escape_duration:
                fail()
        ObjectiveType.KILL_GENERAL:
            _set_progress_text(Localization.t("obj.kill_general"))
        ObjectiveType.CAPTURE_FLAG:
            if not BattleAuthority.is_authority:
                return
            _update_capture(delta)
        ObjectiveType.ESCORT:
            _ensure_child_objective()
            if _escort_objective != null and is_instance_valid(_escort_objective):
                _set_progress_text(_escort_objective.get_progress_text())
                _sync_child_progress(delta)
        ObjectiveType.BURN_GRANARY:
            _ensure_child_objective()
            if _burn_objective != null and is_instance_valid(_burn_objective):
                _set_progress_text(_burn_objective.get_progress_text())
                _sync_child_progress(delta)

func _complete() -> void:
    if _completed or _failed:
        return
    if objective_type == ObjectiveType.ESCORT and _escort_objective != null:
        _progress_text = _escort_objective.get_progress_text()
    elif objective_type == ObjectiveType.BURN_GRANARY and _burn_objective != null:
        _progress_text = _burn_objective.get_progress_text()
    _completed = true
    if BattleAuthority.is_authority and NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_complete")
    objective_completed.emit()

func complete() -> void:
    _complete()

func is_completed() -> bool:
    return _completed

@rpc("authority", "call_remote", "reliable")
func _client_complete() -> void:
    if _completed:
        return
    _completed = true
    _ensure_child_objective()
    if objective_type == ObjectiveType.CAPTURE_FLAG:
        _capture_progress = capture_duration
        _progress_text = Localization.t("obj.capture_full")
    elif objective_type == ObjectiveType.ESCORT and _escort_objective != null:
        _escort_objective.apply_remote_complete()
        _progress_text = _escort_objective.get_progress_text()
    elif objective_type == ObjectiveType.BURN_GRANARY and _burn_objective != null:
        _burn_objective.apply_remote_complete()
        _progress_text = _burn_objective.get_progress_text()
    objective_progress.emit(_progress_text)
    objective_completed.emit()

func fail() -> void:
    if _completed or _failed:
        return
    _failed = true
    if BattleAuthority.is_authority and NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_fail")
    objective_failed.emit()

@rpc("authority", "call_remote", "reliable")
func _client_fail() -> void:
    if _completed or _failed:
        return
    _failed = true
    _ensure_child_objective()
    if objective_type == ObjectiveType.ESCORT and _escort_objective != null:
        _escort_objective.apply_remote_fail()
        _progress_text = _escort_objective.get_progress_text()
    elif objective_type == ObjectiveType.BURN_GRANARY and _burn_objective != null:
        _burn_objective.apply_remote_fail()
        _progress_text = _burn_objective.get_progress_text()
    objective_progress.emit(_progress_text)
    objective_failed.emit()

func damage_gate(amount: int) -> void:
    if not BattleAuthority.is_authority:
        return
    if objective_type != ObjectiveType.DEFEND or _completed or _failed:
        return
    defend_gate_health = maxi(defend_gate_health - amount, 0)
    if defend_gate_health == 0:
        fail()

func _apply_gate_pressure(delta: float) -> void:
    if defend_gate_health <= 0:
        return
    var total_damage: float = 0.0
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if enemy.global_position.distance_to(defend_gate_position) <= defend_gate_radius:
            total_damage += float(enemy.attack_damage) * 0.6 * delta
    if total_damage <= 0.0:
        return
    defend_gate_health = maxi(defend_gate_health - int(ceil(total_damage)), 0)
    if defend_gate_health == 0:
        fail()

func notify_escape_reached() -> void:
    if not BattleAuthority.is_authority:
        return
    if objective_type != ObjectiveType.ESCAPE or _completed or _failed:
        return
    _complete()

func get_progress_text() -> String:
    return _progress_text

func notify_mechanic_progress(text: String, duration: float = 2.5) -> void:
    if text == "":
        return
    _mechanic_hint_text = text
    _mechanic_hint_time_left = maxf(duration, 0.1)
    objective_progress.emit(text)

func _set_progress_text(text: String) -> void:
    _progress_text = text
    if _mechanic_hint_time_left > 0.0:
        return
    objective_progress.emit(text)
    if not BattleAuthority.is_authority or not NetworkManager.is_network_active() or not multiplayer.is_server():
        return
    if not NetworkManager.are_all_clients_ready():
        return
    if text == _last_sent_text:
        return
    var now := Time.get_ticks_msec()
    if now - _last_text_sync_ms < 150:
        return
    _last_sent_text = text
    _last_text_sync_ms = now
    NetworkManager.broadcast_to_ready(self, "_sync_progress_text", [text])

@rpc("authority", "call_remote", "unreliable")
func _sync_progress_text(text: String) -> void:
    _progress_text = text
    objective_progress.emit(text)

func _update_capture(delta: float) -> void:
    var contested: bool = false
    for player_node in get_tree().get_nodes_in_group("players"):
        if player_node.global_position.distance_to(capture_position) <= capture_radius:
            contested = true
            break

    if contested:
        _capture_progress = minf(_capture_progress + delta, capture_duration)
    else:
        _capture_progress = maxf(_capture_progress - delta * 0.35, 0.0)

    _set_progress_text(Localization.format("obj.capture_progress", {
        "percent": "%.0f" % (_capture_progress / capture_duration * 100.0)
    }))
    _sync_timer -= delta
    if _sync_timer <= 0.0:
        _sync_timer = 0.15
        if NetworkManager.is_network_active() and multiplayer.is_server():
            NetworkManager.broadcast_to_ready(self, "_sync_capture_progress", [_capture_progress])

    if _capture_progress >= capture_duration:
        _complete()

func _ensure_child_objective() -> void:
    if objective_type == ObjectiveType.ESCORT:
        if _escort_objective != null and is_instance_valid(_escort_objective):
            return
        _escort_objective = ESCORT_SCENE.instantiate()
        add_child(_escort_objective)
        _escort_objective.move_speed = escort_move_speed
        _escort_objective.setup(escort_start, escort_end)
        _escort_objective.escort_completed.connect(_on_child_completed)
        _escort_objective.escort_failed.connect(_on_child_failed)
    elif objective_type == ObjectiveType.BURN_GRANARY:
        if _burn_objective != null and is_instance_valid(_burn_objective):
            return
        _burn_objective = GRANARY_SCENE.instantiate()
        add_child(_burn_objective)
        _burn_objective.global_position = burn_position
        _burn_objective.setup(burn_duration, burn_durability)
        _burn_objective.granary_completed.connect(_on_child_completed)
        _burn_objective.granary_failed.connect(_on_child_failed)

func _on_child_completed() -> void:
    if BattleAuthority.is_authority:
        _complete()

func _on_child_failed() -> void:
    if BattleAuthority.is_authority:
        fail()

func _sync_child_progress(delta: float) -> void:
    if not BattleAuthority.is_authority:
        return
    _sync_timer -= delta
    if _sync_timer > 0.0:
        return
    _sync_timer = 0.15
    if not NetworkManager.is_network_active() or not multiplayer.is_server():
        return
    var state: Dictionary = {}
    if objective_type == ObjectiveType.ESCORT and _escort_objective != null:
        state = _escort_objective.get_sync_state()
    elif objective_type == ObjectiveType.BURN_GRANARY and _burn_objective != null:
        state = _burn_objective.get_sync_state()
    if state.is_empty():
        return
    NetworkManager.broadcast_to_ready(self, "_client_child_state", [objective_type, state])

@rpc("authority", "call_remote", "unreliable")
func _client_child_state(type_value: int, state: Dictionary) -> void:
    if BattleAuthority.is_authority:
        return
    objective_type = type_value as ObjectiveType
    _ensure_child_objective()
    _apply_child_state(state)
    if _progress_text != "":
        objective_progress.emit(_progress_text)

func _apply_child_state(state: Dictionary) -> void:
    if objective_type == ObjectiveType.ESCORT and _escort_objective != null:
        _escort_objective.apply_remote_state(state)
        _progress_text = _escort_objective.get_progress_text()
    elif objective_type == ObjectiveType.BURN_GRANARY and _burn_objective != null:
        _burn_objective.apply_remote_state(state)
        _progress_text = _burn_objective.get_progress_text()

@rpc("authority", "call_remote", "unreliable")
func _sync_capture_progress(progress_value: float) -> void:
    if _completed or _failed:
        return
    _capture_progress = progress_value
    _set_progress_text(Localization.format("obj.capture_progress", {
        "percent": "%.0f" % (_capture_progress / capture_duration * 100.0)
    }))

func sync_full_state_to_peer(peer_id: int) -> void:
    if not BattleAuthority.is_authority or not NetworkManager.is_network_active():
        return
    if peer_id == multiplayer.get_unique_id():
        return
    _sync_objective_state.rpc_id(
        peer_id,
        objective_type,
        _elapsed,
        _capture_progress,
        defend_gate_health,
        defend_gate_max_health,
        _completed,
        _failed,
        _progress_text
    )
    if objective_type == ObjectiveType.ESCORT or objective_type == ObjectiveType.BURN_GRANARY:
        _ensure_child_objective()
        var state: Dictionary = {}
        if objective_type == ObjectiveType.ESCORT and _escort_objective != null:
            state = _escort_objective.get_sync_state()
        elif objective_type == ObjectiveType.BURN_GRANARY and _burn_objective != null:
            state = _burn_objective.get_sync_state()
        if not state.is_empty():
            _sync_child_snapshot.rpc_id(peer_id, objective_type, state)

@rpc("authority", "call_remote", "reliable")
func _sync_child_snapshot(type_value: int, state: Dictionary) -> void:
    if BattleAuthority.is_authority:
        return
    objective_type = type_value as ObjectiveType
    _ensure_child_objective()
    _apply_child_state(state)
    if _progress_text != "":
        objective_progress.emit(_progress_text)

@rpc("authority", "call_remote", "reliable")
func _sync_objective_state(
    type_value: int,
    elapsed_value: float,
    capture_value: float,
    gate_health: int,
    gate_max_health: int,
    completed: bool,
    failed: bool,
    text: String
) -> void:
    if BattleAuthority.is_authority:
        return
    objective_type = type_value as ObjectiveType
    _elapsed = elapsed_value
    _capture_progress = capture_value
    defend_gate_health = gate_health
    defend_gate_max_health = gate_max_health
    _completed = completed
    _failed = failed
    if text != "":
        _progress_text = text
        objective_progress.emit(text)
    _ensure_child_objective()

func get_progress_ratio() -> float:
    if objective_type == ObjectiveType.ESCORT and _escort_objective != null:
        return _escort_objective.path_progress
    if objective_type == ObjectiveType.BURN_GRANARY and _burn_objective != null:
        return clampf(_burn_objective.burn_progress / maxf(_burn_objective.max_durability, 1.0), 0.0, 1.0)
    if objective_type == ObjectiveType.CAPTURE_FLAG:
        return clampf(_capture_progress / maxf(capture_duration, 1.0), 0.0, 1.0)
    return 0.0
