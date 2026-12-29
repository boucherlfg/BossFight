extends "res://tests/test_case.gd"

const FullscreenButton := preload("res://scripts/fullscreen_button.gd")


## A button over a pretend window; modes[-1] is its current mode.
func _button(modes: Array) -> FullscreenButton:
	var button := FullscreenButton.new()
	button.get_mode = func() -> int: return modes[-1]
	button.set_mode = func(mode: int) -> void: modes.append(mode)
	return button


func test_click_goes_full_screen_and_back() -> void:
	var modes: Array = [DisplayServer.WINDOW_MODE_WINDOWED]
	var button := _button(modes)
	button.pressed.emit()
	check_eq(modes[-1], DisplayServer.WINDOW_MODE_FULLSCREEN, "full")
	button.pressed.emit()
	check_eq(modes[-1], DisplayServer.WINDOW_MODE_WINDOWED, "back")
	button.free()


func test_f_key_toggles_once_per_press() -> void:
	var modes: Array = [DisplayServer.WINDOW_MODE_WINDOWED]
	var button := _button(modes)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	button._input(key)
	key.echo = true
	button._input(key)
	check_eq(modes.size(), 2, "key repeat is ignored")
	button.free()
