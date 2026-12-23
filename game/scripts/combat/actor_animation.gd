extends Sprite2D

## Drives the 6x3 TapNow actor strips that live in res://assets/actors/.
## Row 0 = idle (6 frames), row 1 = walk (6 frames), row 2 = attack (6 frames).
## The strips are authored at a fixed 256x420 cell so hframes=18 is enough and
## every frame shares the same baseline.
##
## Bosses with the newer P1-1 delivery use 18 individual 768x768 frames under
## res://assets/actors/bosses/<id>/<id>_00.png. Those frames are loaded first;
## the legacy strip path remains the fallback for every other actor.

const CELL_WIDTH := 256
const CELL_HEIGHT := 420
const COLUMNS := 6
const ROWS := 3
const TOTAL_FRAMES := COLUMNS * ROWS
const STRIP_DIR := "res://assets/actors/"
const BOSS_FRAME_DIR := "res://assets/actors/bosses/"
const BOSS_FRAME_SIZE := Vector2(768, 768)
const BOSS_FRAME_FOOT_Y := 722.0
const BOSS_FPS := 13.0
const HERO_FRAME_DIR := "res://assets/actors/heroes/"
const HERO_IDS := ["guanyu", "zhaoyun", "zhangfei", "huangzhong", "zhugeliang", "huaxiong"]
## Non-playable actors that share the 256x420 six-action hero format but live
## outside res://assets/actors/heroes/ (v10 elite_general + affix overlays).
const EXTRA_ACTOR_DIRS := {
    "elite_general": "res://assets/actors/elite_general/",
}
const HERO_ACTIONS := {
    "idle": 8, "walk": 8, "attack": 6, "skill": 10, "hit": 3, "death": 8,
}
const HERO_FPS := {
    "idle": 6.0, "walk": 12.0, "attack": 18.0, "skill": 15.0, "hit": 10.0, "death": 8.0,
}

## Shared silhouette treatment for every actor. The painted backdrops are soft
## and the strips are hard-edged, so without an inked contour plus depth haze
## the figures read as stickers pasted onto the scene.
const ACTOR_SHADING := preload("res://game/scripts/vfx/actor_shading.gdshader")

enum State { IDLE, WALK, ATTACK, SKILL, HIT, DEATH }

@export var actor_id: String = "":
    set = set_actor_id
@export var display_height: float = 150.0
@export var fps_idle: float = 6.0
@export var fps_walk: float = 12.0
@export var fps_attack: float = 18.0

var _state: int = State.IDLE
var _frame_accum: float = 0.0
var _frame_index: int = 0
var _strip: Texture2D = null
var _boss_frames: Array[Texture2D] = []
var _hero_frames: Dictionary = {}
var _hero_strips: Dictionary = {}
var _loaded_id: String = ""
var _facing: int = 1
var _attack_time_left: float = 0.0
var _state_time_left: float = 0.0
## Extra perspective multiplier layered on top of display_height. The 2.5D
## depth lanes push back-lane actors slightly smaller without touching art.
var depth_scale: float = 1.0
var _shading: ShaderMaterial = null
var _depth_shade: float = 0.0

func _ready() -> void:
    _ensure_shading()
    centered = true
    # Boss frames are single 768x768 images, so the 18-column strip grid must
    # not be applied on top of them or the sprite is sliced into slivers.
    if _boss_frames.is_empty():
        hframes = TOTAL_FRAMES
        vframes = 1
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    if actor_id != "":
        set_actor_id(actor_id)

func set_actor_id(value: String) -> void:
    actor_id = value
    if value == _loaded_id:
        if not _boss_frames.is_empty():
            hframes = 1
            vframes = 1
        return
    _strip = null
    _boss_frames.clear()
    _hero_frames.clear()
    _hero_strips.clear()
    _loaded_id = ""
    if _load_boss_frames(value):
        return
    if _load_hero_frames(value):
        return
    var path := STRIP_DIR + value + ".png"
    if ResourceLoader.exists(path):
        var loaded := load(path) as Texture2D
        if loaded != null:
            _strip = loaded
            _loaded_id = value
            texture = _strip
            hframes = TOTAL_FRAMES
            vframes = 1
            _apply_scale()
            _set_frame(0, State.IDLE)
            return
    _load_placeholder_frames(value)

func has_art() -> bool:
    return not _boss_frames.is_empty() or not _hero_frames.is_empty() \
        or not _hero_strips.is_empty() or _strip != null

## Placeholder art is only used when no real sheet exists for this actor, so the
## generated stand-in can never shadow the hand-drawn strips.
func _load_placeholder_frames(value: String) -> bool:
    if not value in HERO_IDS:
        return false
    var directory: String = "res://assets/actors/heroes_placeholder/" + value + "/"
    if not ResourceLoader.exists(directory + "idle_strip.png"):
        return false
    var loaded_any := false
    for action_key in HERO_ACTIONS.keys():
        var action: String = str(action_key)
        var strip_path: String = directory + action + "_strip.png"
        if not ResourceLoader.exists(strip_path):
            continue
        var strip := load(strip_path) as Texture2D
        if strip == null:
            continue
        _hero_strips[action] = strip
        loaded_any = true
    if not loaded_any:
        return false
    _loaded_id = value
    _apply_hero_frame("idle", 0)
    _apply_scale()
    return true

