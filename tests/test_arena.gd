extends "res://tests/test_case.gd"

const Arena := preload("res://scripts/arena.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")


func _arena(stats: Dictionary = SkillTree.new().stats()) -> Arena:
	var arena := Arena.new()
	arena.stats = stats
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	return arena


func _maxed_stats() -> Dictionary:
	var skills := SkillTree.new()
	for id: String in SkillTree.SKILLS:
		skills.levels[id] = SkillTree.SKILLS[id].max
	var stats := skills.stats()
	# Stone skin has tests of its own.
	stats.shields = 0
	# No chance of blocking, so that damage can be checked exactly.
	stats.ward_chance = 0.0
	return stats


## A player who never leaves the boss's side and cannot be hurt, except by rage.
func _fight_perfectly(arena: Arena) -> void:
	arena.safe_time = 1000.0
	while not arena.is_over():
		arena.player_position = arena.boss_position + Vector2(-60, 0)
		arena.step(1.0 / 60.0, Vector2.ZERO, true)


func test_boss_cannot_be_beaten_without_upgrades() -> void:
	var arena := _arena()
	_fight_perfectly(arena)
	check(not arena.boss_health.is_dead(), "boss survives")
	check(arena.player_health.is_dead(), "rage kills the player")
	check(arena.damage_dealt > 0, "but damage was dealt")
	arena.free()


func test_boss_can_be_beaten_fully_upgraded() -> void:
	var arena := _arena(_maxed_stats())
	_fight_perfectly(arena)
	check(arena.boss_health.is_dead(), "boss dies")
	check_eq(arena.damage_dealt, Arena.BOSS_HEALTH, "no overkill counted")
	arena.free()


func test_player_moves_and_stays_in_arena() -> void:
	var arena := _arena()
	arena.step(100.0, Vector2.LEFT, false)
	check_eq(arena.player_position.x, Arena.BOUNDS.position.x + Arena.PLAYER_RADIUS, "clamped")
	arena.free()


func test_attack_needs_range_and_cooldown() -> void:
	var arena := _arena()
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.damage_dealt, 0, "too far to hit")
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	arena.step(0.01, Vector2.ZERO, true)
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.damage_dealt, 6, "one hit per cooldown")
	arena.free()


func test_standing_still_is_punished() -> void:
	var arena := _arena()
	for i in 20:
		arena.step(0.1, Vector2.ZERO, false)
	check(arena.player_health.points < arena.player_health.max_points, "got hit")
	arena.free()


func test_armor_reduces_damage() -> void:
	var arena := _arena(_maxed_stats())
	arena.hurt_player(60)
	check_eq(arena.player_health.points, arena.player_health.max_points - 42, "30% less")
	arena.free()


func test_second_wind_saves_once() -> void:
	var arena := _arena(_maxed_stats())
	arena.hurt_player(9999)
	check_eq(arena.player_health.points, arena.player_health.max_points / 2, "revived at half")
	arena.safe_time = 0.0
	arena.hurt_player(9999)
	check(arena.is_over(), "dead the second time")
	arena.free()


func test_dash_needs_the_skill_and_dodges() -> void:
	var plain := _arena()
	plain.step(0.01, Vector2.RIGHT, false, true)
	check_eq(plain.dash_time, 0.0, "locked")
	plain.free()
	var arena := _arena(_maxed_stats())
	arena.step(0.01, Vector2.RIGHT, false, true)
	arena.hurt_player(50)
	check_eq(arena.player_health.points, arena.player_health.max_points, "invulnerable while dashing")
	arena.free()


func test_a_death_is_announced_once() -> void:
	var arena := _arena()
	var deaths: Array = []
	arena.player_died.connect(func() -> void: deaths.append(arena.damage_dealt))
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	arena.step(0.01, Vector2.ZERO, true)
	arena.give_up()
	arena.give_up()
	arena.step(0.1, Vector2.ZERO, true)
	check_eq(deaths, [6], "one announcement")
	arena.free()


func test_a_fight_only_ends_when_told_to() -> void:
	var arena := Arena.new()
	tree.root.add_child(arena)
	arena.set_process(false)
	var deaths: Array = []
	arena.boss_died.connect(func() -> void: deaths.append(true))
	arena.boss_health.damage(Arena.BOSS_HEALTH)
	check_eq(deaths.size(), 1, "announced")
	check(not arena.is_over(), "the arena does not decide")
	arena.end_fight(true)
	check(arena.is_over(), "ended from outside")
	arena.free()


func test_base_player_is_fragile_slow_and_weak() -> void:
	var stats := SkillTree.new().stats()
	check_eq(stats.health, 70, "health")
	check_eq(stats.speed, 180.0, "speed")
	check_eq(stats.damage, 6, "damage")
	check_eq(stats.cooldown, 0.8, "cooldown")


