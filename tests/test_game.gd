extends "res://tests/test_case.gd"

const Game := preload("res://scripts/game.gd")
const SaveGame := preload("res://scripts/save_game.gd")

const PATH := "user://test_game.json"


func _game() -> Game:
	DirAccess.remove_absolute(PATH)
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = PATH
	tree.root.add_child(game)
	game.set_process(false)
	return game


func _done(game: Game) -> void:
	game.free()
	DirAccess.remove_absolute(PATH)


func test_starts_at_camp() -> void:
	var game := _game()
	check(game.camp != null, "camp")
	check(game.arena == null, "no fight yet")
	_done(game)


func test_enter_temple_die_return_and_buy() -> void:
	var game := _game()
	game.camp.player_position = game.camp.DOORWAY.get_center()
	game.camp.step(0.01, Vector2.ZERO, false)
	check(game.arena != null, "fight started")
	game.arena.damage_dealt = 150
	game.arena.give_up()
	check_eq(SaveGame.load_tree(PATH).essence, 150, "banked at once")

	game._process(Game.RESULT_TIME + 0.1)
	check(game.arena != null and game.death_screen != null, "waits on the death screen")
	check_eq(game.death_screen.damage_label.text, "Damage dealt: 150", "damage")
	check_eq(game.death_screen.relics_label.get_parsed_text().strip_edges(), "+150", "relics")
	check(game.death_screen.relics_label.text.contains("relic.png"), "as an icon")
	game.death_screen.respawn_button.pressed.emit()
	check(game.camp != null and game.arena == null, "back at camp")
	check(game.death_screen == null, "screen gone")
	check_eq(game.skill_tree.essence, 150, "relics banked")

	game.show_tree()
	game.screen.buttons["vitality"].pressed.emit()
	check_eq(SaveGame.load_tree(PATH).level("vitality"), 1, "purchase saved")
	game.screen.back_button.pressed.emit()
	check(game.screen == null and game.camp.visible, "tree closed")
	check_eq(game.skill_tree.essence, 100, "relics spent")

	game.start_fight()
	check_eq(game.arena.player_health.max_points, 110, "upgrade applied")
	_done(game)


func test_full_screen_button_stays_on_every_screen() -> void:
	var game := _game()
	var button := game.fullscreen_button
	game.start_fight()
	check(button.is_inside_tree(), "in a fight")
	game.show_camp()
	game.show_tree()
	check(button.is_inside_tree(), "in the skill tree")
	_done(game)


func test_the_killing_blow_is_paid_in_full() -> void:
	var game := _game()
	game.skill_tree.slime_beaten = true
	game.start_fight()
	var fight := game.arena
	fight.boss_health.points = 1
	fight.damage_dealt = 99
	fight.player_position = fight.boss_position + Vector2(-60, 0)
	fight.step(0.01, Vector2.ZERO, true)
	check(fight.is_over(), "over at once")
	check(game.skill_tree.guardian_beaten, "the guardian fell")
	check_eq(game.skill_tree.essence, 100, "every point of damage")
	_done(game)


func test_space_respawns_after_a_moment() -> void:
	var game := _game()
	game.start_fight()
	game.arena.give_up()
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	game.death_screen._unhandled_key_input(space)
	check(game.death_screen != null, "not while still mashing attack")
	game.death_screen._process(1.0)
	game.death_screen._unhandled_key_input(space)
	check(game.death_screen == null and game.camp != null, "back at camp")
	_done(game)


func test_k_opens_and_closes_the_skill_tree_at_camp() -> void:
	DirAccess.remove_absolute("user://test_shortcut.json")
	var game := Game.new()
	game.save_path = "user://test_shortcut.json"
	tree.root.add_child(game)
	game.set_process(false)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	key.pressed = true
	game._unhandled_key_input(key)
	check(game.screen != null, "opened")
	game._unhandled_key_input(key)
	check(game.screen == null and game.camp.visible, "closed")
	game.menu.open()
	game._unhandled_key_input(key)
	check(game.screen == null, "not from under the menu")
	game.menu.close()
	game.start_fight()
	game._unhandled_key_input(key)
	check(game.screen == null, "not in a fight")
	game.free()
	DirAccess.remove_absolute("user://test_shortcut.json")

