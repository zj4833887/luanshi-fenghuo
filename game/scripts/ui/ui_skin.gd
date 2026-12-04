extends RefCounted
class_name UISkin

## Lightweight style helpers that consume the sliced P1-2 UI atlas
## (assets/ui/<category>/*.png, manifest at assets/ui/ui_atlas_manifest.json).
## Pure resource helpers: they never touch game_hud.gd / player.gd.

const CATEGORIES := [
    "panel", "button", "bar", "rarity", "slot", "icon", "portrait",
]

static func atlas_piece(category: String, name: String) -> String:
    var path := "res://assets/ui/%s/%s.png" % [category, name]
    return path if ResourceLoader.exists(path) else ""

static func atlas_exists() -> bool:
    for category_key in CATEGORIES:
        var category: String = str(category_key)
        var dir: String = "res://assets/ui/" + category + "/"
        if ResourceLoader.exists(dir + category + "_1.png"):
            return true
    return false

## Nine-patch style box from a sliced frame image.
static func frame_style(
    category: String,
    name: String,
    fill: Color = Color(0.045, 0.058, 0.07, 0.92),
    border_wide: bool = false
) -> StyleBoxTexture:
    var path: String = atlas_piece(category, name)
    if path == "":
        return null
    var style := StyleBoxTexture.new()
    style.texture = load(path)
    var m := 24 if border_wide else 14
    style.texture_margin_left = m
    style.texture_margin_right = m
    style.texture_margin_top = m
    style.texture_margin_bottom = m
    style.content_margin_left = 18.0
    style.content_margin_right = 18.0
    style.content_margin_top = 14.0
    style.content_margin_bottom = 14.0
    return style

static func _fallback_flat(fill: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.set_corner_radius_all(3)
    style.content_margin_left = 18.0
    style.content_margin_right = 18.0
    style.content_margin_top = 14.0
    style.content_margin_bottom = 14.0
    return style

## ProgressBar background/fill pair built from the sliced bar pieces.
## `index` picks the bar variant (1..12); falls back to flat colours.
static func bar_styles(
    index: int,
    fill: Color,
    edge: Color
) -> Dictionary:
    var back_name := "bar_%d" % clampi(index, 1, 12)
    var back_path := atlas_piece("bar", back_name)
    var back: StyleBox = null
    if back_path != "":
        var back_style := StyleBoxTexture.new()
        back_style.texture = load(back_path)
        back_style.texture_margin_left = 12
        back_style.texture_margin_right = 12
        back_style.texture_margin_top = 6
        back_style.texture_margin_bottom = 6
        back = back_style
    else:
        var flat_back := StyleBoxFlat.new()
        flat_back.bg_color = Color(0.015, 0.020, 0.024, 0.92)
        flat_back.border_color = Color(0.16, 0.15, 0.13, 1.0)
        flat_back.set_border_width_all(1)
        flat_back.set_corner_radius_all(2)
        back = flat_back
    var front := StyleBoxFlat.new()
    front.bg_color = fill
    front.border_color = edge
    front.set_border_width_all(1)
    front.set_corner_radius_all(2)
    return {"background": back, "fill": front}
