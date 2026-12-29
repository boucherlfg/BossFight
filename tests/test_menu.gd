extends "res://tests/test_case.gd"

const Game := preload("res://scripts/game.gd")
const Menu := preload("res://scripts/menu.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Arena := preload("res://scripts/arena.gd")

const KeyBindings := preload("res://scripts/key_bindings.gd")
const PATH := "user://test_menu.json"
const KEYS_PATH := "user://test_keys.json"


func _press(menu: Menu, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	menu._input(event)


## Starts from the defaults, saving away from the real file.
func _clean_keys() -> String:
	var real := KeyBindings.path
	KeyBindings.path = KEYS_PATH
	DirAccess.remove_absolute(KEYS_PATH)
	KeyBindings.restore_defaults()
	return real


func _restore_keys(real: String) -> void:
	DirAccess.remove_absolute(KEYS_PATH)
	KeyBindings.restore_defaults()
	KeyBindings.path = real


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


func test_opening_pauses_and_closing_resumes() -> void:
	var game := _game()
	game.start_fight()
	game.menu.open_button.pressed.emit()
	check_eq(game.arena.process_mode, Node.PROCESS_MODE_DISABLED, "paused")
	game.menu.resume_button.pressed.emit()
	check_eq(game.arena.process_mode, Node.PROCESS_MODE_INHERIT, "resumed")
	_done(game)


func test_give_up_is_only_offered_in_a_fight() -> void:
	var game := _game()
	game.menu.open()
	check(not game.menu.give_up_button.visible, "not at camp")
	game.menu.close()
	game.start_fight()
	game.arena.damage_dealt = 40
	game.menu.open()
	check(game.menu.give_up_button.visible, "in the fight")
	game.menu.give_up_button.pressed.emit()
	check(game.arena.player_health.is_dead(), "gave up")
	check_eq(SaveGame.load_tree(PATH).essence, 40, "damage still banked")
	_done(game)


func test_reset_needs_two_presses_and_starts_over() -> void:
	var game := _game()
	game.skill_tree.essence = 500
	game.skill_tree.choose_core("ember")
	game.show_camp()
	game.menu.open()
	game.menu.reset_button.pressed.emit()
	check_eq(game.skill_tree.essence, 500, "asks first")
	game.menu.close()
	game.menu.open()
	check_eq(game.menu.reset_button.text, Menu.RESET_TEXT, "forgotten on close")
	game.menu.reset_button.pressed.emit()
	game.menu.reset_button.pressed.emit()
	check_eq(game.skill_tree.essence, 0, "no relics")
	check(not game.skill_tree.guardian_beaten and game.skill_tree.core == "", "no core")
	check(not game.camp.forest, "first camp")
	check_eq(SaveGame.load_tree(PATH).essence, 0, "save erased")
	check(not game.menu.is_open(), "closed")
	_done(game)


func test_menu_icon_is_clear_of_the_boss_bar() -> void:
	var menu := Menu.new()
	var area := Rect2(menu.open_button.position, menu.open_button.size)
	check(not area.intersects(Rect2(Arena.BOSS_BAR, Vector2(300, 18))), "no overlap")
	menu.free()


func test_a_key_can_be_rebound_and_is_remembered() -> void:
	var real := _clean_keys()
	var menu := Menu.new()
	menu.open()
	menu.keys_button.pressed.emit()
	check(menu.keys_page.visible and not menu.main_page.visible, "bindings page")
	check_eq(menu.binding_buttons.attack.text, "Attack / Talk: Space", "current key")
	menu.binding_buttons.attack.pressed.emit()
	_press(menu, KEY_J)
	check_eq(KeyBindings.keys_for("attack"), [KEY_J], "rebound")
	check_eq(menu.binding_buttons.attack.text, "Attack / Talk: J", "shown")
	KeyBindings.restore_defaults()
	KeyBindings.load_saved()
	check_eq(KeyBindings.keys_for("attack"), [KEY_J], "saved")
	menu.defaults_button.pressed.emit()
	check_eq(KeyBindings.keys_for("attack"), [KEY_SPACE], "defaults")
	menu.free()
	_restore_keys(real)


func test_escape_cancels_and_keys_are_ignored_otherwise() -> void:
	var real := _clean_keys()
	var menu := Menu.new()
	menu.open()
	menu.show_keys()
	_press(menu, KEY_J)
	menu.start_capture("roll")
	_press(menu, KEY_ESCAPE)
	_press(menu, KEY_K)
	check(KeyBindings.changed.is_empty(), "nothing changed")
	menu.free()
	_restore_keys(real)


func test_a_key_is_never_shared_by_two_actions() -> void:
	var real := _clean_keys()
	KeyBindings.bind("attack", KEY_E)
	check_eq(KeyBindings.keys_for("power"), [KEY_SPACE], "swapped")
	KeyBindings.bind("roll", KEY_UP)
	check_eq(KeyBindings.keys_for("up"), [KEY_W], "keeps its other key")
	var used: Array = []
	for action: String in KeyBindings.ACTIONS:
		for key: int in KeyBindings.keys_for(action):
			check(not used.has(key), action)
			used.append(key)
	_restore_keys(real)
