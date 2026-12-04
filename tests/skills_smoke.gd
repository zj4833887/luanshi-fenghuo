extends Node

const CharacterDatabase := preload("res://game/scripts/characters/character_database.gd")
const SkillEffects := preload("res://game/scripts/characters/skills/skill_effects.gd")
const GuanyuSkills := preload("res://game/scripts/characters/skills/guanyu_skills.gd")
const ZhaoyunSkills := preload("res://game/scripts/characters/skills/zhaoyun_skills.gd")
const ZhangfeiSkills := preload("res://game/scripts/characters/skills/zhangfei_skills.gd")
const HuangzhongSkills := preload("res://game/scripts/characters/skills/huangzhong_skills.gd")
const ZhugeliangSkills := preload("res://game/scripts/characters/skills/zhugeliang_skills.gd")
const HuaxiongSkills := preload("res://game/scripts/characters/skills/huaxiong_skills.gd")
const PLAYER := preload("res://game/scenes/characters/player.tscn")
const ENEMY := preload("res://game/scenes/enemies/enemy.tscn")

const SKILL_SCRIPTS := {
    "guanyu": GuanyuSkills,
    "zhaoyun": ZhaoyunSkills,
    "zhangfei": ZhangfeiSkills,
    "huangzhong": HuangzhongSkills,
    "zhugeliang": ZhugeliangSkills,
    "huaxiong": HuaxiongSkills,
}

var checks: Array[String] = []

func _ready() -> void:
    await get_tree().process_frame
    var parent := get_parent()
    if parent != get_tree().root:
        parent.remove_child(self)
        get_tree().root.add_child(self)
    BattleAuthority.setup_host()

    var passive_keys: Array[String] = []
    for character_id in CharacterDatabase.CHARACTERS:
        var character: Dictionary = CharacterDatabase.get_character(character_id)
        var passive: Dictionary = character.get("passive", {})
        var actives: Array = character.get("actives", [])
        var variant: Dictionary = character.get("variant", {})
        _check("%s_legacy_fields" % character_id, character.has("skill_name") and character.has("health") and character.has("rage"))
        _check("%s_passive" % character_id, passive.has("name") and passive.has("desc") and passive.has("effect_key") and passive.has("value"))
        _check("%s_actives_four" % character_id, actives.size() == 4)
        var slots_ok := true
        var fields_ok := true
        for index in actives.size():
            var active: Dictionary = actives[index]
            if int(active.get("slot", 0)) != index + 1:
                slots_ok = false
            for field in ["name", "desc", "cooldown", "damage_ratio", "range", "effect"]:
                if not active.has(field):
                    fields_ok = false
        _check("%s_slots" % character_id, slots_ok)
        _check("%s_active_fields" % character_id, fields_ok)
        _check("%s_variant" % character_id, variant.has("name") and variant.has("desc") and variant.has("effect_key") and variant.has("value"))
        passive_keys.append(str(passive.get("effect_key", "")))

    var unique_passives := {}
    for key in passive_keys:
        unique_passives[key] = true
    _check("passives_distinct", unique_passives.size() == 6)

    for character_id in SKILL_SCRIPTS:
        await _test_character(str(character_id))

    _finish()

func _test_character(character_id: String) -> void:
    var player := PLAYER.instantiate()
    get_tree().root.add_child(player)
    var character: Dictionary = CharacterDatabase.get_character(character_id)
    player.apply_character_data(character)
    player.setup_network_owner(40 + CharacterDatabase.CHARACTERS.keys().find(character_id), false)
    player.global_position = Vector2.ZERO
    await get_tree().physics_frame

    var enemy := ENEMY.instantiate()
    get_tree().root.add_child(enemy)
    enemy.global_position = Vector2(60.0, 0.0)
    enemy.maximum_health = 100000
    enemy.current_health = enemy.maximum_health
    await get_tree().physics_frame

    var script: Script = SKILL_SCRIPTS[character_id]
    var before: int = int(enemy.current_health)
    var cast_ok: bool = bool(script.cast(player, 1))
    await get_tree().process_frame
    _check("%s_slot1_cast" % character_id, cast_ok and int(enemy.current_health) < before)

    var shield_before: int = int(player.shield_points)
    if character_id == "zhangfei":
        _check("%s_slot3_cast" % character_id, bool(script.cast(player, 3)) and int(player.shield_points) > shield_before)
    if character_id == "guanyu":
        var health_before: int = int(player.current_health)
        player.current_health = maxi(health_before - 200, 1)
        _check("%s_slot4_heal" % character_id, bool(script.cast(player, 4)) and int(player.current_health) > health_before - 200)

    _check("%s_slot_bounds" % character_id, not bool(script.cast(player, 0)) and not bool(script.cast(player, 5)))
    player.queue_free()
    enemy.queue_free()
    await get_tree().process_frame

func _check(label: String, ok: bool) -> void:
    checks.append("%s:%s" % [label, "PASS" if ok else "FAIL"])
    print("%s %s" % ["PASS" if ok else "FAIL", label])

func _finish() -> void:
    var summary := " ".join(checks)
    print("RESULT total=%d %s" % [checks.size(), summary])
    get_tree().quit(0 if not "FAIL" in summary else 1)
