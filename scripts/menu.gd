extends Control
## The menu button and its panel: resume, give up, key bindings, reset
## progression.

signal opened
signal closed
signal give_up_requested
signal reset_requested

const KeyBindings := preload("res://scripts/key_bindings.gd")
const ICON := preload("res://assets/menu.png")
const RESET_TEXT := "Reset progression"
const CONFIRM_TEXT := "Erase everything? Tap again"

## Says whether there is a fight to give up. Set by the game.
var can_give_up := func() -> bool: return false

var open_button: Button
var panel: Control
var main_page: Control
var keys_page: Control
var keys_button: Button
var back_button: Button
var defaults_button: Button
## One button per action.
var binding_buttons := {}
## The action waiting for its new key, or empty.
var capturing := ""
var resume_button: Button
var give_up_button: Button
var reset_button: Button


func _init() -> void:
	size = Vector2(960, 540)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Stops clicks from reaching the game behind it.
	panel = ColorRect.new()
	panel.color = Color(0, 0, 0, 0.75)
	panel.size = size
	panel.visible = false
	add_child(panel)
	main_page = _add_page()
	resume_button = _add_button(main_page, "Resume", Rect2(330, 120, 300, 60))
	resume_button.pressed.connect(close)
	give_up_button = _add_button(main_page, "Give up", Rect2(330, 200, 300, 60))
	give_up_button.pressed.connect(func() -> void:
		close()
		give_up_requested.emit())
	keys_button = _add_button(main_page, "Key bindings", Rect2(330, 280, 300, 60))
	keys_button.pressed.connect(show_keys)
	reset_button = _add_button(main_page, RESET_TEXT, Rect2(330, 390, 300, 60))
	reset_button.pressed.connect(_on_reset_pressed)

	keys_page = _add_page()
	keys_page.visible = false
	var hint := Label.new()
	hint.text = "Choose an action, then press its new key (Esc cancels)"
	hint.position = Vector2(0, 66)
	hint.size = Vector2(960, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys_page.add_child(hint)
	var actions: Array = KeyBindings.ACTIONS.keys()
	for i in actions.size():
		# Two columns of five.
		var at := Vector2(50 + 440 * (i / 5), 105 + 66 * (i % 5))
		var button := _add_button(keys_page, "", Rect2(at, Vector2(420, 54)))
		button.pressed.connect(start_capture.bind(actions[i]))
		binding_buttons[actions[i]] = button
	defaults_button = _add_button(keys_page, "Restore defaults", Rect2(230, 455, 240, 54))
	defaults_button.pressed.connect(func() -> void:
		capturing = ""
		KeyBindings.restore_defaults()
		KeyBindings.save()
		_refresh_keys())
	back_button = _add_button(keys_page, "Back", Rect2(490, 455, 240, 54))
	back_button.pressed.connect(show_main)

	# Left of the full screen button.
	open_button = _add_button(self, "", Rect2(858, 8, 44, 44))
	open_button.icon = ICON
	open_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	open_button.tooltip_text = "Menu"
	open_button.pressed.connect(toggle)


func is_open() -> bool:
	return panel.visible


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	if is_open():
		return
	panel.visible = true
	show_main()
	give_up_button.visible = can_give_up.call()
	reset_button.text = RESET_TEXT
	opened.emit()


func close() -> void:
	if not is_open():
		return
	panel.visible = false
	capturing = ""
	closed.emit()


func show_main() -> void:
	capturing = ""
	keys_page.visible = false
	main_page.visible = true


func show_keys() -> void:
	reset_button.text = RESET_TEXT
	main_page.visible = false
	keys_page.visible = true
	_refresh_keys()


func start_capture(action: String) -> void:
	capturing = action
	_refresh_keys()
	binding_buttons[action].text = "%s: press a key..." % KeyBindings.ACTIONS[action]


## Takes the new key before anything else can react to it.
func _input(event: InputEvent) -> void:
	if capturing == "" or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode != KEY_ESCAPE:
		KeyBindings.bind(capturing, event.physical_keycode)
		KeyBindings.save()
	capturing = ""
	_refresh_keys()
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and KeyBindings.matches("menu", event):
		toggle()


func _refresh_keys() -> void:
	for action: String in binding_buttons:
		binding_buttons[action].text = "%s: %s" % [
			KeyBindings.ACTIONS[action], KeyBindings.label(action)]


func _add_page() -> Control:
	var page := Control.new()
	page.size = size
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(page)
	return page


## Erasing takes two presses.
func _on_reset_pressed() -> void:
	if reset_button.text == RESET_TEXT:
		reset_button.text = CONFIRM_TEXT
		return
	close()
	reset_requested.emit()


func _add_button(parent: Control, text: String, area: Rect2) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.position = area.position
	button.size = area.size
	parent.add_child(button)
	return button
