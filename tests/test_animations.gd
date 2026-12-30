extends "res://tests/test_case.gd"

const Arena := preload("res://scripts/arena.gd")
const BossBrain := preload("res://scripts/boss_brain.gd")


func _arena() -> Arena:
	var arena := Arena.new()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	return arena


## Steps the fight until the boss lands this attack.
func _wait_for(arena: Arena, kind: String) -> bool:
	for i in 1000:
		arena.player_health.points = arena.player_health.max_points
		arena.step(0.02, Vector2.ZERO, false)
		if arena.effect_progress(kind) >= 0.0:
			return true
	return false


func test_attacking_cracks_the_whip_then_it_ends() -> void:
	var arena := _arena()
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.effect_progress("whip"), 0.0, "whip starts")
	arena.step(Arena.EFFECT_TIME.whip + 0.01, Vector2.ZERO, false)
	check_eq(arena.effect_progress("whip"), -1.0, "whip gone")
	arena.free()


func test_every_boss_attack_is_animated() -> void:
	for kind: String in ["slam", "charge", "boulder"]:
		var arena := _arena()
		check(_wait_for(arena, kind), kind)
		arena.free()


func test_boss_is_seen_rushing_during_a_charge() -> void:
	var arena := _arena()
	var start := arena.boss_position
	_wait_for(arena, "charge")
	check(arena.boss_visual_position().distance_to(arena.boss_position) > 100, "still on its way")
	check(arena.boss_visual_position().distance_to(start) < 100, "leaves from where it was")
	arena.step(Arena.EFFECT_TIME.charge + 0.01, Vector2.ZERO, false)
	check_eq(arena.boss_visual_position(), arena.boss_position, "arrived")
	arena.free()


func test_final_animations_finish_after_the_fight() -> void:
	var arena := _arena()
	arena.hurt_player(9999)
	check_eq(arena.effect_progress("hurt"), 0.0, "flinch")
	arena.step(1.0, Vector2.ZERO, false)
	check(arena.effects.is_empty(), "played out")
	arena.free()


func test_the_player_falls_on_death() -> void:
	var arena := _arena()
	check_eq(arena.fall_progress(), -1.0, "standing")
	arena.give_up()
	check_eq(arena.fall_progress(), 0.0, "buckling")
	arena.step(0.25, Vector2.ZERO, false)
	check(absf(arena.fall_progress() - 0.5) < 0.01, "falling")
	arena.step(2.0, Vector2.ZERO, false)
	check_eq(arena.fall_progress(), 1.0, "stays down")
	arena.free()


func test_critical_hits_have_their_own_effect() -> void:
	var arena := _arena()
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	arena.stats.crit_chance = 0.0
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.effect_progress("crit"), -1.0, "plain hit")
	arena.stats.crit_chance = 1.0
	arena.attack_cooldown = 0.0
	arena.step(0.01, Vector2.ZERO, true)
	check(arena.effect_progress("crit") >= 0.0, "critical")
	check_eq(arena.crits, 1, "counted")
	arena.free()


func test_the_players_effects_sit_right_of_the_cooldowns() -> void:
	var arena := _arena()
	var at := arena.player_effects_at()
	var last := Arena.ABILITIES_AT.x + arena.touch.abilities().size() * 48.0
	check(at.x >= last and at.x < 480.0, "on screen, past the icons")
	check_eq(at.y, Arena.ABILITIES_AT.y, "in the same row")
	arena.free()


func test_damage_numbers_float_over_the_boss() -> void:
	var arena := _arena()
	arena.stats.crit_chance = 0.0
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.numbers.size(), 1, "shown")
	check_eq(arena.numbers[0].amount, arena.damage_dealt, "what was dealt")
	check(not arena.numbers[0].crit, "plain")
	arena.stats.crit_chance = 1.0
	arena.attack_cooldown = 0.0
	arena.step(0.01, Vector2.ZERO, true)
	check(arena.numbers[-1].crit, "critical marked")
	for i in 20:
		arena.step(0.05, Vector2.ZERO, false)
	check(arena.numbers.is_empty(), "they fade")
	arena.free()


func test_the_golems_charge_carries_the_player_along() -> void:
	var arena := _arena()
	arena.boss_position = Vector2(200, 270)
	arena.player_position = Vector2(450, 290)
	arena.boss_brain.attack = BossBrain.Attack.CHARGE
	arena.boss_brain.state = BossBrain.State.WINDUP
	arena.boss_brain.origin = arena.boss_position
	arena.boss_brain.target = Vector2(650, 270)
	arena.boss_brain.time_left = 0.01
	arena.step(0.02, Vector2.ZERO, false)
	var hurt: int = arena.player_health.points
	check(hurt < arena.player_health.max_points, "damaged")
	for i in 6:
		arena.step(0.05, Vector2.ZERO, false)
	check(arena.player_position.x > 550.0, "carried the way the charge went")
	check(absf(arena.player_position.y - 290.0) < 5.0, "not sideways")
	arena.free()


func test_effects_on_the_boss_are_listed() -> void:
	var arena := _arena()
	check(arena.boss_effects().is_empty(), "nothing yet")
	arena.stats.combo_step = 0.04
	arena.stats.weak_time = 2.0
	arena.combo = 3
	arena.combo_left = arena.stats.combo_window
	arena.weak_left = 1.0
	arena.stats.weak_stacks = 5
	var list := arena.boss_effects()
	check_eq(list.map(func(e: Dictionary) -> String: return e.icon), ["weak"], "vulnerable")
	check_eq(list[0].count, 5, "stacks")
	check_eq(list[0].fraction, 0.5, "time left")
	var own := arena.player_effects()
	check_eq(own[0].icon, "combo", "the combo is the player's")
	check_eq(own[0].count, 3, "combo number")
	arena.free()


func test_the_players_effects_are_listed() -> void:
	var arena := _arena()
	check(arena.player_effects().is_empty(), "nothing yet")
	arena.boosted = true
	arena.stats.stand_health = 0.5
	arena.player_health.points = 10
	check_eq(arena.player_effects().map(func(e: Dictionary) -> String: return e.icon),
		["stand", "perfect"], "both")
	arena.boss_health.points = arena.boss_health.max_points / 2
	check_eq(arena.boss_effects()[-1].icon, "fury", "the boss is furious")
	arena.free()
