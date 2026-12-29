extends Control
## The old man's skill tree: spend relics, then go back to camp.

signal close_requested
signal purchased

const SkillTree := preload("res://scripts/skill_tree.gd")

## Grid cell (column, row) of every skill. Requirements are drawn as links.
const LAYOUT := {
	"blade": Vector2i(0, 0), "haste": Vector2i(0, 1), "greed": Vector2i(0, 2),
	"vitality": Vector2i(1, 0), "armor": Vector2i(1, 1), "revive": Vector2i(1, 2),
	"speed": Vector2i(2, 0), "dash": Vector2i(2, 1), "reach": Vector2i(2, 2),
	"dash_cooldown": Vector2i(3, 1), "dash_charges": Vector2i(3, 2), "dash_damage": Vector2i(3, 3),
	"ember_burn": Vector2i(4, 0), "ember_trail": Vector2i(4, 1), "ember_burst": Vector2i(4, 2),
	"gale_stun": Vector2i(4, 0), "gale_multi": Vector2i(4, 1), "gale_focus": Vector2i(4, 2),
	"spirit_uses": Vector2i(4, 0), "spirit_hp": Vector2i(4, 1), "spirit_damage": Vector2i(4, 2),
}
const BUTTON_SIZE := Vector2(180, 84)

var skill_tree: SkillTree
var buttons := {}
var back_button: Button
var _essence_label: Label


func _ready() -> void:
	size = Vector2(960, 540)
	_add_label("\"What will you learn, child?\"", 12)
	_essence_label = _add_label("", 40)

	for id: String in SkillTree.SKILLS:
		if skill_tree.is_available(id):
			_add_skill_button(id, cell_position(LAYOUT[id]))

	back_button = Button.new()
	back_button.text = "BACK"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.position = Vector2(380, 478)
	back_button.size = Vector2(200, 50)
	back_button.pressed.connect(func() -> void: close_requested.emit())
	add_child(back_button)
	refresh()


static func cell_position(cell: Vector2i) -> Vector2:
	return Vector2(10 + cell.x * 190, 72 + cell.y * 101)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color.BLACK)
	for id: String in SkillTree.SKILLS:
		var parent: String = SkillTree.SKILLS[id].requires
		if parent != "" and skill_tree.is_available(id):
			var from := cell_position(LAYOUT[parent]) + BUTTON_SIZE / 2
			var to := cell_position(LAYOUT[id]) + BUTTON_SIZE / 2
			draw_line(from, to, Color(0.6, 0.5, 0.25), 3)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		close_requested.emit()


func refresh() -> void:
	_essence_label.text = "Relics: %d" % skill_tree.essence
	for id: String in buttons:
		var skill: Dictionary = SkillTree.SKILLS[id]
		var price := "Maxed" if skill_tree.is_maxed(id) else "Cost: %d" % skill_tree.cost(id)
		if not skill_tree.is_unlocked(id):
			price = "Locked"
		buttons[id].text = "%s %d/%d\n%s\n%s" % [
			skill.name, skill_tree.level(id), skill.max, skill.text, price]
		buttons[id].disabled = not skill_tree.can_buy(id)


func _add_label(text: String, y: float) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(0, y)
	label.size = Vector2(960, 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)
	return label


func _add_skill_button(id: String, at: Vector2) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.position = at
	button.size = BUTTON_SIZE
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(_buy.bind(id))
	add_child(button)
	buttons[id] = button


func _buy(id: String) -> void:
	if skill_tree.buy(id):
		refresh()
		purchased.emit()
