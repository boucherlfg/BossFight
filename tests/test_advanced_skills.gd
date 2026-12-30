extends "res://tests/test_case.gd"

const Arena := preload("res://scripts/arena.gd")
const BossBrain := preload("res://scripts/boss_brain.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")


## An arena with these levels, the player next to a boss that does not act.
func _arena(levels: Dictionary) -> Arena:
	var skills := SkillTree.new()
	skills.levels = levels
	var arena := Arena.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.boss_brain.time_left = 1000.0
	arena.boss_position = Vector2(500, 290)
	arena.player_position = Vector2(440, 290)
	return arena


## Hits once, ignoring the cooldown, and returns the damage done.
func _hit(arena: Arena) -> int:
	var before := arena.damage_dealt
	arena.attack_cooldown = 0.0
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	arena.step(0.01, Vector2.ZERO, true)
	return arena.damage_dealt - before


func test_second_wind_makes_the_player_untouchable_after_a_hit() -> void:
	var bare := _arena({})
	bare.hurt_player(10)
	bare.hurt_player(10)
	check_eq(bare.player_health.points, bare.player_health.max_points - 20, "hit twice without it")
	bare.free()
	var arena := _arena({"grace": 2})
	arena.hurt_player(10)
	arena.hurt_player(10)
	check_eq(arena.player_health.points, arena.player_health.max_points - 10, "only once")
	check_eq(arena.player_effects()[0].icon, "safe", "shown")
	for i in 7:
		arena.step(0.1, Vector2.ZERO, false)
	check(arena.player_effects().is_empty(), "wears off after 0.6s")
	arena.hurt_player(10)
	check_eq(arena.player_health.points, arena.player_health.max_points - 20, "open again")
	arena.free()


func test_every_new_node_hangs_on_the_tree_and_can_be_bought() -> void:
	var skills := SkillTree.new()
	skills.essence = 10000000
	skills.choose_core("ember")
	# Keeps buying until nothing more can be: an unreachable node would remain.
	var bought := true
	while bought:
		bought = false
		for id: String in SkillTree.SKILLS:
			if skills.buy(id):
				bought = true
	for id: String in SkillTree.SKILLS:
		# The other powers show too, but one core buys only one.
		if skills.is_available(id) and not (SkillTree.CORES.has(id) and id != "ember"):
			check(skills.is_maxed(id), id)


func test_criticals_multiply_damage() -> void:
	var lucky := SkillTree.new()
	lucky.levels = {"crit_chance": 3}
	check(is_equal_approx(lucky.stats().crit_chance, 0.15), "5% a level")
	var arena := _arena({"crit_chance": 1, "crit_power": 2})
	arena.stats.crit_chance = 1.0
	check_eq(arena.stats.crit_multiplier, 3.0, "two levels of +0.5")
	check_eq(_hit(arena), 18, "6 x 3")
	arena.stats.crit_chance = 0.0
	check_eq(_hit(arena), 6, "no critical")
	arena.free()


func test_combo_grows_to_its_cap_then_resets() -> void:
	var arena := _arena({"combo_power": 3})
	var hits: Array = []
	for i in 6:
		hits.append(_hit(arena))
	check_eq(hits, [6, 7, 7, 8, 8, 8], "+12% per hit, capped at 3")
	arena.step(1.6, Vector2.ZERO, false)
	check_eq(arena.combo, 0, "reset")
	arena.free()


func test_combo_upgrades_raise_cap_and_window() -> void:
	var stats := SkillTree.new()
	stats.levels = {"combo_max": 3, "combo_time": 3}
	check_eq(stats.stats().combo_max, 12, "cap")
	check_eq(stats.stats().combo_window, 3.0, "window")


func test_last_stand_needs_low_health() -> void:
	var arena := _arena({"stand_health": 5, "stand_damage": 3, "stand_resist": 3})
	check_eq(_hit(arena), 6, "healthy")
	arena.player_health.points = 35
	check_eq(_hit(arena), 12, "double damage")
	arena.hurt_player(20)
	check_eq(arena.player_health.points, 26, "55% resisted")
	arena.free()


func test_bandage_heals_every_so_many_hits() -> void:
	var arena := _arena({"bandage_hits": 3, "bandage_heal": 1})
	arena.player_health.points = 10
	for i in 7:
		_hit(arena)
	check_eq(arena.player_health.points, 10, "not yet")
	_hit(arena)
	check_eq(arena.player_health.points, 16, "healed on the eighth")
	arena.free()


func test_sacred_ward_blocks_a_share() -> void:
	var arena := _arena({"ward_block": 1})
	arena.stats.ward_chance = 1.0
	arena.hurt_player(40)
	check_eq(arena.player_health.points, 50, "half blocked")
	arena.stats.ward_block = 1.0
	arena.hurt_player(40)
	check_eq(arena.player_health.points, 50, "all blocked")
	arena.free()


func test_hourglass_delays_the_rage() -> void:
	var arena := _arena({"hourglass": 1})
	arena.elapsed = Arena.RAGE_TIME + 5.0
	arena.step(0.01, Vector2.ZERO, false)
	check(not arena.is_over(), "still fighting")
	arena.elapsed = Arena.RAGE_TIME + 10.0
	arena.step(1.0, Vector2.ZERO, false)
	check(arena.player_health.points < arena.player_health.max_points, "then rage")
	arena.free()


