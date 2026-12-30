extends Control
## The old man's skill tree: spend relics, then go back to camp. A skill appears
## once the one before it is bought, and every branch grows from the explorer at
## the top. The tree fits the screen's width and scrolls downwards: drag it, use
## the wheel or the movement keys. The title and the back button stay in place.

signal close_requested
signal purchased

const SkillTree := preload("res://scripts/skill_tree.gd")
const IconText := preload("res://scripts/icon_text.gd")
const KeyBindings := preload("res://scripts/key_bindings.gd")

## Grid cell (column, row) of every skill, row 0 being just under the explorer.
## A skill is always one row below the one it requires. Rows with nothing to show
## yet are closed up.
const LAYOUT := {
	# The core's powers, at the top once the guardian has fallen.
	"ember": Vector2i(0, 0), "gale": Vector2i(1, 0), "spirit": Vector2i(2, 0),
	"ember_burn": Vector2i(0, 1), "ember_quick": Vector2i(1, 1), "ember_trail": Vector2i(2, 1), "ember_burst": Vector2i(3, 1),
	"ember_deep": Vector2i(0, 2), "ember_wildfire": Vector2i(1, 2),
	"ember_cauterize": Vector2i(2, 2), "ember_kindling": Vector2i(3, 2),
	"gale_stun": Vector2i(0, 1), "gale_quiver": Vector2i(1, 1), "gale_multi": Vector2i(2, 1), "gale_focus": Vector2i(3, 1),
	"gale_exposed": Vector2i(0, 2), "gale_squall": Vector2i(1, 2),
	"gale_eye": Vector2i(2, 2), "gale_sharp": Vector2i(3, 2),
	"spirit_uses": Vector2i(0, 1), "spirit_quick": Vector2i(1, 1), "spirit_hp": Vector2i(2, 1), "spirit_damage": Vector2i(3, 1),
	"spirit_pace": Vector2i(0, 2), "spirit_kinship": Vector2i(1, 2),
	"spirit_siphon": Vector2i(2, 2), "spirit_gift": Vector2i(3, 2),
	# Offense.
	"crit_chance": Vector2i(0, 5), "crit_power": Vector2i(0, 6),
	"blade": Vector2i(1, 4), "haste": Vector2i(1, 5), "greed": Vector2i(1, 6),
	"razor": Vector2i(1, 7), "frenzy": Vector2i(1, 8),
	"crit_relics": Vector2i(0, 7), "combo_relics": Vector2i(3, 7),
	"combo_power": Vector2i(2, 6), "combo_max": Vector2i(2, 7), "combo_time": Vector2i(2, 8),
	# Survival.
	"stand_health": Vector2i(0, 10), "stand_damage": Vector2i(0, 11), "stand_resist": Vector2i(0, 12),
	"vitality": Vector2i(1, 9), "armor": Vector2i(1, 10),
	"bandage_hits": Vector2i(2, 10), "bandage_heal": Vector2i(2, 11),
	"grace": Vector2i(1, 11), "revive": Vector2i(1, 12),
	"hourglass": Vector2i(1, 13), "sandglass": Vector2i(1, 14), "appraiser": Vector2i(3, 13),
	"ward_block": Vector2i(2, 13), "ward_chance": Vector2i(2, 14),
	# Movement.
	"speed": Vector2i(1, 15), "dash": Vector2i(1, 16), "reach": Vector2i(1, 17),
	"weak_damage": Vector2i(1, 18), "weak_time": Vector2i(1, 19),
	"perfect_damage": Vector2i(0, 17), "perfect_window": Vector2i(0, 18),
	"dash_cooldown": Vector2i(2, 17), "dash_charges": Vector2i(2, 18), "dash_damage": Vector2i(2, 19),
}
const BUTTON_SIZE := Vector2(215, 84)
const SPACING := Vector2(235, 110)
## The part of the screen that shows the tree, between the title and BACK.
const VIEW := Rect2(0, 68, 960, 402)
const MARGIN := 20.0
## The trunk runs this far to the left of the leftmost skill.
const TRUNK_GAP := 18.0
## A press that moves further than this is a drag, not a purchase.
const DRAG_THRESHOLD := 10.0
const KEY_PAN := 80.0
const GOLD := Color(0.6, 0.5, 0.25)

