extends Control
## Between fights: spend essence, then fight again. One column per branch.

signal fight_requested
signal purchased

const SkillTree := preload("res://scripts/skill_tree.gd")
const Art := preload("res://scripts/art.gd")

var skill_tree: SkillTree
var summary := ""
var buttons := {}
var fight_button: Button
var _essence_label: Label


func _ready() -> void:
	size = Vector2(960, 540)
	_add_label(summary, 12)
	_essence_label = _add_label("", 40)

	var column := 0
	for id: String in SkillTree.SKILLS:
		if SkillTree.SKILLS[id].requires != "":
			continue
		var next := id
		var row := 0
		while next != "":
			_add_skill_button(next, Vector2(60 + column * 300, 90 + row * 120))
			if row > 0:
				var link := ColorRect.new()
				link.position = Vector2(179 + column * 300, 60 + row * 120)
				link.size = Vector2(2, 30)
				add_child(link)
			next = _child_of(next)
			row += 1
		column += 1

	fight_button = Button.new()
	fight_button.text = "FIGHT"
	fight_button.focus_mode = Control.FOCUS_NONE
	fight_button.position = Vector2(380, 460)
	fight_button.size = Vector2(200, 50)
	fight_button.pressed.connect(func() -> void: fight_requested.emit())
	add_child(fight_button)
	refresh()


func _draw() -> void:
	Art.temple(self, Rect2(20, 74, 920, 446), 0.0)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		fight_requested.emit()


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


func _child_of(parent: String) -> String:
	for id: String in SkillTree.SKILLS:
		if SkillTree.SKILLS[id].requires == parent:
			return id
	return ""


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
	button.size = Vector2(240, 90)
	button.pressed.connect(_buy.bind(id))
	add_child(button)
	buttons[id] = button


func _buy(id: String) -> void:
	if skill_tree.buy(id):
		refresh()
		purchased.emit()
