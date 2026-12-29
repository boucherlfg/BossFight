extends "res://tests/test_case.gd"

const BossBrain := preload("res://scripts/boss_brain.gd")


func test_keeps_chasing_when_far() -> void:
	var brain := BossBrain.new()
	check(not brain.step(0.1, 500.0), "no slam")
	check_eq(brain.state, BossBrain.State.CHASE, "state")


func test_cycle_winds_up_slams_once_and_recovers() -> void:
	var brain := BossBrain.new()
	brain.step(0.1, 50.0)
	check_eq(brain.state, BossBrain.State.WINDUP, "starts windup")
	check(not brain.step(BossBrain.WINDUP_TIME / 2, 50.0), "no early slam")
	check(brain.step(BossBrain.WINDUP_TIME, 50.0), "slam lands")
	check_eq(brain.state, BossBrain.State.RECOVER, "recovers")
	check(not brain.step(BossBrain.RECOVER_TIME + 0.1, 50.0), "no second slam")
	check_eq(brain.state, BossBrain.State.CHASE, "chases again")