func _load_hero_frames(value: String) -> bool:
    if not value in HERO_IDS and not EXTRA_ACTOR_DIRS.has(value):
        return false
    var directory: String = EXTRA_ACTOR_DIRS.get(value, HERO_FRAME_DIR + value + "/")
    if not ResourceLoader.exists(directory + "idle_strip.png"):
        return false
    var loaded_any := false
    for action_key in HERO_ACTIONS.keys():
        var action: String = str(action_key)
        var count: int = int(HERO_ACTIONS[action])
        var frames: Array[Texture2D] = []
        for index in count:
            var path := directory + "%s_%s_%02d.png" % [value, action, index]
            if not ResourceLoader.exists(path):
                frames.clear()
                break
            var loaded := load(path) as Texture2D
            if loaded == null:
                frames.clear()
                break
            frames.append(loaded)
        if not frames.is_empty():
            _hero_frames[action] = frames
            loaded_any = true
            continue
        var strip_path: String = directory + action + "_strip.png"
        if ResourceLoader.exists(strip_path):
            var strip := load(strip_path) as Texture2D
            if strip != null:
                _hero_strips[action] = strip
                loaded_any = true
    if not loaded_any:
        return false
    _loaded_id = value
    _apply_hero_frame("idle", 0)
    _apply_scale()
    return true

func _hero_frame_count(action: String) -> int:
    if _hero_frames.has(action):
        return (_hero_frames[action] as Array).size()
    if _hero_strips.has(action):
        var strip := _hero_strips[action] as Texture2D
        var per := int(HERO_ACTIONS.get(action, 6))
        return maxi(int(round(float(strip.get_width()) / float(CELL_WIDTH))), per)
    return 0

func _apply_hero_frame(action: String, index: int) -> void:
    if _hero_frames.has(action):
        var frames := _hero_frames[action] as Array
        if frames.is_empty():
            return
        texture = frames[clampi(index, 0, frames.size() - 1)] as Texture2D
        hframes = 1
        vframes = 1
        frame = 0
        return
    if _hero_strips.has(action):
        texture = _hero_strips[action] as Texture2D
        hframes = maxi(_hero_frame_count(action), 1)
        vframes = 1
        frame = clampi(index, 0, hframes - 1)

func _is_hero_art() -> bool:
    return not _hero_frames.is_empty() or not _hero_strips.is_empty()

func play_skill(duration: float = 0.7) -> void:
    if not _is_hero_art():
        return
    _switch_state(State.SKILL)
    _state_time_left = maxf(duration, 0.1)

func play_hit(duration: float = 0.22) -> void:
    if not _is_hero_art():
        return
    _switch_state(State.HIT)
    _state_time_left = maxf(duration, 0.05)

func play_death() -> void:
    if not _is_hero_art():
        return
    _switch_state(State.DEATH)
    _state_time_left = 0.0

func revive_to_idle() -> void:
    if not _is_hero_art():
        return
    _state = State.IDLE
    _frame_accum = 0.0
    _frame_index = 0
    _attack_time_left = 0.0
    _state_time_left = 0.0
    _apply_hero_frame("idle", 0)

func _load_boss_frames(value: String) -> bool:
    var directory := BOSS_FRAME_DIR + value + "/"
    var frames: Array[Texture2D] = []
    for index in TOTAL_FRAMES:
        var path := directory + "%s_%02d.png" % [value, index]
        if not ResourceLoader.exists(path):
            frames.clear()
            break
        var loaded := load(path) as Texture2D
        if loaded == null:
            frames.clear()
            break
        frames.append(loaded)
    if frames.is_empty():
        return false
    _boss_frames = frames
    _loaded_id = value
    texture = _boss_frames[0]
    hframes = 1
    vframes = 1
    _apply_scale()
    _set_frame(0, State.IDLE)
    return true

func _apply_scale() -> void:
    var source_height := CELL_HEIGHT
    if not _boss_frames.is_empty():
        source_height = int(BOSS_FRAME_SIZE.y)
    var art_scale := display_height / float(source_height)
    scale = Vector2(art_scale, art_scale) * depth_scale
    # Cell is bottom-anchored: align the feet with the collider bottom so the
    # sprite stands on the same ground as the physics body.
    var foot_offset := 0.0
    var body := get_parent().get_node_or_null("CollisionShape2D") as CollisionShape2D
    if body != null and body.shape is RectangleShape2D:
        foot_offset = (body.shape as RectangleShape2D).size.y * 0.5
    if not _boss_frames.is_empty():
        position = Vector2(
            0.0,
            foot_offset - (BOSS_FRAME_FOOT_Y - BOSS_FRAME_SIZE.y * 0.5) * art_scale
        )
    else:
        position = Vector2(0.0, -CELL_HEIGHT * 0.5 * art_scale + foot_offset)

