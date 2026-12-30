extends "res://tests/test_case.gd"

const Arena := preload("res://scripts/arena.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const SkillTreeScreen := preload("res://scripts/skill_tree_screen.gd")


func _arena(levels: Dictionary) -> Arena:
	var skills := SkillTree.new()
	skills.levels = levels
	var arena := Arena.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	return arena


## Taps dash once while moving right, then lets the roll finish.
func _roll(arena: Arena) -> void:
	arena.step(0.01, Vector2.RIGHT, false, true)
	for i in 20:
		arena.step(0.01, Vector2.ZERO, false)


func test_branch_unlocks_after_dash_in_order() -> void:
	var skills := SkillTree.new()
	skills.essence = 100000
	check(not skills.buy("dash_cooldown"), "needs dash")
	skills.levels = {"speed": 1, "dash": 1}
	check(not skills.buy("dash_charges"), "needs recharge first")
	check(skills.buy("dash_cooldown"), "recharge")
	check(not skills.buy("dash_damage"), "needs charges first")
	check(skills.buy("dash_charges"), "charges")
	check(skills.buy("dash_damage"), "damage")


func test_faster_recharge() -> void:
	var arena := _arena({"dash": 1, "dash_cooldown": 3})
	_roll(arena)
	check_eq(arena.dash_charges, 0, "used")
	arena.step(0.9, Vector2.ZERO, false)
	check_eq(arena.dash_charges, 1, "back after about a second")
	arena.free()


func test_cooldown_starts_at_three_seconds_and_drops_30_percent_a_level() -> void:
	var skills := SkillTree.new()
	for expected: float in [3.0, 2.1, 1.47, 1.029]:
		check(is_equal_approx(skills.stats().dash_cooldown, expected), "%.3f s" % expected)
		skills.levels["dash_cooldown"] = skills.level("dash_cooldown") + 1


func test_charges_accumulate_and_return_one_at_a_time() -> void:
	var arena := _arena({"dash": 1, "dash_charges": 2})
	for i in 3:
		_roll(arena)
	check_eq(arena.dash_charges, 0, "three rolls in a row")
	arena.step(2.5, Vector2.ZERO, false)
	check_eq(arena.dash_charges, 1, "one back")
	arena.step(3.0, Vector2.ZERO, false)
	arena.step(3.0, Vector2.ZERO, false)
	arena.step(3.0, Vector2.ZERO, false)
	check_eq(arena.dash_charges, 3, "full, no more")
	arena.free()


func test_held_key_rolls_only_once() -> void:
	var arena := _arena({"dash": 1, "dash_charges": 2})
	for i in 40:
		arena.step(0.01, Vector2.RIGHT, false, true)
	check_eq(arena.dash_charges, 2, "one charge spent")
	arena.free()


func test_rolling_into_the_boss_hurts_it_once() -> void:
	var arena := _arena({"dash": 1, "dash_damage": 2})
	arena.player_position = arena.boss_position + Vector2(-70, 0)
	_roll(arena)
	check_eq(arena.damage_dealt, 16, "one hit")
	check_eq(arena.boss_health.points, Arena.BOSS_HEALTH - 16, "boss hurt")
	arena.free()


func test_rolling_is_harmless_without_the_upgrade() -> void:
	var arena := _arena({"dash": 1})
	arena.player_position = arena.boss_position + Vector2(-70, 0)
	_roll(arena)
	check_eq(arena.damage_dealt, 0, "no damage")
	arena.free()


func test_every_skill_has_its_own_place_on_screen() -> void:
	for core: String in SkillTree.CORES:
		var skills := SkillTree.new()
		skills.choose_core(core)
		var taken: Array = []
		for id: String in SkillTree.SKILLS:
			if not skills.is_available(id):
				continue
			var cell: Variant = SkillTreeScreen.LAYOUT.get(id)
			check(cell != null and cell not in taken, id)
			taken.append(cell)


func test_damage_upgrades_in_every_branch_add_up() -> void:
	var skills := SkillTree.new()
	for id: String in ["momentum", "knots"]:
		skills.levels = {id: 3}
		check_eq(skills.stats().damage, 30, id)
	skills.levels = {"blade": 1, "momentum": 1, "knots": 1, "heavy": 3, "gilded": 2}
	check_eq(skills.stats().damage, 72, "each a fixed amount, none multiplying")
