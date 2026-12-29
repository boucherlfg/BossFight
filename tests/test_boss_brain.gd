extends "res://tests/test_case.gd"

const BossBrain := preload("res://scripts/boss_brain.gd")

const BOSS := Vector2(500, 300)


func _finish_phase(brain: BossBrain, player: Vector2) -> BossBrain.Attack:
	return brain.step(brain.time_left + 0.01, BOSS, player)


func test_cycle_telegraphs_strikes_once_and_recovers() -> void:
	var brain := BossBrain.new()
	var player := BOSS + Vector2(-50, 0)
	check_eq(_finish_phase(brain, player), BossBrain.Attack.NONE, "windup first")
	check_eq(brain.state, BossBrain.State.WINDUP, "winding up")
	check_eq(_finish_phase(brain, player), BossBrain.Attack.SLAM, "close player gets slammed")
	check_eq(_finish_phase(brain, player), BossBrain.Attack.NONE, "no second strike")
	check_eq(brain.state, BossBrain.State.CHASE, "chases again")


func test_far_player_gets_charges_and_meteors_in_turn() -> void:
	var brain := BossBrain.new()
	var player := BOSS + Vector2(-300, 0)
	var seen: Array = []
	for i in 2:
		_finish_phase(brain, player)
		seen.append(_finish_phase(brain, player))
		_finish_phase(brain, player)
	check_eq(seen, [BossBrain.Attack.CHARGE, BossBrain.Attack.METEOR], "attacks")


func test_charge_hits_its_line_only() -> void:
	var brain := BossBrain.new()
	_finish_phase(brain, BOSS + Vector2(-300, 0))
	check(brain.hits(BOSS + Vector2(-400, 0), 14.0), "on the line")
	check(not brain.hits(BOSS + Vector2(-200, 100), 14.0), "beside the line")


func test_haste_shortens_phases() -> void:
	var brain := BossBrain.new()
	brain.step(BossBrain.CHASE_TIME / 2 + 0.01, BOSS, Vector2.ZERO, 2.0)
	check_eq(brain.state, BossBrain.State.WINDUP, "winding up early")
