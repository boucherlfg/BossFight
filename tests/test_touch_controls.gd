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
	_touch(controls, 1, TouchControls.ATTACK_CENTER)
	_drag(controls, 0, Vector2(100, 330))
	check_eq(controls.direction(), Vector2.UP, "moving")
	check(controls.is_attacking(), "attacking")
	_touch(controls, 0, Vector2(100, 330), false)
	check(controls.is_attacking(), "other finger still down")
	controls.free()


func test_attack_only_while_the_button_is_held() -> void:
	var controls := TouchControls.new()
	_touch(controls, 0, Vector2(600, 200))
	check(not controls.is_attacking(), "elsewhere on the right does nothing")
	_touch(controls, 1, TouchControls.ATTACK_CENTER)
	check(controls.is_attacking(), "held")
	_touch(controls, 1, TouchControls.ATTACK_CENTER, false)
	check(not controls.is_attacking(), "released")
	controls.free()


func test_buttons_fire_once_and_dash_needs_the_skill() -> void:
	var controls := TouchControls.new()
	_touch(controls, 1, TouchControls.DASH_CENTER)
	check(not controls.take_dash(), "locked")
	_touch(controls, 1, TouchControls.DASH_CENTER, false)
	controls.dash_unlocked = true
	_touch(controls, 2, TouchControls.DASH_CENTER)
	check(controls.take_dash(), "dash")
	check(not controls.is_attacking(), "dash is not attack")
	controls.free()


func test_touch_drives_the_fight() -> void:
	var arena := Arena.new()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	_touch(arena.touch, 0, TouchControls.ATTACK_CENTER)
	arena._process(0.01)
	check_eq(arena.damage_dealt, 6, "attack button hits")
	var start_y := arena.player_position.y
	_touch(arena.touch, 1, Vector2(100, 400))
	_drag(arena.touch, 1, Vector2(100, 500))
	arena._process(0.1)
	check(arena.player_position.y > start_y, "movement stick moves")
	arena.free()


func test_button_fill_rises_from_the_bottom() -> void:
	var center := TouchControls.DASH_CENTER
	var radius := TouchControls.DASH_RADIUS
	check(TouchControls.fill_points(0.0, center, radius).is_empty(), "empty")
	var top := INF
	for point in TouchControls.fill_points(0.25, center, radius):
		top = minf(top, point.y)
	check(absf(top - (center.y + radius / 2)) < 0.1, "filled to a quarter of the height")


func test_roll_button_fills_as_the_roll_recharges() -> void:
	var arena := Arena.new()
	arena.stats.dash = true
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.step(0.01, Vector2.ZERO, false)
	check_eq(arena.touch.dash_fraction, 1.0, "ready")
	arena.step(0.01, Vector2.RIGHT, false, true)
	check(arena.touch.dash_fraction < 0.01, "just used")
	arena.step(arena.stats.dash_cooldown / 2, Vector2.ZERO, false)
	check(absf(arena.touch.dash_fraction - 0.5) < 0.01, "half way")
	arena.step(arena.stats.dash_cooldown, Vector2.ZERO, false)
	check_eq(arena.touch.dash_fraction, 1.0, "full again")
	arena.free()


func test_cooldown_icons_follow_the_abilities() -> void:
	var arena := Arena.new()
	arena.stats.dash = true
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.step(0.01, Vector2.ZERO, false)
	var list := arena.touch.abilities()
	check_eq(list.map(func(a: Dictionary) -> String: return a.icon), ["whip", "roll"], "owned only")
	check(list[1].ready, "roll ready")
	arena.step(0.01, Vector2.RIGHT, false, true)
	list = arena.touch.abilities()
	check(not list[1].ready and list[1].fraction < 0.01, "roll used")
	arena.touch.power_label = "GUST"
	check_eq(arena.touch.abilities()[2].icon, "gale", "the power too")
	arena.free()
