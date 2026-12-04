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

## "Is this layer still generated?" cannot be answered from pixel statistics.
## A painted night sky can be almost monochrome; a flat-vector gradient can
## contain thousands of distinct colours. So we stamp the SHA-256 of every
## layer the generator writes into _provenance.json, and treat a layer as a
## placeholder only while the file still hashes to a value we produced.
##
## Regenerate the stamp after running paint_backgrounds.py:
##     python tools/stamp_background_provenance.py
const PROVENANCE_PATH := "res://assets/backgrounds/layers/_provenance.json"
const PLACEHOLDER_UNIQUE_COLORS := 48

static func stage_path(stage: String, layer: String) -> String:
    return DIR + stage + "_" + layer + ".png"

static func _load_provenance() -> Dictionary:
    if not FileAccess.file_exists(PROVENANCE_PATH):
        return {}
    var file := FileAccess.open(PROVENANCE_PATH, FileAccess.READ)
    if file == null:
        return {}
    var text := file.get_as_text()
    file.close()
    var parsed = JSON.parse_string(text)
    return parsed if parsed is Dictionary else {}

static func _sha256_of(path: String) -> String:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return ""
    var ctx := HashingContext.new()
    ctx.start(HashingContext.HASH_SHA256)
    var remaining := file.get_length()
    while remaining > 0:
        var chunk := file.get_buffer(mini(remaining, 1 << 20))
        if chunk.is_empty():
            break
        ctx.update(chunk)
        remaining -= chunk.size()
    file.close()
    return ctx.finish().hex_encode()

static func has_stage(stage: String) -> bool:
    return ResourceLoader.exists(stage_path(stage, "sky")) \
        or ResourceLoader.exists(stage_path(stage, "mid"))

## Returns one entry per expected file:
##   {stage, layer, path, exists, size_ok, alpha_ok, placeholder, colors,
##    edge_energy}
static func audit_stage(stage: String) -> Array[Dictionary]:
    var rows: Array[Dictionary] = []
    var provenance := _load_provenance()
    var stage_stamp: Dictionary = provenance.get(stage, {})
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
            "edge_energy": 0.0,
            "generated": false,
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
        row["edge_energy"] = _edge_energy(image)
        var stamp := str(stage_stamp.get(layer, ""))
        var generated := stamp != "" and _sha256_of(path) == stamp
        row["generated"] = generated
        # A generated file is a placeholder. A file the artist has replaced is
        # real art, regardless of how few colours it happens to use.
        row["placeholder"] = generated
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

## Mean absolute luminance difference between horizontally adjacent sampled
## pixels. Flat vector art scores near 0; painted/noisy art scores much
## higher because every sample line crosses brush texture or grain.
static func _edge_energy(image: Image) -> float:
    var w := image.get_width()
    var h := image.get_height()
    var step_x := maxi(w / 40, 1)
    var step_y := maxi(h / 40, 1)
    var total := 0.0
    var samples := 0
    var y := 0
    while y < h:
        var x := 0
        while x < w - step_x:
            var left := image.get_pixel(x, y)
            var right := image.get_pixel(x + step_x, y)
            total += absf(left.r - right.r) + absf(left.g - right.g) + absf(left.b - right.b)
            samples += 1
            x += step_x
        y += step_y
    if samples == 0:
        return 0.0
    # Normalise to a 0..1-ish scale so the threshold stays readable.
    return (total / float(samples)) / 3.0