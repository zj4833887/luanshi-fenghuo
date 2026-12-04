extends RefCounted
## Loads per-hero action assets for the six playable heroes.
##
## Layout contract (same style as the boss frame loader):
##   res://assets/actors/heroes/<id>/<action>_strip.png         (frames x CELL_W x CELL_H)
##   res://assets/actors/heroes/<id>/<id>_<action>_NN.png       (single frames, preferred)
##   res://assets/actors/heroes_placeholder/<id>/<action>_strip.png
##                                                              (generated stand-in)
##   res://assets/actors/<id>.png                               (legacy 6x3 strip fallback)
##
## Real artist sheets are dropped in with the exact same names/format and the
## loader will pick them up with zero engine changes.

const HERO_IDS := ["guanyu", "zhaoyun", "zhangfei", "huangzhong", "zhugeliang", "huaxiong"]
const CELL_WIDTH := 256
const CELL_HEIGHT := 420
const FOOT_Y := 392.0
const ACTION_FRAMES := {
    "idle": 8, "walk": 8, "attack": 6, "skill": 10, "hit": 3, "death": 8,
}
const ACTIONS := ["idle", "walk", "attack", "skill", "hit", "death"]

const HERO_DIR := "res://assets/actors/heroes/"
const PLACEHOLDER_DIR := "res://assets/actors/heroes_placeholder/"
const LEGACY_DIR := "res://assets/actors/"

static func hero_ids() -> Array[String]:
    var ids: Array[String] = []
    for id in HERO_IDS:
        ids.append(id)
    return ids

static func action_frames(action: String) -> int:
    return int(ACTION_FRAMES.get(action, 6))

static func strip_path(actor_id: String, action: String) -> String:
    return HERO_DIR + actor_id + "/" + action + "_strip.png"

static func frame_path(actor_id: String, action: String, index: int) -> String:
    return HERO_DIR + actor_id + "/%s_%s_%02d.png" % [actor_id, action, index]

static func has_action_art(actor_id: String, action: String) -> bool:
    var count := action_frames(action)
    for index in count:
        if ResourceLoader.exists(frame_path(actor_id, action, index)):
            return true
    return ResourceLoader.exists(strip_path(actor_id, action))

## Returns normalized per-action data:
##   { "frames": Array[Texture2D], "strip": Texture2D, "count": int }
## Frames-first, strip fallback, legacy 6x3 fallback (idle/walk/attack only).
static func load_action(actor_id: String, action: String) -> Dictionary:
    var count := action_frames(action)
    var frames: Array[Texture2D] = []
    var strip: Texture2D = null

    for index in count:
        var path := frame_path(actor_id, action, index)
        if not ResourceLoader.exists(path):
            frames.clear()
            break
        var frame := load(path) as Texture2D
        if frame == null:
            frames.clear()
            break
        frames.append(frame)

    if frames.is_empty():
        var strip_path_str := strip_path(actor_id, action)
        if ResourceLoader.exists(strip_path_str):
            strip = load(strip_path_str) as Texture2D

    if strip == null and frames.is_empty():
        # Generated stand-in: only used when no hand-drawn sheet exists, so real
        # art always wins by filename.
        var placeholder := PLACEHOLDER_DIR + actor_id + "/" + action + "_strip.png"
        if ResourceLoader.exists(placeholder):
            strip = load(placeholder) as Texture2D

    if strip == null and frames.is_empty():
        var legacy := LEGACY_DIR + actor_id + ".png"
        if action in ["idle", "walk", "attack"] and ResourceLoader.exists(legacy):
            strip = load(legacy) as Texture2D

    var result_count := count
    if strip != null and strip is Texture2D:
        var current := strip as Texture2D
        # Legacy 6x3 strips are used as a horizontal 6-frame row; hero strips
        # are authored at exactly frames x CELL_W.
        result_count = int(floorf(float(current.get_width()) / float(CELL_WIDTH)))
    return {
        "frames": frames,
        "strip": strip,
        "count": result_count if result_count > 0 else count,
    }

static func cell_size() -> Vector2:
    return Vector2(CELL_WIDTH, CELL_HEIGHT)

static func foot_y() -> float:
    return FOOT_Y
