extends Node

## Every authored item must ship its own icon. Before this the panels reused
## seven element glyphs, so 38 items rendered as six shapes. The check walks the
## item table (not the folder) so a missing or misnamed file fails here instead
## of showing up as a placeholder in a shop the player is looking at.

const ItemDatabase := preload("res://game/scripts/item_database.gd")
const ShopPanel := preload("res://game/scripts/ui/shop_panel.gd")
const InventoryPanel := preload("res://game/scripts/ui/inventory_panel.gd")
const ResultPanel := preload("res://game/scripts/ui/result_screen_v2.gd")

## Sampling is deliberately cheap: the imported textures are VRAM-compressed,
## so per-pixel get_pixel() (and even get_data()) stalls the frame. Transparency
## is verified by tools/slice_item_icons.py --check, which writes a contact
## sheet; here we only assert the engine can find and load the right file.

var _total := 0
var _failed := 0

func _ready() -> void:
    await get_tree().process_frame
    var items: Array = ItemDatabase.ITEMS
    _check("item_table_present", items.size() >= 38)

    for item in items:
        var item_id := str(item.get("id", ""))
        var expected := "icon_%s" % item_id
        _check("%s_icon_name" % item_id, ItemDatabase.get_icon(item_id) == expected)
        var path := "res://assets/ui/icon/%s.png" % expected
        _check("%s_icon_exists" % item_id, ResourceLoader.exists(path))
        var texture := load(path) as Texture2D
        _check("%s_icon_loads" % item_id, texture != null)
        if texture != null:
            _check("%s_icon_within_256" % item_id,
                maxi(texture.get_width(), texture.get_height()) <= 256)
            _check("%s_icon_nonempty" % item_id,
                mini(texture.get_width(), texture.get_height()) >= 32)
        _check("shop_picks_%s" % item_id, _panel_icon(ShopPanel, item) == expected)
        _check("inventory_picks_%s" % item_id, _panel_icon(InventoryPanel, item) == expected)
        _check("result_picks_%s" % item_id, _panel_icon(ResultPanel, item) == expected)

    _check("unknown_id_falls_back", ItemDatabase.get_icon("ZZ9") == "")
    _check("empty_id_falls_back", ItemDatabase.get_icon("") == "")

    print("RESULT total=%d failed=%d" % [_total, _failed])
    get_tree().quit(1 if _failed > 0 else 0)

func _panel_icon(script: GDScript, item: Dictionary) -> String:
    var instance: Object = script.new()
    var value := ""
    if instance.has_method("_icon_for"):
        value = str(instance.call("_icon_for", item))
    instance.free()
    return value

func _check(label: String, ok: bool) -> void:
    _total += 1
    if not ok:
        _failed += 1
        print("FAIL %s" % label)