func test_attack_button_refills_during_the_cooldown() -> void:
	var arena := _arena()
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.touch.ready_fraction, 0.0, "empty after a hit")
	arena.step(0.4, Vector2.ZERO, false)
	check(absf(arena.touch.ready_fraction - 0.5) < 0.01, "half way")
	arena.step(0.5, Vector2.ZERO, false)
	check_eq(arena.touch.ready_fraction, 1.0, "ready")
	arena.free()


func test_the_guardians_warning_disappears_with_it() -> void:
	var arena := Arena.new()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	for i in 200:
		if arena.boss_brain.state == Arena.BossBrain.State.WINDUP:
			break
		arena.player_health.points = arena.player_health.max_points
		arena.step(0.05, Vector2.ZERO, false)
	check(arena.boss_brain.state == Arena.BossBrain.State.WINDUP, "about to strike")
	arena.boss_health.damage(Arena.BOSS_HEALTH)
	arena.step(0.05, Vector2.ZERO, false)
	check(arena.boss_brain.state != Arena.BossBrain.State.WINDUP, "no warning left")
	arena.free()


func test_the_rage_drains_health_faster_and_faster() -> void:
	var arena := _arena()
	arena.boss_brain.time_left = 1000.0
	arena.safe_time = 1000.0
	arena.elapsed = arena.rage_limit
	# Plenty of health, so that whole points show the pace.
	arena.player_health.max_points = 1000
	arena.player_health.points = 1000
	var lost: Array = []
	for second in 3:
		var before := arena.player_health.points
		for i in 60:
			arena.step(1.0 / 60.0, Vector2.ZERO, false)
		lost.append(before - arena.player_health.points)
	check(lost[0] > 0 and lost[0] <= 30, "slow at first, despite being untouchable")
	check(lost[1] > lost[0] and lost[2] > lost[1], "then faster")
	for i in 600:
		arena.step(1.0 / 60.0, Vector2.ZERO, false)
	check(arena.player_health.is_dead(), "and it kills within a quarter minute")
	arena.free()


func test_the_victor_is_solid_again() -> void:
	var arena := _arena()
	arena.safe_time = 1.0
	arena.dash_time = 0.1
	arena.boss_health.damage(arena.boss_health.points)
	check(arena.safe_time == 0.0 and arena.dash_time == 0.0, "not left see-through")
	arena.free()


func test_being_hurt_shakes_the_view_briefly() -> void:
	var arena := _arena()
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.position, Vector2.ZERO, "steady")
	arena.hurt_player(10)
	arena.step(0.02, Vector2.ZERO, false)
	check(arena.position != Vector2.ZERO, "shaken")
	check(arena.position.length() < 20.0, "only slightly")
	check((arena.transform * arena.touch.position).length() < 0.01, "the buttons hold still")
	for i in 10:
		arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.position, Vector2.ZERO, "settles")
	check_eq(arena.scale, Vector2.ONE, "at its own size")
	arena.free()


func test_the_vignette_closes_in_then_pulses_red_and_lifts_on_death() -> void:
	var arena := _arena()
	check_eq(arena.vignette_color().a, 0.0, "clear at the start")
	arena.elapsed = arena.rage_limit * 0.25
	var early := arena.vignette_color()
	arena.elapsed = arena.rage_limit * 0.75
	var later := arena.vignette_color()
	check(later.a > early.a and later.r == 0.0, "darker")
	arena.elapsed = arena.rage_limit - 1.0
	check(not arena.is_raging() and arena.vignette_color().r == 0.0, "no red before the end")
	arena.elapsed = arena.rage_limit
	arena.anim_time = 0.125
	var high := arena.vignette_color()
	arena.anim_time = 0.375
	var low := arena.vignette_color()
	check(high.r > low.r and high.a > low.a, "red and pulsing")
	check(high.a < 0.61, "without hiding the fight")
	arena.boss_health.damage(arena.boss_health.points)
	check_eq(arena.vignette_color().a, 0.0, "gone with the boss")
	arena.reset()
	arena.elapsed = arena.rage_limit
	arena.give_up()
	check_eq(arena.vignette_color().a, 0.0, "gone with the player")
	arena.free()


func test_the_countdown_is_a_plain_timer() -> void:
	var arena := _arena()
	check_eq(arena.timer_text(), "1:00", "full")
	arena.elapsed = 50.5
	check_eq(arena.timer_text(), "0:10", "rounded up")
	arena.elapsed = 500.0
	check_eq(arena.timer_text(), "0:00", "never below zero")
	arena.free()


func test_holding_attack_hits_only_once() -> void:
	var arena := _arena()
	arena.attack_pressed(false, false)
	check(arena.attack_pressed(true, false), "on key down")
	check(not arena.attack_pressed(true, false), "not while held")
	check(not arena.attack_pressed(false, false), "nor on release")
	check(arena.attack_pressed(true, false), "again on the next press")
	check(arena.attack_pressed(false, true), "a tap on the button counts")
	arena.reset()
	arena.free()