func set_depth_scale(value: float) -> void:
    var clamped := clampf(value, 0.72, 1.28)
    if is_equal_approx(clamped, depth_scale):
        return
    depth_scale = clamped
    _apply_scale()

## Signed lane shading: -1 is the farthest back lane, +1 the front lane.
## Kept separate from set_depth_scale because both the back and the front lane
## shrink slightly, but only the back lane takes atmospheric haze.
func set_depth_shade(value: float) -> void:
    var clamped := clampf(value, -1.0, 1.0)
    if is_equal_approx(clamped, _depth_shade):
        return
    _depth_shade = clamped
    _ensure_shading()
    if _shading != null:
        _shading.set_shader_parameter("depth_shade", clamped)

func _ensure_shading() -> void:
    if _shading != null:
        return
    _shading = ShaderMaterial.new()
    _shading.shader = ACTOR_SHADING
    _shading.set_shader_parameter("depth_shade", _depth_shade)
    material = _shading

func set_facing(direction: int) -> void:
    _facing = 1 if direction >= 0 else -1
    flip_h = _facing < 0

func play_idle() -> void:
    if _state == State.DEATH:
        return
    if _state == State.ATTACK and _attack_time_left > 0.0:
        return
    _switch_state(State.IDLE)

func play_walk() -> void:
    if _state == State.DEATH:
        return
    if _state == State.ATTACK and _attack_time_left > 0.0:
        return
    _switch_state(State.WALK)

func play_attack(duration: float = 0.34) -> void:
    _switch_state(State.ATTACK)
    _attack_time_left = maxf(duration, 0.05)
    _frame_accum = 0.0
    _frame_index = 0
    if _is_hero_art():
        _state_time_left = _attack_time_left
        _apply_hero_frame("attack", 0)
        return
    _set_frame(0, State.ATTACK)

func is_attacking() -> bool:
    return _state == State.ATTACK

func _switch_state(next_state: int) -> void:
    if _state == next_state:
        return
    _state = next_state
    _frame_accum = 0.0
    _frame_index = 0
    if _is_hero_art():
        _apply_hero_frame(_hero_action_for_state(next_state), 0)
        return
    _set_frame(0, next_state)

func _process(delta: float) -> void:
    if not has_art():
        return
    if _is_hero_art():
        _process_hero(delta)
        return
    if _state == State.ATTACK:
        _attack_time_left = maxf(_attack_time_left - delta, 0.0)
        if _attack_time_left <= 0.0:
            _switch_state(State.IDLE)
            return

    var fps := BOSS_FPS if not _boss_frames.is_empty() else fps_idle
    if _state == State.WALK:
        fps = BOSS_FPS if not _boss_frames.is_empty() else fps_walk
    elif _state == State.ATTACK:
        fps = BOSS_FPS if not _boss_frames.is_empty() else fps_attack

    _frame_accum += delta * fps
    if _frame_accum < 1.0:
        return
    _frame_accum = 0.0
    _frame_index += 1
    var frame_count := TOTAL_FRAMES if not _boss_frames.is_empty() else COLUMNS
    if _frame_index >= frame_count:
        _frame_index = 0 if _state != State.ATTACK else frame_count - 1
    _set_frame(_frame_index, _state)

func _process_hero(delta: float) -> void:
    if _state in [State.ATTACK, State.SKILL, State.HIT]:
        _state_time_left = maxf(_state_time_left - delta, 0.0)
        if _state_time_left <= 0.0:
            _switch_state(State.IDLE)
            return
    var action := _hero_action_for_state(_state)
    var fps: float = float(HERO_FPS.get(action, 8.0))
    var frame_count := _hero_frame_count(action)
    if frame_count <= 1:
        return
    _frame_accum += delta * fps
    if _frame_accum < 1.0:
        return
    _frame_accum = 0.0
    _frame_index += 1
    var hold_last := _state in [State.ATTACK, State.SKILL, State.DEATH]
    if _frame_index >= frame_count:
        _frame_index = frame_count - 1 if hold_last else 0
    _apply_hero_frame(action, _frame_index)

func _hero_action_for_state(state: int) -> String:
    match state:
        State.WALK:
            return "walk"
        State.ATTACK:
            return "attack"
        State.SKILL:
            return "skill"
        State.HIT:
            return "hit"
        State.DEATH:
            return "death"
        _:
            return "idle"

func _set_frame(index: int, row_state: int) -> void:
    if not _boss_frames.is_empty():
        var frame_index := clampi(index, 0, _boss_frames.size() - 1)
        frame = 0
        texture = _boss_frames[frame_index]
        return
    var row := 0
    if row_state == State.WALK:
        row = 1
    elif row_state == State.ATTACK:
        row = 2
    frame = row * COLUMNS + clampi(index, 0, COLUMNS - 1)
