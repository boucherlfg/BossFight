extends Control
## The guardian's core: choose one power for good, then the door opens.

signal chosen(core: String)
signal entered

const Art := preload("res://scripts/art.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")

var buttons := {}
var door_button: Button
var _core := ""


func _ready() -> void:
	size = Vector2(960, 540)
	var column := 0
	for core: String in SkillTree.CORES:
		var info: Dictionary = SkillTree.CORES[core]
		var button := _add_button("%s\n\n%s" % [info.name, info.text],
			Rect2(45 + column * 300, 250, 270, 150))
		button.pressed.connect(_choose.bind(core))
		buttons[core] = button
		column += 1
	door_button = _add_button("Step through the door", Rect2(355, 440, 250, 60))
	door_button.visible = false
	door_button.pressed.connect(func() -> void: entered.emit())


func _choose(core: String) -> void:
	if _core != "":
		return
	_core = core
	for button: Button in buttons.values():
		button.visible = false
	door_button.visible = true
	chosen.emit(core)
	queue_redraw()


func _add_button(text: String, area: Rect2) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.position = area.position
	button.size = area.size
	add_child(button)
	return button


func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color.BLACK)
	if _core == "":
		Art.core(self, Vector2(480, 130))
		_draw_line_of_text("The guardian's core pulses in your hand.", 200, 24)
		_draw_line_of_text("Choose one power. You cannot change it later.", 230, 18)
	else:
		Art.door(self, Vector2(480, 250))
		_draw_line_of_text("The core fades into you, and a door grinds open...", 400, 22)


func _draw_line_of_text(text: String, y: float, font_size: int) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(0, y), text,
		HORIZONTAL_ALIGNMENT_CENTER, 960, font_size)
