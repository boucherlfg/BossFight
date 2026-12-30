extends Control
## Shown over the fight when the player dies: what it was worth, and the way back.

signal respawn_requested

const KeyBindings := preload("res://scripts/key_bindings.gd")
const IconText := preload("res://scripts/icon_text.gd")

## Keys wait this long, so that a player still mashing attack sees the screen.
const KEY_DELAY := 0.5

var damage := 0
var relics := 0
var age := 0.0
var respawn_button: Button
var damage_label: Label
var relics_label: RichTextLabel


func _ready() -> void:
	size = Vector2(960, 540)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.size = size
	add_child(shade)
	_add_label("You died", 150, 44)
	damage_label = _add_label("Damage dealt: %d" % damage, 230, 22)
	relics_label = IconText.label(Rect2(0, 265, 960, 34), 22)
	IconText.set_text(relics_label, "+%d {relic}" % relics)
	add_child(relics_label)
	respawn_button = Button.new()
	respawn_button.text = "Respawn"
	respawn_button.focus_mode = Control.FOCUS_NONE
	respawn_button.position = Vector2(380, 330)
	respawn_button.size = Vector2(200, 60)
	respawn_button.pressed.connect(func() -> void: respawn_requested.emit())
	add_child(respawn_button)


func _process(delta: float) -> void:
	age += delta


func _unhandled_key_input(event: InputEvent) -> void:
	if age < KEY_DELAY or is_queued_for_deletion() or not event.pressed or event.echo:
		return
	if event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		respawn_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and age >= KEY_DELAY \
			and not is_queued_for_deletion() and KeyBindings.matches("attack", event):
		respawn_requested.emit()


func _add_label(text: String, y: float, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(0, y)
	label.size = Vector2(960, font_size + 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	add_child(label)
	return label
