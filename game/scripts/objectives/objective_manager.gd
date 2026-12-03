extends Node

signal objective_completed
signal objective_failed
signal objective_progress(text: String)

enum ObjectiveType { SURVIVE, DEFEND, BOSS, ESCAPE, KILL_GENERAL, CAPTURE_FLAG }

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

var _elapsed: float = 0.0
var _completed: bool = false
var _failed: bool = false
var _current_wave: int = 0
var _capture_progress: float = 0.0
var _sync_timer: float = 0.0
var _last_text_sync_ms: int = 0
var _last_sent_text: String = ""
var _progress_text: String = ""

func _physics_process(delta: float) -> void:
    if _completed or _failed:
        return
    if not BattleAuthority.is_authority:
        return
    match objective_type:
        ObjectiveType.SURVIVE:
            _elapsed += delta
            objective_progress.emit("坚守 %d / %d 秒" % [int(_elapsed), int(survive_duration)])
            if _elapsed >= survive_duration:
                _complete()
        ObjectiveType.DEFEND:
            _elapsed += delta
            _apply_gate_pressure(delta)
            objective_progress.emit("守城 %d/%d 秒 | 城门 %d/%d" % [
                int(_elapsed), int(defend_duration), defend_gate_health, defend_gate_max_health
            ])
            if _elapsed >= defend_duration:
                _complete()
        ObjectiveType.ESCAPE:
            _elapsed += delta
            objective_progress.emit("突围剩余 %d 秒" % maxi(int(escape_duration - _elapsed), 0))
            if _elapsed >= escape_duration:
                fail()
        ObjectiveType.KILL_GENERAL:
            _set_progress_text("斩将：击杀敌方将领")
        ObjectiveType.CAPTURE_FLAG:
            if not BattleAuthority.is_authority:
                return
            _update_capture(delta)

func _complete() -> void:
    if _completed or _failed:
        return
    _completed = true
    if BattleAuthority.is_authority and NetworkManager.is_network_active() and multiplayer.is_server():
        NetworkManager.broadcast_to_ready(self, "_client_complete")
    objective_completed.emit()

func complete() -> void:
    _complete()

@rpc("authority", "call_remote", "reliable")
func _client_complete() -> void:
    if _completed:
        return
    _completed = true
    if objective_type == ObjectiveType.CAPTURE_FLAG:
        _capture_progress = capture_duration
        _progress_text = "夺旗 100%（占领区域）"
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

func _set_progress_text(text: String) -> void:
    _progress_text = text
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

    _set_progress_text("夺旗 %.0f%%（占领区域）" % (_capture_progress / capture_duration * 100.0))
    _sync_timer -= delta
    if _sync_timer <= 0.0:
        _sync_timer = 0.15
        if NetworkManager.is_network_active() and multiplayer.is_server():
            NetworkManager.broadcast_to_ready(self, "_sync_capture_progress", [_capture_progress])

    if _capture_progress >= capture_duration:
        _complete()

@rpc("authority", "call_remote", "unreliable")
func _sync_capture_progress(progress_value: float) -> void:
    if _completed or _failed:
        return
    _capture_progress = progress_value
    _set_progress_text("夺旗 %.0f%%（占领区域）" % (_capture_progress / capture_duration * 100.0))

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
