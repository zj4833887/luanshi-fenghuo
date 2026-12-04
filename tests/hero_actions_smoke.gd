extends Node

const LOADER := preload("res://game/scripts/combat/hero_action_loader.gd")

var _failed: int = 0
var _total: int = 0

func _ready() -> void:
    await get_tree().process_frame
    _check_manifest()
    _check_strips()
    _check_loader()
    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _check_manifest() -> void:
    for hero in LOADER.hero_ids():
        for action in LOADER.ACTIONS:
            var count: int = LOADER.action_frames(action)
            var strip_path := LOADER.strip_path(hero, action)
            _check("%s:%s:strip_path" % [hero, action],
                   strip_path == "res://assets/actors/heroes/%s/%s_strip.png" % [hero, action])
            # Frame path sanity.
            var frame_path := LOADER.frame_path(hero, action, 0)
            _check("%s:%s:frame_path" % [hero, action],
                   frame_path == "res://assets/actors/heroes/%s/%s_%s_00.png" % [hero, hero, action])
            _check("%s:%s:frames" % [hero, action], count in [8, 6, 10, 3])

func _check_strips() -> void:
    for hero in LOADER.hero_ids():
        for action in LOADER.ACTIONS:
            var count: int = LOADER.action_frames(action)
            # Real art wins; the generated stand-in is the fallback.
            var full_path := ProjectSettings.globalize_path(
                LOADER.strip_path(hero, action))
            if not FileAccess.file_exists(full_path):
                full_path = ProjectSettings.globalize_path(
                    LOADER.PLACEHOLDER_DIR + hero + "/" + action + "_strip.png")
            var exists := FileAccess.file_exists(full_path)
            _check("%s:%s:exists" % [hero, action], exists)
            if exists:
                var image := Image.load_from_file(full_path)
                _check("%s:%s:size" % [hero, action],
                       image.get_width() == count * LOADER.CELL_WIDTH
                       and image.get_height() == LOADER.CELL_HEIGHT)
                _check("%s:%s:has_alpha" % [hero, action],
                       image.detect_alpha() != Image.ALPHA_NONE and not image.is_empty())
                var nonempty := _has_non_transparent_pixel(image)
                _check("%s:%s:nonempty" % [hero, action], nonempty)
                # Foot baseline sanity: some pixel below y=380 should carry alpha.
                var below_feet := _has_alpha_below(image, 380)
                _check("%s:%s:foot_base" % [hero, action], below_feet)

func _check_loader() -> void:
    for hero in LOADER.hero_ids():
        for action in LOADER.ACTIONS:
            var data := LOADER.load_action(hero, action)
            var has_content := (data.get("frames") as Array).size() > 0 \
                               or data.get("strip") != null
            _check("%s:%s:loader_has" % [hero, action], has_content)
            if (data.get("frames") as Array).size() > 0:
                _check("%s:%s:frame_count" % [hero, action],
                       (data.get("frames") as Array).size() == LOADER.action_frames(action))

func _has_non_transparent_pixel(image: Image) -> bool:
    if image.detect_alpha() == Image.ALPHA_NONE:
        return true
    for y in range(0, image.get_height(), 4):
        for x in range(0, image.get_width(), 4):
            if image.get_pixel(x, y).a > 0.02:
                return true
    return false

func _has_alpha_below(image: Image, y_min: int) -> bool:
    if image.detect_alpha() == Image.ALPHA_NONE:
        return true
    for y in range(y_min, image.get_height()):
        for x in range(0, image.get_width(), 8):
            if image.get_pixel(x, y).a > 0.02:
                return true
    return false
