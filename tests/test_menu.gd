extends "res://tests/test_case.gd"

const Game := preload("res://scripts/game.gd")
const Menu := preload("res://scripts/menu.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Arena := preload("res://scripts/arena.gd")

const KeyBindings := preload("res://scripts/key_bindings.gd")
const PATH := "user://test_menu.json"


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
	check(area.end.x > 940 and area.position.y < 20, "in the corner")
	check(not area.intersects(Rect2(Arena.BOSS_BAR, Vector2(300, 18))), "no overlap")
	menu.free()


func test_the_key_bindings_are_listed() -> void:
	var menu := Menu.new()
	menu.open()
	menu.keys_button.pressed.emit()
	check(menu.keys_page.visible and not menu.main_page.visible, "bindings page")
	var row := func(action: String) -> Array:
		return menu.binding_labels[action].map(func(cell: Label) -> String: return cell.text)
	check_eq(row.call("attack"), ["Attack / Talk", "Space", "A / Cross"], "a row of the table")
	check_eq(row.call("up"), ["Move up", "W / Up", "left stick / D-pad"], "both keys")
	check_eq(row.call("give_up"), ["Give up", "R", "-"], "nothing on a controller")
	check(menu.binding_labels.attack[1].position.x == menu.binding_labels.up[1].position.x,
		"in columns")
	check_eq(menu.binding_labels.size(), KeyBindings.ACTIONS.size(), "all of them")
	menu.back_button.pressed.emit()
	check(menu.main_page.visible and not menu.keys_page.visible, "back")
	menu.free()


func _escape() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	tree.root.push_input(event)


func test_escape_leaves_the_skill_tree_before_it_opens_the_menu() -> void:
	var game := _game()
	game.show_tree()
	_escape()
	check(game.screen == null and game.camp.visible, "tree closed")
	check(not game.menu.is_open(), "menu stays shut")
	_escape()
	check(game.menu.is_open(), "opens from the camp")
	_escape()
	check(not game.menu.is_open(), "and closes")
	_done(game)


func test_escape_closes_the_menu_opened_over_the_skill_tree() -> void:
	var game := _game()
	game.show_tree()
	game.menu.open()
	_escape()
	check(not game.menu.is_open(), "menu closed first")
	check(game.screen != null, "tree still open")
	_done(game)


func test_the_menu_button_leaves_the_skill_tree_like_escape() -> void:
	var game := _game()
	game.show_tree()
	game.menu.open_button.pressed.emit()
	check(game.screen == null and game.camp.visible, "tree closed")
	check(not game.menu.is_open(), "menu stays shut")
	game.menu.open_button.pressed.emit()
	check(game.menu.is_open(), "opens from the camp")
	game.menu.open_button.pressed.emit()
	check(not game.menu.is_open(), "and closes")
	_done(game)


func test_the_effects_page_explains_every_effect_icon() -> void:
	var menu := Menu.new()
	menu.open()
	menu.effects_button.pressed.emit()
	check(menu.effects_page.visible and not menu.main_page.visible, "effects page")
	var abilities := ["whip", "roll", "ember", "gale", "spirit"]
	for icon: String in Menu.Art.ICONS:
		if icon not in abilities:
			check(menu.effect_labels.has(icon), icon + " is explained")
	menu.effects_back_button.pressed.emit()
	check(menu.main_page.visible and not menu.effects_page.visible, "back")
	menu.free()


func test_the_stats_page_shows_what_the_player_has_now() -> void:
	var game := _game()
	game.menu.open()
	game.menu.stats_button.pressed.emit()
	check(game.menu.stats_page.visible and not game.menu.main_page.visible, "shown")
	check(game.menu.stat_labels[0].text.contains("Damage: 6"), "bare damage")
	check(game.menu.stat_labels[1].text.contains("Health: 70"), "bare health")
	check(game.menu.stat_labels[2].text.contains("none yet"), "no power")
	game.menu.stats_back_button.pressed.emit()
	check(game.menu.main_page.visible, "back")
	game.skill_tree.levels = {"blade": 2, "vitality": 1, "greed": 1, "spirit_siphon": 1}
	game.skill_tree.choose_core("spirit")
	game.menu.stats_button.pressed.emit()
	check(game.menu.stat_labels[0].text.contains("Damage: 26"), "upgraded")
	check(game.menu.stat_labels[0].text.contains("Relics per hit: +3"), "economy")
	check(game.menu.stat_labels[1].text.contains("Health: 110"), "health")
	check(game.menu.stat_labels[2].text.contains("Heals 10% of their damage"), "power")
	_done(game)


func test_every_power_has_its_lines() -> void:
	var levels := {}
	for id: String in SkillTree.SKILLS:
		levels[id] = 1
	for core: String in SkillTree.CORES:
		var skills := SkillTree.new()
		skills.levels = levels.duplicate()
		skills.choose_core(core)
		var columns := Menu.stat_columns(skills)
		check_eq(columns.size(), 3, core)
		check(columns[2].size() >= 8, "its numbers and upgrades")


func test_a_save_can_be_exported_and_imported_back() -> void:
	var game := _game()
	game.skill_tree.essence = 4321
	game.skill_tree.levels = {"blade": 3}
	game.skill_tree.choose_core("gale")
	game.menu.open()
	game.menu.save_button.pressed.emit()
	game.menu.export_button.pressed.emit()
	var code: String = game.menu.code_field.text
	check(code.begins_with(SaveGame.CODE_PREFIX), "a code")
	game.reset_progression()
	check_eq(game.skill_tree.essence, 0, "gone")
	game.menu.open()
	game.menu.save_button.pressed.emit()
	game.menu.code_field.text = " " + code.substr(0, 20) + "\n" + code.substr(20) + " "
	game.menu.import_button.pressed.emit()
	check_eq(game.skill_tree.essence, 0, "asks first")
	game.menu.import_button.pressed.emit()
	check_eq([game.skill_tree.essence, game.skill_tree.level("blade"), game.skill_tree.core],
		[4321, 3, "gale"], "restored")
	check_eq(SaveGame.load_tree(PATH).essence, 4321, "and saved")
	check(not game.menu.is_open(), "back in the game")
	_done(game)


func test_a_bad_save_code_changes_nothing() -> void:
	var game := _game()
	game.skill_tree.essence = 50
	game.menu.open()
	game.menu.save_button.pressed.emit()
	for code: String in ["", "hello", "BF1:", "BF1:abc", "BF1:!!!!", "BF1:aGVsbG8="]:
		check(SaveGame.import_code(code) == null, code)
		game.menu.code_field.text = code
		game.menu.import_button.pressed.emit()
		game.menu.import_button.pressed.emit()
	check_eq(game.skill_tree.essence, 50, "untouched")
	_done(game)


func test_cheats_give_relics_and_cores_without_moving_on() -> void:
	var game := _game()
	game.menu.open()
	game.menu.cheats_button.pressed.emit()
	game.menu.cheat_buttons.relics.pressed.emit()
	game.menu.cheat_buttons.relics.pressed.emit()
	check_eq(game.skill_tree.essence, 2 * Menu.CHEAT_RELICS, "relics")
	game.menu.cheat_buttons.core.pressed.emit()
	check_eq(game.skill_tree.cores(), 1, "a core")
	check(game.skill_tree.choose_core("gale"), "spent")
	check_eq(game.skill_tree.stage(), 0, "still the first floor")
	for i in 3:
		game.menu.cheat_buttons.core.pressed.emit()
	check_eq(game.skill_tree.cores(), 2, "only three powers to fill")
	SaveGame.save_tree(game.skill_tree, PATH)
	var loaded := SaveGame.load_tree(PATH)
	check_eq([loaded.stage(), loaded.core, loaded.cores()], [0, "gale", 2], "kept")
	_done(game)


func test_cheats_change_stage_both_ways() -> void:
	var game := _game()
	check(game.camp.cave, "starts outside the cave")
	for stage: int in [1, 2, 3, 4, 4]:
		game.menu.open()
		game.menu.cheat_buttons.next.pressed.emit()
		check_eq(game.skill_tree.stage(), stage, "forward")
		game.menu.close()
	check(game.camp.drowned, "at the last camp")
	game.skill_tree.choose_core("ember")
	game.skill_tree.choose_core("spirit")
	game.skill_tree.essence = 100000
	check(game.skill_tree.buy("spirit_hp"), "bought")
	for i in 3:
		game.menu.open()
		game.menu.cheat_buttons.previous.pressed.emit()
	check_eq([game.skill_tree.stage(), game.skill_tree.core, game.skill_tree.second_core],
		[1, "ember", ""], "the second power goes back")
	check_eq([game.skill_tree.essence, game.skill_tree.level("spirit_hp")], [100000, 0],
		"with its relics")
	for i in 2:
		game.menu.open()
		game.menu.cheat_buttons.previous.pressed.emit()
	check_eq([game.skill_tree.stage(), game.skill_tree.core], [0, ""], "to the start")
	check(not game.camp.volcano and not game.camp.drowned, "at the first camp")
	_done(game)


func test_only_escape_is_bound_to_the_menu() -> void:
	check_eq(KeyBindings.KEYS.menu, [KEY_ESCAPE], "no P")
