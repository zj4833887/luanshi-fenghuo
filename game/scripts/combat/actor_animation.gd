extends Sprite2D

## Drives the 6x3 TapNow actor strips that live in res://assets/actors/.
## Row 0 = idle (6 frames), row 1 = walk (6 frames), row 2 = attack (6 frames).
## The strips are authored at a fixed 256x420 cell so hframes=18 is enough and
## every frame shares the same baseline.

const CELL_WIDTH := 256
const CELL_HEIGHT := 420
const COLUMNS := 6
const ROWS := 3
const TOTAL_FRAMES := COLUMNS * ROWS
const STRIP_DIR := "res://assets/actors/"

enum State { IDLE, WALK, ATTACK }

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
var _loaded_id: String = ""
var _facing: int = 1
var _attack_time_left: float = 0.0

func _ready() -> void:
    centered = true
    hframes = TOTAL_FRAMES
    vframes = 1
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    if actor_id != "":
        set_actor_id(actor_id)

func set_actor_id(value: String) -> void:
    actor_id = value
    if value == _loaded_id:
        return
    var path := STRIP_DIR + value + ".png"
    if not ResourceLoader.exists(path):
        return
    var loaded := load(path) as Texture2D
    if loaded == null:
        return
    _strip = loaded
    _loaded_id = value
    texture = _strip
    hframes = TOTAL_FRAMES
    vframes = 1
    _apply_scale()
    _set_frame(0, State.IDLE)

func has_art() -> bool:
    return _strip != null

func _apply_scale() -> void:
    var art_scale := display_height / float(CELL_HEIGHT)
    scale = Vector2(art_scale, art_scale)
    # Cell is bottom-anchored: align the feet with the collider bottom so the
    # sprite stands on the same ground as the physics body.
    var foot_offset := 0.0
    var body := get_parent().get_node_or_null("CollisionShape2D") as CollisionShape2D
    if body != null and body.shape is RectangleShape2D:
        foot_offset = (body.shape as RectangleShape2D).size.y * 0.5
    position = Vector2(0.0, -CELL_HEIGHT * 0.5 * art_scale + foot_offset)

func set_facing(direction: int) -> void:
    _facing = 1 if direction >= 0 else -1
    flip_h = _facing < 0

func play_idle() -> void:
    if _state == State.ATTACK and _attack_time_left > 0.0:
        return
    _switch_state(State.IDLE)

func play_walk() -> void:
    if _state == State.ATTACK and _attack_time_left > 0.0:
        return
    _switch_state(State.WALK)

func play_attack(duration: float = 0.34) -> void:
    _switch_state(State.ATTACK)
    _attack_time_left = maxf(duration, 0.05)
    _frame_accum = 0.0
    _frame_index = 0
    _set_frame(0, State.ATTACK)

func is_attacking() -> bool:
    return _state == State.ATTACK

func _switch_state(next_state: int) -> void:
    if _state == next_state:
        return
    _state = next_state
    _frame_accum = 0.0
    _frame_index = 0
    _set_frame(0, next_state)

func _process(delta: float) -> void:
    if _strip == null:
        return
    if _state == State.ATTACK:
        _attack_time_left = maxf(_attack_time_left - delta, 0.0)
        if _attack_time_left <= 0.0:
            _switch_state(State.IDLE)
            return

    var fps := fps_idle
    if _state == State.WALK:
        fps = fps_walk
    elif _state == State.ATTACK:
        fps = fps_attack

    _frame_accum += delta * fps
    if _frame_accum < 1.0:
        return
    _frame_accum = 0.0
    _frame_index += 1
    if _frame_index >= COLUMNS:
        _frame_index = 0 if _state != State.ATTACK else COLUMNS - 1
    _set_frame(_frame_index, _state)

func _set_frame(index: int, row_state: int) -> void:
    var row := 0
    if row_state == State.WALK:
        row = 1
    elif row_state == State.ATTACK:
        row = 2
    frame = row * COLUMNS + clampi(index, 0, COLUMNS - 1)
