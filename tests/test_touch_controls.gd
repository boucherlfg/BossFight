extends "res://tests/test_case.gd"

const Arena := preload("res://scripts/arena.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")


func _touch(controls: TouchControls, finger: int, at: Vector2, pressed := true) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = pressed
	controls.handle(event)


func _drag(controls: TouchControls, finger: int, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = to
	controls.handle(event)


func test_left_stick_moves_and_release_stops() -> void:
	var controls := TouchControls.new()
	_touch(controls, 0, Vector2(100, 400))
	check_eq(controls.direction(), Vector2.ZERO, "resting")
	_drag(controls, 0, Vector2(400, 400))
	check_eq(controls.direction(), Vector2.RIGHT, "full right, clamped")
	check(not controls.is_attacking(), "not attacking")
	_touch(controls, 0, Vector2(400, 400), false)
	check_eq(controls.direction(), Vector2.ZERO, "stopped")
	controls.free()


func test_both_sticks_work_at_once() -> void:
	var controls := TouchControls.new()
	_touch(controls, 0, Vector2(100, 400))
	_touch(controls, 1, Vector2(800, 400))
	_drag(controls, 0, Vector2(100, 330))
	check_eq(controls.direction(), Vector2.UP, "moving")
	check(controls.is_attacking(), "attacking")
	_touch(controls, 0, Vector2(100, 330), false)
	check(controls.is_attacking(), "other finger still down")
	controls.free()


func test_buttons_fire_once_and_dash_needs_the_skill() -> void:
	var controls := TouchControls.new()
	_touch(controls, 0, TouchControls.GIVE_UP.get_center())
	check(controls.take_give_up(), "tapped")
	check(not controls.take_give_up(), "only once")
	_touch(controls, 1, TouchControls.DASH_CENTER)
	check(not controls.take_dash(), "locked")
	_touch(controls, 1, TouchControls.DASH_CENTER, false)
	controls.dash_unlocked = true
	_touch(controls, 2, TouchControls.DASH_CENTER)
	check(controls.take_dash(), "dash")
	check(not controls.is_attacking(), "button is not the stick")
	controls.free()


func test_touch_drives_the_fight() -> void:
	var arena := Arena.new()
	tree.root.add_child(arena)
	arena.set_process(false)
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	_touch(arena.touch, 0, Vector2(800, 400))
	arena._process(0.01)
	check_eq(arena.damage_dealt, 10, "attack stick hits")
	var start_y := arena.player_position.y
	_touch(arena.touch, 1, Vector2(100, 400))
	_drag(arena.touch, 1, Vector2(100, 500))
	arena._process(0.1)
	check(arena.player_position.y > start_y, "movement stick moves")
	arena.free()
