extends "res://tests/test_case.gd"

const Game := preload("res://scripts/game.gd")
const SaveGame := preload("res://scripts/save_game.gd")

const PATH := "user://test_game.json"


func test_die_buy_and_fight_again() -> void:
	DirAccess.remove_absolute(PATH)
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.save_path = PATH
	tree.root.add_child(game)
	game.set_process(false)
	game.arena.damage_dealt = 150
	game.arena.give_up()
	check_eq(SaveGame.load_tree(PATH).essence, 150, "banked at once")

	game.show_tree()
	game.screen.buttons["vitality"].pressed.emit()
	check_eq(SaveGame.load_tree(PATH).level("vitality"), 1, "purchase saved")

	game.screen.fight_button.pressed.emit()
	check_eq(game.arena.player_health.max_points, 140, "upgrade applied")
	game.free()
	DirAccess.remove_absolute(PATH)
