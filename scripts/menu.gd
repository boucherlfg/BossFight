extends Control
## The menu button and its panel: resume, give up, reset progression.

signal opened
signal closed
signal give_up_requested
signal reset_requested

const ICON := preload("res://assets/menu.png")
const RESET_TEXT := "Reset progression"
const CONFIRM_TEXT := "Erase everything? Tap again"

## Says whether there is a fight to give up. Set by the game.
var can_give_up := func() -> bool: return false

var open_button: Button
var panel: Control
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
	resume_button = _add_button(panel, "Resume", Rect2(330, 150, 300, 60))
	resume_button.pressed.connect(close)
	give_up_button = _add_button(panel, "Give up", Rect2(330, 230, 300, 60))
	give_up_button.pressed.connect(func() -> void:
		close()
		give_up_requested.emit())
	reset_button = _add_button(panel, RESET_TEXT, Rect2(330, 340, 300, 60))
	reset_button.pressed.connect(_on_reset_pressed)

	# Left of the full screen button.
	open_button = _add_button(self, "", Rect2(858, 8, 44, 44))
	open_button.icon = ICON
	open_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	open_button.tooltip_text = "Menu (P)"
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
	give_up_button.visible = can_give_up.call()
	reset_button.text = RESET_TEXT
	opened.emit()


func close() -> void:
	if not is_open():
		return
	panel.visible = false
	closed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.physical_keycode == KEY_P:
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