var skill_tree: SkillTree
var buttons := {}
## The starting point of every branch. It is not a skill.
var root_button: Button
var back_button: Button
## Holds the buttons and links; panning moves it.
var canvas: Control
## Where the trunk runs; it moves as the tree is centred.
var trunk_x := 0.0
var _essence_label: RichTextLabel
## What is written on each skill's button.
var labels := {}
var _pressing := false
var _dragged := false
var _press_at := Vector2.ZERO
var _last_at := Vector2.ZERO


func _ready() -> void:
	size = Vector2(960, 540)
	var view := Control.new()
	view.position = VIEW.position
	view.size = VIEW.size
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_links)
	view.add_child(canvas)

	_add_label("\"What will you learn, child?\"  (drag to scroll)", 12)
	_essence_label = IconText.label(Rect2(0, 40, 960, 28), 16)
	add_child(_essence_label)

	root_button = _new_button()
	root_button.text = "The Explorer"
	root_button.disabled = true
	root_button.add_theme_stylebox_override("disabled", _box(Color(0.3, 0.2, 0.08), GOLD))
	root_button.add_theme_color_override("font_disabled_color", Color.WHITE)
	canvas.add_child(root_button)
	for id: String in SkillTree.SKILLS:
		_add_skill_button(id)

	back_button = Button.new()
	back_button.text = "BACK"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.position = Vector2(380, 478)
	back_button.size = Vector2(200, 50)
	back_button.pressed.connect(func() -> void: close_requested.emit())
	add_child(back_button)
	refresh()


## Places the skills that can be seen, skipping empty rows.
func _arrange() -> void:
	var rows: Array[int] = []
	for id: String in buttons:
		buttons[id].visible = skill_tree.is_available(id) and skill_tree.is_unlocked(id)
		if buttons[id].visible and not rows.has(_row(id)):
			rows.append(_row(id))
	rows.sort()
	root_button.position = cell_position(Vector2i(1, 0))
	for id: String in buttons:
		if buttons[id].visible:
			# Row 0 of the canvas belongs to the explorer.
			var cell := Vector2i(LAYOUT[id].x, rows.find(_row(id)) + 1)
			buttons[id].position = cell_position(cell)
	_center()
	# A control is only drawn while its own rectangle is on screen, so the canvas
	# must cover the whole tree for the links to stay visible while scrolling.
	canvas.size = Vector2(VIEW.size.x, content_rect().end.y + MARGIN)
	canvas.queue_redraw()


## The order of a skill's row. A second power, or the choice of one, sits with its
## upgrades below the first power's.
func _row(id: String) -> int:
	var first := skill_tree.core
	var second: bool = (SkillTree.CORES.has(id) and first != "" and id != first) \
		or (SkillTree.SKILLS[id].has("core") and SkillTree.SKILLS[id].core == skill_tree.second_core)
	return 23 + LAYOUT[id].y if second else LAYOUT[id].y * 10


## Slides what is visible to the middle of the screen, however wide it is.
func _center() -> void:
	var content := content_rect()
	var shift := Vector2(roundf((VIEW.size.x - content.size.x) / 2 - content.position.x), 0)
	root_button.position += shift
	for button: Button in buttons.values():
		button.position += shift
	trunk_x = content.position.x + shift.x - TRUNK_GAP


## Where a cell sits on the canvas, before centring and scrolling.
static func cell_position(cell: Vector2i) -> Vector2:
	return Vector2(0, MARGIN) + Vector2(cell) * SPACING


## The smallest rectangle around every visible button, on the canvas.
func content_rect() -> Rect2:
	var content := Rect2(root_button.position, BUTTON_SIZE)
	for button: Button in buttons.values():
		if not button.visible:
			continue
		var area := Rect2(button.position, BUTTON_SIZE)
		content = content.merge(area)
	return content


## Scrolls the tree, never further than what is needed to see its ends.
func scroll(by: float) -> void:
	var lowest := minf(VIEW.size.y - content_rect().end.y - MARGIN, 0.0)
	canvas.position.y = clampf(canvas.position.y + by, lowest, 0.0)


