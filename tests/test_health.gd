extends "res://tests/test_case.gd"

const Health := preload("res://scripts/health.gd")


func test_damage_reduces_points() -> void:
	var health := Health.new(100)
	health.damage(30)
	check_eq(health.points, 70, "points")
	check(not health.is_dead(), "should be alive")


func test_points_stop_at_zero() -> void:
	var health := Health.new(10)
	health.damage(50)
	check_eq(health.points, 0, "points")
	check(health.is_dead(), "should be dead")


func test_negative_damage_is_ignored() -> void:
	var health := Health.new(10)
	health.damage(-5)
	check_eq(health.points, 10, "points")
