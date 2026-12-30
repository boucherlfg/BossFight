extends "res://tests/test_case.gd"

const Arena := preload("res://scripts/arena.gd")
const ForestArena := preload("res://scripts/forest_arena.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const PowerArena := preload("res://scripts/power_arena.gd")


func _arena(levels: Dictionary) -> Arena:
	var skills := SkillTree.new()
	skills.levels = levels
	var arena := Arena.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.stats.crit_chance = 0.0
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	return arena


func _swing(arena: Arena) -> int:
	var before := arena.damage_dealt
	arena.attack_cooldown = 0.0
	arena.step(0.01, Vector2.ZERO, true)
	return arena.damage_dealt - before


## Lets time pass with the golem held still.
func _wait(arena: Arena, seconds: float) -> void:
	for i in ceili(seconds / 0.05):
		arena.boss_brain.time_left = 10.0
		arena.boss_position = Vector2(700, 290)
		arena.step(0.05, Vector2.ZERO, false)


func test_a_double_lash_strikes_again_as_often_as_upgraded() -> void:
	var arena := _arena({"double_chance": 5, "double_strikes": 2})
	arena.stats.double_chance = 1.0
	check_eq(_swing(arena), 6 * 4, "one blow and three more")
	arena.stats.double_chance = 0.0
	check_eq(_swing(arena), 6, "or just the one")
	arena.free()


func test_criticals_bleed_wound_and_heal() -> void:
	var arena := _arena({"bleed_damage": 2, "bleed_time": 1, "crit_vulnerable": 2, "blood_price": 2})
	arena.stats.crit_chance = 1.0
	arena.player_health.points = 30
	check_eq(_swing(arena), 12, "the blow itself is not raised by its own wound")
	check_eq(arena.player_health.points, 34, "healed")
	check_eq(arena.vulnerable_stacks(), 4, "wounded")
	var after := arena.damage_dealt
	_wait(arena, 6.5)
	# 8 stacks for 6 s, the first 3 s of it on an open wound.
	check(arena.damage_dealt - after > 46 and arena.damage_dealt - after < 62, "burned")
	check_eq(arena.vulnerable_stacks(), 0, "the wound closes")
	check_eq(arena.stacks, 0, "and the burning stops")
	arena.free()


func test_the_finisher_waits_for_the_boss_to_be_hurt_enough() -> void:
	for levels: Array in [[{"finisher_damage": 5}, 0.3, 6], [{"finisher_damage": 5}, 0.2, 12],
			[{"finisher_damage": 5, "finisher_threshold": 1}, 0.3, 12]]:
		var arena := _arena(levels[0])
		arena.boss_health.points = roundi(arena.boss_health.max_points * levels[1])
		check_eq(_swing(arena), levels[2], str(levels))
		arena.free()


func test_a_patient_strike_needs_a_pause() -> void:
	var arena := _arena({"patient": 2})
	check_eq(_swing(arena), 6, "too soon at the start")
	_wait(arena, 2.1)
	check(arena.player_effects().any(func(e: Dictionary) -> bool: return e.icon == "patient"),
		"shown when ready")
	check_eq(_swing(arena), 12, "after a pause")
	check_eq(_swing(arena), 6, "spent")
	arena.free()


func test_stone_skin_blocks_whole_blows_and_comes_back() -> void:
	var arena := _arena({"stone_recharge": 5, "stone_stacks": 1})
	check_eq(arena.shields, 2, "both in hand")
	for i in 2:
		arena.hurt_player(50)
		check_eq(arena.player_health.points, arena.player_health.max_points, "blocked")
		_wait(arena, 0.6)
	arena.hurt_player(10)
	check(arena.player_health.points < arena.player_health.max_points, "none left")
	_wait(arena, 8.0)
	check_eq(arena.shields, 1, "one back")
	_wait(arena, 8.0)
	check_eq(arena.shields, 2, "then the other")
	arena.free()


func test_a_grudge_follows_a_hurt() -> void:
	var arena := _arena({"grudge": 3, "vitality": 3, "blade": 2})
	arena.hurt_player(5)
	check_eq(_swing(arena), roundi(26 * 1.45), "angry")
	_wait(arena, 4.1)
	check_eq(_swing(arena), 26, "calm again")
	arena.free()


func test_sure_footing_shortens_a_shove() -> void:
	for levels: Array in [[{}, 100.0], [{"sure_footing": 2}, 50.0]]:
		var arena := _arena(levels[0])
		arena.player_position = Vector2(200, 290)
		arena.knock_back(Vector2(500, 0), 0.2)
		_wait(arena, 0.4)
		check(absf(arena.player_position.x - 200.0 - levels[1]) < 1.0, str(levels[1]))
		arena.free()


func test_tailwind_quickens_the_steps_after_a_dash() -> void:
	var arena := _arena({"speed": 1, "dash": 1, "tailwind": 3})
	arena.player_position = Vector2(100, 400)
	arena.step(0.05, Vector2.RIGHT, false, true)
	_wait(arena, 0.3)
	var x := arena.player_position.x
	arena.step(0.1, Vector2.RIGHT, false)
	check(absf(arena.player_position.x - x - arena.stats.speed * 1.6 * 0.1) < 0.5, "faster")
	_wait(arena, 1.6)
	x = arena.player_position.x
	arena.step(0.1, Vector2.RIGHT, false)
	check(absf(arena.player_position.x - x - arena.stats.speed * 0.1) < 0.5, "then not")
	arena.free()


func test_attunement_needs_a_power_and_quickens_them_all() -> void:
	var skills := SkillTree.new()
	skills.essence = 100000
	check(not skills.is_available("attunement"), "nothing to attune to")
	skills.guardian_beaten = true
	skills.choose_core("ember")
	check(skills.is_available("attunement"), "offered")
	check_eq(skills.cost("attunement"), 700, "priced as if further down")
	var plain := skills.stats()
	skills.levels["attunement"] = 5
	for key: String in ["burst_cooldown", "gust_cooldown", "spirit_cooldown"]:
		check(absf(skills.stats()[key] - plain[key] * 0.6) < 0.001, key + " two fifths sooner")


func test_criticals_pile_up_burn_stacks_without_limit() -> void:
	var arena := _arena({"bleed_damage": 1, "bleed_time": 2})
	arena.stats.crit_chance = 1.0
	_swing(arena)
	check_eq(arena.stacks, 4, "four a critical")
	check_eq(arena.boss_effects().filter(
		func(e: Dictionary) -> bool: return e.icon == "burn")[0].count, 4, "counted")
	for i in 4:
		_swing(arena)
	check_eq(arena.stacks, 20, "past Ember's limit")
	check_eq(arena.stack_time, 7.0, "two seconds longer")
	var before := arena.damage_dealt
	_wait(arena, 1.0)
	check_eq(arena.damage_dealt - before, 20, "1 a second a stack")
	_wait(arena, 7.0)
	check_eq(arena.stacks, 0, "burnt out")
	arena.free()


func test_embers_hits_leave_the_critical_stacks_standing() -> void:
	var skills := SkillTree.new()
	skills.choose_core("ember")
	var arena := PowerArena.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.boss_brain.time_left = 1000.0
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	arena.stacks = 12
	arena.stack_time = 3.0
	arena.step(0.01, Vector2.ZERO, true)
	check_eq([arena.ember_stacks, arena.stacks], [1, 13], "one of its own on top")
	check_eq(arena.stack_time, PowerArena.STACK_TIME, "kept alight")
	arena.free()


func test_the_explosion_takes_only_embers_stacks() -> void:
	var skills := SkillTree.new()
	skills.choose_core("ember")
	var arena := PowerArena.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.ember_stacks = 3
	arena.stacks = 15
	arena.stack_time = 6.0
	arena.use_power()
	check_eq(arena.damage_dealt, 3 * arena.stats.burst_damage, "three of Ember's")
	check_eq([arena.ember_stacks, arena.stacks], [0, 12], "the rest still burn")
	arena.cooldowns.clear()
	arena.use_power()
	check_eq(arena.damage_dealt, 3 * arena.stats.burst_damage, "nothing of Ember's to burst")
	arena.free()
