extends "res://tests/test_case.gd"

const Main := preload("res://scripts/main.gd")


func _arena() -> Main:
	var main: Main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	main.set_process(false)
	main.reset()
	return main


func test_player_moves_and_stays_in_arena() -> void:
	var main := _arena()
	var start_x := main.player_position.x
	main.step(0.1, Vector2.RIGHT, false)
	check(main.player_position.x > start_x, "moved right")
	main.step(100.0, Vector2.LEFT, false)
	check_eq(main.player_position.x, Main.ARENA.position.x + Main.PLAYER_RADIUS, "clamped")
	main.free()


func test_attack_hits_only_in_range_and_respects_cooldown() -> void:
	var main := _arena()
	main.step(0.01, Vector2.ZERO, true)
	check_eq(main.boss_health.points, 200, "too far to hit")
	main.player_position = main.boss_position + Vector2(-60, 0)
	main.step(0.01, Vector2.ZERO, true)
	main.step(0.01, Vector2.ZERO, true)
	check_eq(main.boss_health.points, 200 - Main.ATTACK_DAMAGE, "one hit per cooldown")
	main.free()


func test_slam_hurts_player_who_stays() -> void:
	var main := _arena()
	main.player_position = main.boss_position + Vector2(-60, 0)
	for i in 10:
		main.step(0.1, Vector2.ZERO, false)
	check_eq(main.player_health.points, 100 - Main.SLAM_DAMAGE, "took one slam")
	main.free()


func test_slam_misses_player_who_leaves() -> void:
	var main := _arena()
	main.player_position = main.boss_position + Vector2(-60, 0)
	main.step(0.01, Vector2.ZERO, false)
	for i in 10:
		main.step(0.1, Vector2.LEFT, false)
	check_eq(main.player_health.points, 100, "dodged")
	main.free()


func test_fight_freezes_when_over_and_reset_restores() -> void:
	var main := _arena()
	main.boss_health.damage(999)
	var before := main.player_position
	main.step(0.1, Vector2.RIGHT, false)
	check(main.is_over(), "over")
	check_eq(main.player_position, before, "frozen")
	main.reset()
	check(not main.is_over(), "restarted")
	main.free()
