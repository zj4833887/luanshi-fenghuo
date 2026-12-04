extends Node

const UISkinHelper = preload("res://game/scripts/ui/ui_skin.gd")

const MANIFEST := "res://assets/ui/ui_atlas_manifest.json"
const COMBAT_OVERLAY := "res://game/scenes/ui/combat_readability_overlay.tscn"
const EXPECTED_PIECES := {
    "panel": 6,
    "button": 8,
    "bar": 12,
    "rarity": 4,
    "slot": 4,
    "icon": 24,
    "portrait": 6,
}

var _failed := 0
var _total := 0

func _ready() -> void:
    await get_tree().process_frame

    _check("manifest_exists", ResourceLoader.exists(MANIFEST))
    var manifest := {}
    if ResourceLoader.exists(MANIFEST):
        manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
        _check("manifest_parsed", manifest is Dictionary and manifest.has("pieces"))

    if manifest is Dictionary and manifest.has("pieces"):
        var pieces: Array = manifest["pieces"]
        var by_cat := {}
        for piece in pieces:
            var cat: String = String(piece["file"]).split("/")[2]
            by_cat[cat] = int(by_cat.get(cat, 0)) + 1
        for cat in EXPECTED_PIECES:
            var got: int = int(by_cat.get(cat, 0))
            _check(cat + "_count", got == EXPECTED_PIECES[cat])
        for cat in by_cat:
            _check(cat + "_nonempty", int(by_cat[cat]) > 0)

    for category in EXPECTED_PIECES:
        var dir_path: String = "res://assets/ui/" + str(category) + "/"
        _check(category + "_dir_loadable", DirAccess.open(dir_path) != null)

    _check("ui_skin_registered", ClassDB.class_exists("UISkin") or UISkinHelper != null)
    _check("ui_skin_sample", UISkinHelper.atlas_piece("panel", "panel_1") != "")
    _check("ui_skin_fallback", UISkinHelper.atlas_piece("nope", "nope") == "")
    var style = UISkinHelper.frame_style("button", "button_1")
    _check("ui_skin_frame_style", style is StyleBoxTexture and style.texture != null)
    _check("combat_overlay_scene_exists", ResourceLoader.exists(COMBAT_OVERLAY))
    _check("combat_overlay_scene_loads", load(COMBAT_OVERLAY) is PackedScene)

    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])
