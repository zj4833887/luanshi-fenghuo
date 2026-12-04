extends RefCounted
class_name BackgroundAudit

## Validates the nine stage backdrop sets consumed by test_scene_controller.gd.
## Pure read-only inspection: it never mutates assets or scenes.
##
## Contract (docs/art-request-v5.md 5.1):
##   assets/backgrounds/layers/<stage>_{sky,far,mid,near,fore}.png  2400x1080 RGBA
##   assets/backgrounds/layers/<stage>_tile.png                     1024x256  RGBA

const DIR := "res://assets/backgrounds/layers/"
const STAGES: Array[String] = [
    "chapter1", "chapter2", "c2_hulao", "c2_luoyang", "chapter3",
    "chapter4", "chapter5", "hidden_nazhong", "hidden_beimang",
]
const LAYERS: Array[String] = ["sky", "far", "mid", "near", "fore", "tile"]
const LAYER_SIZE := {
    "sky": Vector2i(2400, 1080),
    "far": Vector2i(2400, 1080),
    "mid": Vector2i(2400, 1080),
    "near": Vector2i(2400, 1080),
    "fore": Vector2i(2400, 1080),
    "tile": Vector2i(1024, 256),
}

## Placeholder art from tools/generate_parallax_layers.py is flat-vector: very
## few distinct colours. Real painted layers are far richer, so this is a
## reliable "still a placeholder" signal without hashing files.
const PLACEHOLDER_UNIQUE_COLORS := 48

static func stage_path(stage: String, layer: String) -> String:
    return DIR + stage + "_" + layer + ".png"

static func has_stage(stage: String) -> bool:
    return ResourceLoader.exists(stage_path(stage, "sky")) \
        or ResourceLoader.exists(stage_path(stage, "mid"))

## Returns one entry per expected file:
##   {stage, layer, path, exists, size_ok, alpha_ok, placeholder, colors}
static func audit_stage(stage: String) -> Array[Dictionary]:
    var rows: Array[Dictionary] = []
    for layer in LAYERS:
        var path := stage_path(stage, layer)
        var row := {
            "stage": stage,
            "layer": layer,
            "path": path,
            "exists": false,
            "size_ok": false,
            "alpha_ok": false,
            "placeholder": false,
            "colors": 0,
            "size": Vector2i.ZERO,
        }
        if not ResourceLoader.exists(path):
            rows.append(row)
            continue
        var texture := load(path) as Texture2D
        if texture == null:
            rows.append(row)
            continue
        row["exists"] = true
        var image := texture.get_image()
        if image == null:
            rows.append(row)
            continue
        if image.is_compressed():
            image.decompress()
        var size := Vector2i(image.get_width(), image.get_height())
        row["size"] = size
        row["size_ok"] = size == LAYER_SIZE[layer]
        # Only the foreground layer must carry transparency (mist, branches,
        # embers). Sky/far/mid/near are full-bleed opaque plates by design.
        row["alpha_ok"] = true if layer != "fore" else _has_alpha(image)
        row["colors"] = _unique_colors(image)
        row["placeholder"] = int(row["colors"]) <= PLACEHOLDER_UNIQUE_COLORS
        rows.append(row)
    return rows

static func audit_all() -> Array[Dictionary]:
    var all: Array[Dictionary] = []
    for stage in STAGES:
        all.append_array(audit_stage(stage))
    return all

static func _has_alpha(image: Image) -> bool:
    if not image.detect_alpha():
        return false
    var w := image.get_width()
    var h := image.get_height()
    var step_x := maxi(w / 24, 1)
    var step_y := maxi(h / 24, 1)
    var y := 0
    while y < h:
        var x := 0
        while x < w:
            if image.get_pixel(x, y).a < 0.98:
                return true
            x += step_x
        y += step_y
    return false

static func _unique_colors(image: Image) -> int:
    var w := image.get_width()
    var h := image.get_height()
    var step_x := maxi(w / 40, 1)
    var step_y := maxi(h / 40, 1)
    var seen := {}
    var y := 0
    while y < h:
        var x := 0
        while x < w:
            var pixel := image.get_pixel(x, y)
            var key := ((int(pixel.r * 15.0) * 16 + int(pixel.g * 15.0)) * 16
                + int(pixel.b * 15.0))
            seen[key] = true
            if seen.size() > 256:
                return seen.size()
            x += step_x
        y += step_y
    return seen.size()