func _input(event: InputEvent) -> void:
	# Touches arrive as mouse events too. This runs before the buttons see them.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pressing = event.pressed and VIEW.has_point(event.position)
		if event.pressed:
			_dragged = false
			_press_at = event.position
			_last_at = event.position
	elif event is InputEventMouseMotion and _pressing:
		if not _dragged and event.position.distance_to(_press_at) > DRAG_THRESHOLD:
			_dragged = true
		if _dragged:
			scroll(event.position.y - _last_at.y)
			_last_at = event.position
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll(KEY_PAN / 2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll(-KEY_PAN / 2)
	elif event is InputEventPanGesture:
		scroll(-event.delta.y * 20.0)


func _unhandled_key_input(event: InputEvent) -> void:
	# A closed screen lasts until the end of the frame.
	if not event.pressed or is_queued_for_deletion():
		return
	if KeyBindings.matches("up", event):
		scroll(KEY_PAN)
	elif KeyBindings.matches("down", event):
		scroll(-KEY_PAN)
	elif event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE] and not event.echo:
		# The screen hears keys before the menu does: Escape stops here.
		get_viewport().set_input_as_handled()
		close_requested.emit()


func refresh() -> void:
	var held := "%d {relic}" % skill_tree.essence
	if skill_tree.cores() > 0:
		held += "    %d {core} (unlocks one power, for good)" % skill_tree.cores()
	IconText.set_text(_essence_label, held)
	for id: String in buttons:
		var skill: Dictionary = SkillTree.SKILLS[id]
		var price := "Maxed" if skill_tree.is_maxed(id) else "Cost: %d {relic}" % skill_tree.cost(id)
		if SkillTree.CORES.has(id):
			price = "Unlocked" if skill_tree.is_maxed(id) else "Cost: 1 {core}"
		IconText.set_text(labels[id], "%s %d/%d\n%s\n%s" % [
			skill.name, skill_tree.level(id), skill.max, skill_tree.description(id), price])
		# A two line description needs the button's full height.
		labels[id].position.y = 2 if skill_tree.description(id).contains("\n") else 10
		buttons[id].disabled = not skill_tree.can_buy(id)
		labels[id].modulate = Color(0.6, 0.6, 0.6) if buttons[id].disabled else Color.WHITE
	_arrange()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color.BLACK)


## The path from a skill's parent down to it. It only runs between rows and along
## the trunk on the left, so it never goes behind another skill.
func link_points(id: String) -> PackedVector2Array:
	var parent: String = SkillTree.SKILLS[id].requires
	var to: Vector2 = buttons[id].position + Vector2(BUTTON_SIZE.x / 2, 0)
	var middle := to.y - (SPACING.y - BUTTON_SIZE.y) / 2
	# A branch that starts further down is reached along the trunk.
	if parent == "" and buttons[id].position.y > root_button.position.y + SPACING.y:
		var side := root_button.position + Vector2(0, BUTTON_SIZE.y / 2)
		return PackedVector2Array(
			[side, Vector2(trunk_x, side.y), Vector2(trunk_x, middle), Vector2(to.x, middle), to])
	var above: Button = root_button if parent == "" else buttons[parent]
	var from := above.position + Vector2(BUTTON_SIZE.x / 2, BUTTON_SIZE.y)
	return PackedVector2Array([from, Vector2(from.x, middle), Vector2(to.x, middle), to])


func _draw_links() -> void:
	for id: String in buttons:
		if buttons[id].visible:
			canvas.draw_polyline(link_points(id), GOLD, 3)


func _add_label(text: String, y: float) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(0, y)
	label.size = Vector2(960, 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)
	return label


func _add_skill_button(id: String) -> void:
	var button := _new_button()
	button.pressed.connect(_buy.bind(id))
	canvas.add_child(button)
	buttons[id] = button
	# A button's own text cannot hold icons.
	var label := IconText.label(Rect2(0, 10, BUTTON_SIZE.x, BUTTON_SIZE.y - 10), 14)
	button.add_child(label)
	labels[id] = label


## Buttons are opaque in every state, unlike the default ones.
func _new_button() -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.size = BUTTON_SIZE
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", _box(Color(0.18, 0.17, 0.22), GOLD))
	button.add_theme_stylebox_override("hover", _box(Color(0.27, 0.25, 0.32), Color.WHITE))
	button.add_theme_stylebox_override("pressed", _box(Color(0.36, 0.3, 0.18), Color.WHITE))
	button.add_theme_stylebox_override("disabled", _box(Color(0.1, 0.1, 0.12), Color(0.35, 0.33, 0.28)))
	return button


static func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	return box


func _buy(id: String) -> void:
	if not _dragged and skill_tree.buy(id):
		var before: float = buttons[id].position.y
		refresh()
		# Keep the bought skill under the pointer when rows open up above it.
		scroll(before - buttons[id].position.y)
		purchased.emit()
