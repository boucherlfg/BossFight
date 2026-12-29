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

## Closes whatever screen the menu button should leave first, and says whether
## there was one. Set by the game.
var go_back := func() -> bool: return false
## Says whether there is a fight to give up. Set by the game.
var can_give_up := func() -> bool: return false

var open_button: Button
var panel: Control
var main_page: Control
var keys_page: Control
var keys_button: Button
var back_button: Button
## One line per action.
var binding_labels := {}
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
	var actions: Array = KeyBindings.ACTIONS.keys()
	for i in actions.size():
		var line := Label.new()
		line.text = "%s: %s" % [KeyBindings.ACTIONS[actions[i]], KeyBindings.label(actions[i])]
		line.position = Vector2(0, 80 + 34 * i)
		line.size = Vector2(960, 28)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		keys_page.add_child(line)
		binding_labels[actions[i]] = line
	back_button = _add_button(keys_page, "Back", Rect2(360, 455, 240, 54))
	back_button.pressed.connect(show_main)

	# Top right corner of the 960 wide screen.
	open_button = _add_button(self, "", Rect2(908, 8, 44, 44))
	open_button.icon = ICON
	open_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	open_button.tooltip_text = "Menu"
	open_button.pressed.connect(_on_button_pressed)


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
	closed.emit()


func show_main() -> void:
	keys_page.visible = false
	main_page.visible = true


func show_keys() -> void:
	reset_button.text = RESET_TEXT
	main_page.visible = false
	keys_page.visible = true


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and KeyBindings.matches("menu", event):
		toggle()


func _add_page() -> Control:
	var page := Control.new()
	page.size = size
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(page)
	return page


## Like Escape: closes the menu, else leaves the screen on top, else opens.
func _on_button_pressed() -> void:
	if not is_open() and go_back.call():
		return
	toggle()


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
