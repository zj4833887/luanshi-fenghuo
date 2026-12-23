extends Node

## 局外成长：魂火结算、升级消耗、倍率换算、存档往返。

var _pass := 0
var _fail := 0
var _lines: Array[String] = []


func _check(name: String, condition: bool, detail: String = "") -> void:
	if condition:
		_pass += 1
	else:
		_fail += 1
		_lines.append("FAIL %s %s" % [name, detail])


func _ready() -> void:
	await get_tree().process_frame
	var meta: Node = MetaProgression
	_check("autoload_present", meta != null)
	if meta == null:
		_report()
		return

	_check("six_talents", meta.TALENTS.size() == 6, str(meta.TALENTS.size()))
	for talent_id in meta.TALENTS.keys():
		var info: Dictionary = meta.TALENTS[talent_id]
		_check("talent_fields_%s" % talent_id,
			info.has("name") and info.has("desc") and info.has("effect")
			and int(info.get("max_level", 0)) > 0 and int(info.get("base_cost", 0)) > 0)

	var saved_soul: int = meta.soul
	var saved_levels: Dictionary = meta.levels.duplicate(true)
	var saved_runs: int = meta.total_runs
	var saved_life: int = meta.lifetime_soul

	meta.reset_for_test()
	_check("reset_clears_soul", meta.soul == 0)
	_check("reset_clears_levels", meta.total_levels() == 0)

	var earned: int = meta.settle_run(100, 1, 1)
	_check("settle_formula", earned == 100 * 1 + 60 + 25, str(earned))
	_check("settle_adds_soul", meta.soul == earned, str(meta.soul))
	_check("settle_counts_run", meta.total_runs == 1)
	_check("settle_counts_lifetime", meta.lifetime_soul == earned)

	var defeat_earned: int = meta.settle_run(30, 0, 0)
	_check("defeat_still_earns", defeat_earned == 30, str(defeat_earned))
	_check("defeat_adds_soul", meta.soul == earned + 30)

	# 升级：价格递增、扣费、等级上限
	var vigor_cost: int = meta.get_upgrade_cost("vigor")
	_check("vigor_cost_positive", vigor_cost == 30, str(vigor_cost))
	var before: int = meta.soul
	_check("can_upgrade_with_soul", meta.can_upgrade("vigor"))
	_check("upgrade_succeeds", meta.upgrade("vigor"))
	_check("upgrade_deducts", meta.soul == before - vigor_cost, str(meta.soul))
	_check("upgrade_raises_level", meta.get_level("vigor") == 1)
	var next_cost: int = meta.get_upgrade_cost("vigor")
	_check("cost_scales_up", next_cost > vigor_cost, "%d -> %d" % [vigor_cost, next_cost])

	# 拉满一个天赋，确认封顶
	meta.soul = 999999
	for i in 20:
		meta.upgrade("vigor")
	_check("level_caps", meta.get_level("vigor") == meta.get_max_level("vigor"),
		str(meta.get_level("vigor")))
	_check("maxed_cost_is_minus_one", meta.get_upgrade_cost("vigor") == -1)
	_check("maxed_cannot_upgrade", not meta.can_upgrade("vigor"))

	# 倍率
	meta.reset_for_test()
	meta.soul = 100000
	meta.upgrade("might")
	meta.upgrade("might")
	var modifiers: Dictionary = meta.get_run_modifiers()
	_check("might_multiplier", is_equal_approx(float(modifiers.get("attack_pct", 0.0)), 1.06),
		str(modifiers.get("attack_pct")))
	_check("untouched_multiplier_is_one", is_equal_approx(float(modifiers.get("gold_pct", 0.0)), 1.0))
	meta.upgrade("focus")
	_check("cooldown_reduces", float(meta.get_run_modifiers().get("cooldown_pct", 1.0)) < 1.0)

	# 存档往返
	meta.save_meta()
	meta.levels.clear()
	meta.soul = 0
	meta.load_meta()
	_check("save_roundtrip_soul", meta.soul > 0, str(meta.soul))
	_check("save_roundtrip_level", meta.get_level("might") == 2, str(meta.get_level("might")))

	# 还原用户真实存档
	meta.soul = saved_soul
	meta.levels = saved_levels
	meta.total_runs = saved_runs
	meta.lifetime_soul = saved_life
	meta.save_meta()

	_report()


func _report() -> void:
	for line in _lines:
		print(line)
	print("RESULT meta_progression a:%d b:%d" % [_pass, _fail])
	print("RESULT total=%d failed=%d" % [_pass + _fail, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
