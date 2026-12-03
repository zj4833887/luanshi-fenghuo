extends Node

signal combat_event(event: Dictionary)

const MAX_TRACKED_ATTACKS := 96

var _attack_rolls: Dictionary = {}
var _attack_targets: Dictionary = {}

func begin_attack() -> int:
    var attack_id := int(Time.get_ticks_usec() ^ randi())
    _attack_rolls[attack_id] = randf()
    _attack_targets[attack_id] = {}
    _trim_tracking()
    return attack_id

func try_proc(attack_id: int, target_id: int, proc_coefficient: float) -> bool:
    if attack_id == 0:
        return randf() <= clampf(proc_coefficient, 0.0, 1.0)
    var targets: Dictionary = _attack_targets.get(attack_id, {})
    if targets.has(target_id):
        return bool(targets[target_id])
    var roll: float = float(_attack_rolls.get(attack_id, randf()))
    var passed := roll <= clampf(proc_coefficient, 0.0, 1.0)
    targets[target_id] = passed
    _attack_targets[attack_id] = targets
    return passed

func emit_event(event_type: String, source: Node = null, payload: Dictionary = {}) -> void:
    var event := payload.duplicate()
    event["type"] = event_type
    event["source"] = source
    event["time_ms"] = Time.get_ticks_msec()
    combat_event.emit(event)

func _trim_tracking() -> void:
    while _attack_rolls.size() > MAX_TRACKED_ATTACKS:
        var oldest = _attack_rolls.keys()[0]
        _attack_rolls.erase(oldest)
        _attack_targets.erase(oldest)
