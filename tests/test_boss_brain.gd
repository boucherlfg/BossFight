extends "res://tests/test_case.gd"

const BossBrain := preload("res://scripts/boss_brain.gd")

const BOSS := Vector2(500, 300)


func _finish_phase(brain: BossBrain, player: Vector2, enraged := false) -> BossBrain.Attack:
	return brain.step(brain.time_left * 2.0, BOSS, player, enraged)


## Runs whole cycles and lists the attacks that landed.
func _attacks(brain: BossBrain, count: int, player: Vector2, enraged := false) -> Array:
	var seen: Array = []
	for i in count:
		_finish_phase(brain, player, enraged)
		seen.append(_finish_phase(brain, player, enraged))
		_finish_phase(brain, player, enraged)
	return seen


func test_cycle_telegraphs_strikes_once_and_recovers() -> void:
	var brain := BossBrain.new()
	check_eq(_finish_phase(brain, Vector2.ZERO), BossBrain.Attack.NONE, "windup first")
	check_eq(brain.state, BossBrain.State.WINDUP, "winding up")
	check_eq(_finish_phase(brain, Vector2.ZERO), BossBrain.PATTERN[0], "strikes")
	check_eq(_finish_phase(brain, Vector2.ZERO), BossBrain.Attack.NONE, "no second strike")
	check_eq(brain.state, BossBrain.State.CHASE, "chases again")


func test_pattern_repeats_wherever_the_player_stands() -> void:
	var expected: Array = BossBrain.PATTERN + BossBrain.PATTERN
	for player: Vector2 in [BOSS + Vector2(-50, 0), BOSS + Vector2(-400, 0)]:
		check_eq(_attacks(BossBrain.new(), expected.size(), player), expected, "order")


func test_enraged_pattern_starts_from_the_beginning() -> void:
	var brain := BossBrain.new()
	_attacks(brain, 2, Vector2.ZERO)
	var expected: Array = []
	for attack in BossBrain.ENRAGED_PATTERN:
		for i in (3 if attack in BossBrain.CHAINED else 1):
			expected.append(attack)
	var seen: Array = []
	for i in expected.size():
		seen.append(_next_strike(brain, BOSS, Vector2.ZERO, true))
	check_eq(seen, expected, "order")


func test_charge_hits_its_line_only() -> void:
	var brain := BossBrain.new()
	_finish_phase(brain, BOSS + Vector2(-300, 0))
	check_eq(brain.attack, BossBrain.Attack.CHARGE, "opens with a charge")
	check(brain.hits(BOSS + Vector2(-400, 0), 14.0), "on the line")
	check(not brain.hits(BOSS + Vector2(-200, 100), 14.0), "beside the line")


func test_enraged_boss_is_faster() -> void:
	var brain := BossBrain.new()
	brain.step(BossBrain.CHASE_TIME / BossBrain.ENRAGED_HASTE + 0.01, BOSS, Vector2.ZERO, true)
	check_eq(brain.state, BossBrain.State.WINDUP, "winding up early")


## Steps until the next strike lands and returns it.
func _next_strike(brain: BossBrain, boss: Vector2, player: Vector2, enraged: bool) -> BossBrain.Attack:
	for i in 10:
		var landed := brain.step(brain.time_left * 2.0, boss, player, enraged)
		if landed != BossBrain.Attack.NONE:
			return landed
	return BossBrain.Attack.NONE


func test_three_meteors_fall_apart_from_each_other() -> void:
	var brain := BossBrain.new()
	brain.random.seed = 7
	var player := Vector2(300, 200)
	while brain.attack != BossBrain.Attack.METEOR:
		_finish_phase(brain, player)
	check_eq(brain.meteors.size(), 3, "three")
	check_eq(brain.meteors[0], player, "one on the player")
	for i in 3:
		check(brain.bounds.has_point(brain.meteors[i]), "inside the arena")
		check(brain.hits(brain.meteors[i], 14.0), "each one hurts")
		check(brain.meteors[i] != brain.meteors[(i + 1) % 3], "each somewhere else")
	check_eq(brain.repeats_left, 0, "once while calm")


func test_enraged_boss_dashes_three_times_aiming_each_one_anew() -> void:
	var brain := BossBrain.new()
	var from := BOSS
	for offset: Vector2 in [Vector2(-300, 0), Vector2(0, 300), Vector2(300, 0)]:
		var player := from + offset
		check_eq(_next_strike(brain, from, player, true), BossBrain.Attack.CHARGE, "a dash")
		check_eq(brain.origin, from, "from where it stands")
		check(brain.hits(player, 14.0), "at where the player is now")
		from = brain.target
	check_eq(_next_strike(brain, from, Vector2.ZERO, true), BossBrain.Attack.SLAM, "then moves on")


func test_enraged_meteors_fall_in_three_waves() -> void:
	var brain := BossBrain.new()
	brain.random.seed = 7
	while _next_strike(brain, BOSS, Vector2.ZERO, true) != BossBrain.Attack.METEOR:
		pass
	var waves: Array = [brain.meteors.duplicate()]
	while brain.repeats_left > 0:
		check_eq(_next_strike(brain, BOSS, Vector2.ZERO, true), BossBrain.Attack.METEOR, "wave")
		waves.append(brain.meteors.duplicate())
	check_eq(waves.size(), 3, "three waves")
	check(waves[0] != waves[1] and waves[1] != waves[2], "new places each time")


func test_each_wave_aims_one_meteor_where_the_player_is_then() -> void:
	var brain := BossBrain.new()
	while _next_strike(brain, BOSS, Vector2.ZERO, true) != BossBrain.Attack.METEOR:
		pass
	for player: Vector2 in [Vector2(200, 150), Vector2(700, 400)]:
		_next_strike(brain, BOSS, player, true)
		check_eq(brain.meteors[0], player, "follows the player")
