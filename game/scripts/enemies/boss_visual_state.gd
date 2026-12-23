extends RefCounted

## Explicit six-state playback for bosses.
##
## The delivered boss sheets contain eighteen real frames split into three
## authored groups (idle 0-5, walk 6-11, attack 12-17). ActorAnimation used to
## loop all eighteen frames for every state and silently ignored skill / hit /
## death for boss art, so a boss casting a spell looked exactly like a boss
## standing still.
##
## This helper takes over the sprite after ActorAnimation finishes loading the
## frames. It drives texture swaps directly, which lets each state use its own
## frame range and cadence without touching the shared hero animation code.

enum State { IDLE, WALK, ATTACK, SKILL, HIT, DEATH }

const STATE_NAMES := {
    State.IDLE: "idle",
    State.WALK: "walk",
    State.ATTACK: "attack",
    State.SKILL: "skill",
    State.HIT: "hit",
    State.DEATH: "death",
}

# start, end, fps, loop
const STATE_RANGES := {
    State.IDLE: [0, 5, 6.0, true],
    State.WALK: [6, 11, 12.0, true],
    State.ATTACK: [12, 17, 18.0, true],
    # The delivery has no dedicated cast frames. Reusing the attack arc at a
    # slower cadence reads as a committed cast, while the telegraph FX carries
    # the actual threat.
    State.SKILL: [12, 17, 11.0, true],
    # No flinch art either. The opening stance plus the engine's recoil tween
    # and white flash sells the interruption better than a frozen swing.
    State.HIT: [0, 1, 18.0, false],
    State.DEATH: [17, 17, 8.0, false],
}

var _sprite: Sprite2D = null
var _frames: Array[Texture2D] = []
var _state: int = State.IDLE
var _frame_index: int = 0
var _frame_accum: float = 0.0
var _time_left: float = 0.0


func setup(sprite: Sprite2D) -> bool:
    _sprite = sprite
    if _sprite == null:
        return false
    var raw_frames: Variant = _sprite.get("_boss_frames")
    if raw_frames is Array:
        for entry in raw_frames:
            if entry is Texture2D:
                _frames.append(entry as Texture2D)
    if _frames.size() < 6:
        return false
    # ActorAnimation must stop its own all-frame loop or it will overwrite the
    # state-specific frame we set here on the next process tick.
    _sprite.set_process(false)
    play_idle()
    return true


func has_frames() -> bool:
    return _frames.size() >= 6


func get_state_name() -> String:
    return str(STATE_NAMES.get(_state, "idle"))


func get_frame_index() -> int:
    return _frame_index


func get_frame_texture() -> Texture2D:
    if _frames.is_empty():
        return null
    return _frames[clampi(_frame_index, 0, _frames.size() - 1)]


func play_idle() -> void:
    _switch_state(State.IDLE, 0.0)


func play_walk() -> void:
    _switch_state(State.WALK, 0.0)


func play_attack(duration: float) -> void:
    _switch_state(State.ATTACK, maxf(duration, 0.05))


func play_skill(duration: float) -> void:
    _switch_state(State.SKILL, maxf(duration, 0.05))


func play_hit(duration: float = 0.22) -> void:
    _switch_state(State.HIT, maxf(duration, 0.05))


func play_death() -> void:
    _state = State.DEATH
    _frame_accum = 0.0
    _time_left = 0.0
    _frame_index = int(STATE_RANGES[State.DEATH][0])
    _apply_frame()


func advance(delta: float) -> void:
    if _sprite == null or _frames.is_empty() or _state == State.DEATH:
        return
    var bounds: Array = STATE_RANGES[_state]
    var start: int = bounds[0]
    var end: int = bounds[1]
    var fps: float = bounds[2]
    var loops: bool = bounds[3]
    if _time_left > 0.0:
        _time_left = maxf(_time_left - delta, 0.0)
        if _time_left <= 0.0:
            play_idle()
            return
    if start == end:
        return
    _frame_accum += delta * fps
    if _frame_accum < 1.0:
        return
    _frame_accum = 0.0
    _frame_index += 1
    if _frame_index > end:
        _frame_index = start if loops else end
    _apply_frame()


func _switch_state(next_state: int, duration: float) -> void:
    _state = next_state
    _time_left = duration
    _frame_accum = 0.0
    _frame_index = int(STATE_RANGES[next_state][0])
    _apply_frame()


func _apply_frame() -> void:
    if _sprite == null or _frames.is_empty():
        return
    _frame_index = clampi(_frame_index, 0, _frames.size() - 1)
    _sprite.hframes = 1
    _sprite.vframes = 1
    _sprite.frame = 0
    _sprite.texture = _frames[_frame_index]
