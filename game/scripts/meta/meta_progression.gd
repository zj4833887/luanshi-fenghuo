extends Node
## 局外成长（魂火天赋）。局内赚的魂火在每局结束后结算成永久加成，
## 让玩家有"再打一局"的长期理由——这是肉鸽的核心循环之一。
##
## 存档独立于 Progression，避免把"解锁进度"和"养成数值"混在一起。

const SAVE_PATH := "user://meta_progression.cfg"

## 天赋定义。cost 是升一级需要的魂火，max_level 是等级上限。
## per_level 是每一级提供的线性加成，effect 决定加成作用到哪一项属性。
const TALENTS := {
	"vigor": {
		"name": "体魄",
		"desc": "每级最大生命 +4%",
		"effect": "max_health_pct",
		"per_level": 0.04,
		"max_level": 10,
		"base_cost": 30,
	},
	"might": {
		"name": "武勇",
		"desc": "每级攻击伤害 +3%",
		"effect": "attack_pct",
		"per_level": 0.03,
		"max_level": 10,
		"base_cost": 35,
	},
	"swiftness": {
		"name": "疾行",
		"desc": "每级移动速度 +2%",
		"effect": "move_speed_pct",
		"per_level": 0.02,
		"max_level": 8,
		"base_cost": 25,
	},
	"focus": {
		"name": "凝神",
		"desc": "每级技能冷却 -2%",
		"effect": "cooldown_pct",
		"per_level": 0.02,
		"max_level": 8,
		"base_cost": 40,
	},
	"fortune": {
		"name": "财运",
		"desc": "每级局内金币获取 +5%",
		"effect": "gold_pct",
		"per_level": 0.05,
		"max_level": 6,
		"base_cost": 45,
	},
	"resolve": {
		"name": "坚毅",
		"desc": "每级怒气获取 +4%",
		"effect": "rage_pct",
		"per_level": 0.04,
		"max_level": 6,
		"base_cost": 50,
	},
}

## 单局魂火结算：基础 + 击杀 + 通关章节加成。
const SOUL_PER_KILL := 1
const SOUL_PER_CHAPTER_CLEAR := 60
const SOUL_PER_BOSS := 25

var soul: int = 0
var levels: Dictionary = {}
var lifetime_soul: int = 0
var total_runs: int = 0


func _ready() -> void:
	load_meta()


func load_meta() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	soul = maxi(0, int(config.get_value("meta", "soul", 0)))
	lifetime_soul = maxi(0, int(config.get_value("meta", "lifetime_soul", 0)))
	total_runs = maxi(0, int(config.get_value("meta", "total_runs", 0)))
	levels = config.get_value("meta", "levels", {})
	if not (levels is Dictionary):
		levels = {}


func save_meta() -> void:
	var config := ConfigFile.new()
	config.set_value("meta", "soul", soul)
	config.set_value("meta", "lifetime_soul", lifetime_soul)
	config.set_value("meta", "total_runs", total_runs)
	config.set_value("meta", "levels", levels)
	config.save(SAVE_PATH)


func get_level(talent_id: String) -> int:
	return int(levels.get(talent_id, 0))


func get_max_level(talent_id: String) -> int:
	var info: Dictionary = TALENTS.get(talent_id, {})
	return int(info.get("max_level", 0))


## 下一级价格随等级递增；满级返回 -1。
func get_upgrade_cost(talent_id: String) -> int:
	var info: Dictionary = TALENTS.get(talent_id, {})
	if info.is_empty():
		return -1
	var level := get_level(talent_id)
	if level >= int(info.get("max_level", 0)):
		return -1
	var base := int(info.get("base_cost", 30))
	return int(round(base * pow(1.35, level)))


func can_upgrade(talent_id: String) -> bool:
	var cost := get_upgrade_cost(talent_id)
	return cost > 0 and soul >= cost


func upgrade(talent_id: String) -> bool:
	if not can_upgrade(talent_id):
		return false
	soul -= get_upgrade_cost(talent_id)
	levels[talent_id] = get_level(talent_id) + 1
	save_meta()
	return true


func add_soul(amount: int) -> void:
	if amount <= 0:
		return
	soul += amount
	lifetime_soul += amount
	save_meta()


## 一局结束调用，把战绩折算成魂火，返回本局获得的魂火数。
func settle_run(kills: int, chapters_cleared: int, bosses_killed: int) -> int:
	var earned := kills * SOUL_PER_KILL \
		+ maxi(0, chapters_cleared) * SOUL_PER_CHAPTER_CLEAR \
		+ maxi(0, bosses_killed) * SOUL_PER_BOSS
	total_runs += 1
	add_soul(earned)
	save_meta()
	return earned


## 把当前天赋等级折算成一组倍率，供 Player 在开局时应用。
## 返回的 key 与 TALENTS 的 effect 一致，值都是"倍率"（1.0 表示无加成）。
func get_run_modifiers() -> Dictionary:
	var modifiers := {
		"max_health_pct": 1.0,
		"attack_pct": 1.0,
		"move_speed_pct": 1.0,
		"cooldown_pct": 1.0,
		"gold_pct": 1.0,
		"rage_pct": 1.0,
	}
	for talent_id in TALENTS.keys():
		var info: Dictionary = TALENTS[talent_id]
		var effect := str(info.get("effect", ""))
		if effect == "" or not modifiers.has(effect):
			continue
		var level := get_level(talent_id)
		if level <= 0:
			continue
		var bonus := float(info.get("per_level", 0.0)) * level
		if effect == "cooldown_pct":
			modifiers[effect] = maxf(0.4, 1.0 - bonus)
		else:
			modifiers[effect] = 1.0 + bonus
	return modifiers


## 总投入等级，用于 UI 展示与成就判断。
func total_levels() -> int:
	var total := 0
	for value in levels.values():
		total += int(value)
	return total


func summary() -> String:
	return "魂火 %d ｜ 已点天赋 %d 级 ｜ 轮回 %d 局" % [soul, total_levels(), total_runs]


## 测试用：清空所有养成数据（不影响局外解锁）。
func reset_for_test() -> void:
	soul = 0
	lifetime_soul = 0
	total_runs = 0
	levels.clear()
