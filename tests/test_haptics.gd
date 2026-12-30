extends "res://tests/test_case.gd"

const Haptics := preload("res://scripts/haptics.gd")
const Sound := preload("res://scripts/sound.gd")
const Game := preload("res://scripts/game.gd")

const SAVE := "user://test_haptics.json"
const SETTINGS := "user://test_haptics.cfg"


func _clean() -> void:
	DirAccess.remove_absolute(SAVE)
	DirAccess.remove_absolute(SETTINGS)
	Haptics.enabled = true
	Haptics.felt.clear()


func _game() -> Game:
	var game := Game.new()
	game.save_path = SAVE
	game.settings_path = SETTINGS
	tree.root.add_child(game)
	game.set_process(false)
	return game


func test_only_the_moments_that_matter_are_felt() -> void:
	_clean()
	Sound.play("whip")
	Sound.play("menu_move")
	check(Haptics.felt.is_empty(), "not every sound")
	Sound.play("hurt")
	Sound.play("death")
	check_eq(Haptics.felt, [60, 400] as Array[int], "a blow, and a longer one for dying")
	_clean()


func test_being_hit_in_a_fight_is_felt() -> void:
	_clean()
	var game := _game()
	game.start_fight()
	game.arena.hurt_player(10)
	check_eq(Haptics.felt, [Haptics.EVENTS["hurt"]] as Array[int], "felt")
	game.free()
	_clean()


func test_every_felt_event_is_a_sound_the_game_has() -> void:
	for sound: String in Haptics.EVENTS:
		check(ResourceLoader.exists(Sound.FOLDER + sound + ".wav"), sound)


func test_the_menu_turns_it_off_and_it_is_remembered_with_the_volume() -> void:
	_clean()
	var game := _game()
	game.menu.open()
	check_eq(game.menu.vibration_button.text, "Vibration: on", "on at first")
	check(game.menu.vibration_button in game.menu.page_buttons(), "a controller reaches it")
	game.menu.vibration_button.pressed.emit()
	check_eq(game.menu.vibration_button.text, "Vibration: off", "off")
	Haptics.felt.clear()
	Sound.play("hurt")
	check(Haptics.felt.is_empty(), "nothing felt")
	# Changing the volume must not wipe it from the shared file.
	game.sound.set_volume(1.0)
	Haptics.enabled = true
	Haptics.load_setting(SETTINGS)
	check(not Haptics.enabled, "remembered")
	game.menu.vibration_button.pressed.emit()
	check_eq(Haptics.felt, [Haptics.EVENTS["hurt"]] as Array[int], "a buzz to show it is back")
	game.free()
	_clean()
