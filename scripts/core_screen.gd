extends Control
## Shown once, when the guardian falls: the core is yours and a door opens.

signal entered

const Art := preload("res://scripts/art.gd")

var door_button: Button


func _ready() -> void:
	size = Vector2(960, 540)
	door_button = Button.new()
	door_button.text = "Step through the door"
	door_button.focus_mode = Control.FOCUS_NONE
	door_button.position = Vector2(355, 460)
	door_button.size = Vector2(250, 56)
	door_button.pressed.connect(func() -> void: entered.emit())
	add_child(door_button)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color.BLACK)
	Art.door(self, Vector2(480, 210))
	Art.core(self, Vector2(480, 340))
	_draw_line_of_text("You hold the guardian's core, and a door grinds open...", 390, 22)
	_draw_line_of_text("Bring the core to the old man.", 425, 18)


func _draw_line_of_text(text: String, y: float, font_size: int) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(0, y), text,
		HORIZONTAL_ALIGNMENT_CENTER, 960, font_size)
