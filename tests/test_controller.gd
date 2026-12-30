extends "res://tests/test_case.gd"

const Game := preload("res://scripts/game.gd")
const KeyBindings := preload("res://scripts/key_bindings.gd")
const PadNav := preload("res://scripts/pad_nav.gd")
const Camp := preload("res://scripts/camp.gd")

const PATH := "user://test_controller.json"


func _game() -> Game:
	DirAccess.remove_absolute(PATH)
	var game := Game.new()
	game.save_path = PATH
	tree.root.add_child(game)
	game.set_process(false)
	return game


func _done(game: Game) -> void:
	game.free()
	DirAccess.remove_absolute(PATH)


func _button(index: int, pressed := true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = index
	event.pressed = pressed
	return event


func _motion(axis: int, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	return event


## Puts a button or a stick in that state, as far as polling can tell.
func _feed(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_the_buttons_drive_their_actions() -> void:
	var wanted := {"attack": JOY_BUTTON_A, "power": JOY_BUTTON_X, "power2": JOY_BUTTON_B, "power3": JOY_BUTTON_Y,
		"up": JOY_BUTTON_DPAD_UP, "left": JOY_BUTTON_DPAD_LEFT, "menu": JOY_BUTTON_START,
		"skills": JOY_BUTTON_BACK}
	for action: String in wanted:
		check(not KeyBindings.is_pressed(action), action + " at rest")
		_feed(_button(wanted[action]))
		check(KeyBindings.is_pressed(action), action + " held")
		_feed(_button(wanted[action], false))


func test_the_right_trigger_dashes() -> void:
	_feed(_motion(JOY_AXIS_TRIGGER_RIGHT, 0.2))
	check(not KeyBindings.is_pressed("roll"), "barely touched")
	_feed(_motion(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	check(KeyBindings.is_pressed("roll"), "pulled")
	_feed(_motion(JOY_AXIS_TRIGGER_RIGHT, 0.0))


func test_the_left_stick_moves_and_drift_does_not() -> void:
	_feed(_motion(JOY_AXIS_LEFT_X, 0.1))
	check_eq(KeyBindings.stick(), Vector2.ZERO, "drift")
	var camp := Camp.new()
	tree.root.add_child(camp)
	camp.set_process(false)
	_feed(_motion(JOY_AXIS_LEFT_X, -1.0))
	check_eq(KeyBindings.stick(), Vector2(-1, 0), "pushed")
	check_eq(camp._read_direction(), Vector2(-1, 0), "walks")
	_feed(_motion(JOY_AXIS_LEFT_X, 0.0))
	camp.free()


func test_the_stick_steps_once_a_push() -> void:
	var pad := PadNav.new()
	check_eq(pad.way(_motion(JOY_AXIS_LEFT_Y, 0.9)), Vector2.DOWN, "a step")
	check_eq(pad.way(_motion(JOY_AXIS_LEFT_Y, 1.0)), Vector2.ZERO, "held")
	pad.way(_motion(JOY_AXIS_LEFT_Y, 0.0))
	check_eq(pad.way(_motion(JOY_AXIS_LEFT_Y, -0.9)), Vector2.UP, "again")
	check_eq(pad.way(_button(JOY_BUTTON_DPAD_LEFT)), Vector2.LEFT, "D-pad")


func test_the_menu_is_worked_without_a_mouse() -> void:
	var game := _game()
	var menu := game.menu
	menu._unhandled_input(_button(JOY_BUTTON_START))
	check(menu.is_open(), "opened")
	check(menu.cursor.visible, "with its cursor showing")
	check_eq(menu.picked_button(), menu.resume_button, "on resume")
	menu._unhandled_input(_button(JOY_BUTTON_DPAD_DOWN))
	check_eq(menu.picked_button(), menu.keys_button, "skips the hidden give up")
	menu._unhandled_input(_button(JOY_BUTTON_A))
	check(menu.keys_page.visible, "pressed")
	menu._unhandled_input(_button(JOY_BUTTON_B))
	check(menu.main_page.visible, "back a page")
	menu._unhandled_input(_button(JOY_BUTTON_B))
	check(not menu.is_open(), "and out")
	_done(game)


func test_the_skill_tree_is_worked_with_a_controller() -> void:
	var game := _game()
	game.skill_tree.essence = 100000
	game._unhandled_input(_button(JOY_BUTTON_BACK))
	check(game.screen != null, "opened")
	game.screen._unhandled_input(_button(JOY_BUTTON_DPAD_DOWN))
	var picked: String = game.screen.picked
	check(picked != "", "picked a skill")
	game.screen._unhandled_input(_button(JOY_BUTTON_A))
	check_eq(game.skill_tree.level(picked), 1, "bought")
	var zoomed: float = game.screen.zoom()
	game.screen._unhandled_input(_button(JOY_BUTTON_LEFT_SHOULDER))
	check(game.screen.zoom() < zoomed, "zoomed out")
	game.screen._unhandled_input(_button(JOY_BUTTON_B))
	check(game.screen == null, "closed")
	_done(game)


func test_a_respawns_after_a_moment() -> void:
	var game := _game()
	game.start_fight()
	game.arena.give_up()
	game.death_screen._unhandled_input(_button(JOY_BUTTON_A))
	check(game.death_screen != null, "not while still mashing attack")
	game.death_screen._process(1.0)
	game.death_screen._unhandled_input(_button(JOY_BUTTON_A))
	check(game.camp != null, "back at camp")
	_done(game)


## Sent the way a real controller's presses arrive, not handed to the menu.
func test_real_presses_reach_the_menu_in_a_fight() -> void:
	var game := _game()
	game.start_fight()
	var menu := game.menu
	_tap(JOY_BUTTON_START)
	check(menu.is_open() and menu.cursor.visible, "opened")
	_tap(JOY_BUTTON_DPAD_DOWN)
	check_eq(menu.picked_button(), menu.give_up_button, "moved")
	_feed(_motion(JOY_AXIS_LEFT_Y, 1.0))
	_feed(_motion(JOY_AXIS_LEFT_Y, 0.0))
	check_eq(menu.picked_button(), menu.keys_button, "by the stick too")
	_tap(JOY_BUTTON_A)
	check(menu.keys_page.visible, "pressed")
	_tap(JOY_BUTTON_B)
	check(menu.main_page.visible, "back")
	_tap(JOY_BUTTON_B)
	check(not menu.is_open(), "and out")
	_done(game)


func _tap(index: int) -> void:
	_feed(_button(index))
	_feed(_button(index, false))