func test_weak_point_opens_after_an_attack() -> void:
	var arena := _arena({"weak_damage": 2})
	check_eq(_hit(arena), 6, "closed")
	arena.boss_brain.state = BossBrain.State.WINDUP
	arena.boss_brain.attack = BossBrain.Attack.SLAM
	arena.boss_brain.time_left = 0.001
	arena.safe_time = 1.0
	arena.step(0.01, Vector2.ZERO, false)
	arena.boss_brain.time_left = 1000.0
	check_eq(_hit(arena), 9, "+50%")
	arena.step(1.0, Vector2.ZERO, false)
	check_eq(_hit(arena), 6, "closed again")
	arena.free()


## A slam that lands this long after a roll out of it.
func _roll_out_of_slam(arena: Arena, delay: float) -> void:
	arena.boss_brain.state = BossBrain.State.WINDUP
	arena.boss_brain.attack = BossBrain.Attack.SLAM
	arena.boss_brain.origin = arena.boss_position
	arena.boss_brain.time_left = delay
	arena.player_position = arena.boss_position + Vector2(-100, 0)
	arena.step(0.01, Vector2.LEFT, false, true)
	while arena.boss_brain.state == BossBrain.State.WINDUP:
		arena.step(0.01, Vector2.LEFT, false)


func test_perfect_roll_leaves_an_impact_and_refunds_the_roll() -> void:
	var arena := _arena({"dash": 1, "perfect_damage": 2})
	_roll_out_of_slam(arena, 0.15)
	check_eq(arena.dash_charges, 1, "charge back")
	for i in 30:
		arena.step(0.01, Vector2.ZERO, false)
	check_eq(arena.damage_dealt, 120, "impact")
	check_eq(_hit(arena), 6, "the next hit is no stronger")
	arena.free()


func test_rolling_too_early_is_not_perfect() -> void:
	var arena := _arena({"dash": 1, "perfect_damage": 1})
	_roll_out_of_slam(arena, 0.6)
	check(arena.impact.is_empty(), "too early")
	check_eq(arena.dash_charges, 0, "no refund")
	arena.free()


func test_criticals_earn_bonus_relics() -> void:
	var arena := _arena({"crit_chance": 1, "crit_relics": 2})
	arena.stats.crit_chance = 1.0
	for i in 3:
		_hit(arena)
	check_eq(arena.bonus_relics, 18, "six per critical")
	arena.free()


func test_each_combo_earns_one_more_relic() -> void:
	var arena := _arena({"combo_power": 1, "combo_max": 1, "combo_relics": 1})
	var earned: Array = []
	for i in 8:
		var before := arena.bonus_relics
		_hit(arena)
		earned.append(arena.bonus_relics - before)
	check_eq(earned, [1, 2, 3, 4, 5, 6, 6, 6], "grows up to the max combo of 6")
	arena.free()


func test_the_cash_upgrades_pay_a_fixed_sum_per_hit() -> void:
	var skills := SkillTree.new()
	skills.levels = {"greed": 2, "appraiser": 2}
	check_eq(skills.stats().hit_relics, 16, "3 a level and 5 a level")
	var arena := Arena.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.bonus_relics, 16, "one hit")
	arena.attack_cooldown = 0.0
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.bonus_relics, 32, "and another")
	arena.free()
	check_eq(skills.reward(100, 32), 132, "no percentage on top")


func test_both_hourglasses_stack_up_to_125_extra_seconds() -> void:
	var arena := _arena({})
	check_eq(arena.rage_limit, 60.0, "a minute to begin with")
	arena.free()
	var longest := _arena({"hourglass": 5, "sandglass": 5})
	check_eq(longest.rage_limit, 185.0, "fully upgraded")
	longest.free()


func test_the_dodge_window_shows_only_when_a_dash_would_be_perfect() -> void:
	var arena := _arena({"dash": 1, "perfect_damage": 1})
	arena.boss_brain.state = BossBrain.State.WINDUP
	arena.boss_brain.attack = BossBrain.Attack.SLAM
	arena.boss_brain.origin = arena.boss_position
	arena.boss_brain.time_left = 0.6
	check(not arena.is_dodge_window(), "too early")
	arena.boss_brain.time_left = 0.15
	check(arena.is_dodge_window(), "now")
	arena.player_position = Vector2(60, 100)
	check(not arena.is_dodge_window(), "nothing coming here")
	arena.player_position = Vector2(440, 290)
	arena.dash_charges = 0
	check(not arena.is_dodge_window(), "no dash to make")
	arena.free()
	var plain := _arena({"dash": 1})
	plain.boss_brain.state = BossBrain.State.WINDUP
	plain.boss_brain.attack = BossBrain.Attack.SLAM
	plain.boss_brain.origin = plain.boss_position
	plain.boss_brain.time_left = 0.1
	check(not plain.is_dodge_window(), "only with Perfect Dash")
	plain.free()
