extends "res://tests/test_case.gd"

const FullscreenButton := preload("res://scripts/fullscreen_button.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")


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
	key.physical_keycode = KEY_F8
	key.pressed = true
	button._unhandled_key_input(key)
	key.echo = true
	button._unhandled_key_input(key)
	check_eq(modes.size(), 2, "key repeat is ignored")
	button.free()


func test_is_an_icon_in_the_bottom_right_corner() -> void:
	var button := FullscreenButton.new()
	var area := Rect2(button.position, button.size)
	check(button.icon != null and button.text == "", "icon only")
	check(area.end.x > 940 and area.end.y > 520 and area.end.y <= 540, "in the corner")
	var nearest := TouchControls.ATTACK_CENTER.clamp(area.position, area.end)
	check(nearest.distance_to(TouchControls.ATTACK_CENTER) > TouchControls.ATTACK_RADIUS,
		"clear of the attack button")
	button.free()
