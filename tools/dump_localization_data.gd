extends SceneTree
func _init():
    var LevelDatabase = load("res://game/scripts/campaign/level_database.gd")
    var ItemDatabase = load("res://game/scripts/item_database.gd")
    var CharacterDatabase = load("res://game/scripts/characters/character_database.gd")
    var BossDatabase = load("res://game/scripts/campaign/boss_database.gd")
    var out := {}
    var levels := {}
    for chapter_id in LevelDatabase.LEVELS.keys():
        var chapter: Dictionary = LevelDatabase.LEVELS[chapter_id]
        for layer in chapter["layers"]:
            for lvl in layer:
                levels[lvl["id"]] = {"name": lvl.get("name", ""), "type": lvl.get("type", ""), "objective": lvl.get("objective", "")}
    out["levels"] = levels
    var items := []
    for it in ItemDatabase.ITEMS:
        items.append({"id": it["id"], "name": it["name"], "keyword": it.get("keyword", ""), "rarity": it.get("rarity", ""), "element": it.get("element", ""), "description": it.get("description", ""), "flavor": it.get("flavor", ""), "type": it.get("type", "")})
    out["items"] = items
    var chars := {}
    for cid in CharacterDatabase.CHARACTERS.keys():
        var c: Dictionary = CharacterDatabase.CHARACTERS[cid]
        chars[cid] = {"name": c["name"], "role": c["role"], "passive": c["passive"], "actives": c["actives"], "variant": c["variant"]}
    out["characters"] = chars
    var bosses := {}
    for bid in BossDatabase.BOSSES.keys():
        var b: Dictionary = BossDatabase.BOSSES[bid]
        bosses[bid] = {"name": b["name"], "title": b.get("title", ""), "desc": b.get("desc", "")}
    out["bosses"] = bosses
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/verify"))
    var f = FileAccess.open("res://build/verify/loc_dump.json", FileAccess.WRITE)
    f.store_string(JSON.stringify(out, "  "))
    f.close()
    print("DUMPED levels=", levels.size(), " items=", items.size(), " chars=", chars.size(), " bosses=", bosses.size())
    quit()
