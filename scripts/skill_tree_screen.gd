extends Control
## The old man's skill tree: spend relics, then go back to camp. A skill appears
## once the one before it is bought, and every branch grows from the explorer at
## the top. The tree can be larger than the screen: drag it, use the wheel or the movement keys. The title
## and the back button stay in place.

signal close_requested
signal purchased

const SkillTree := preload("res://scripts/skill_tree.gd")

## Grid cell (column, row) of every skill. Requirements are drawn as links.
## Columns with nothing to show yet are closed up. A skill is always one row
## below the one it requires; row 0 here is just under the explorer.
const LAYOUT := {
	# Offense.
	"crit_chance": Vector2i(0, 1), "crit_power": Vector2i(0, 2),
	"blade": Vector2i(1, 0), "haste": Vector2i(1, 1), "greed": Vector2i(1, 2),
	"razor": Vector2i(1, 3), "frenzy": Vector2i(1, 4),
	"combo_power": Vector2i(2, 2), "combo_max": Vector2i(2, 3), "combo_time": Vector2i(2, 4),
	# Survival.
	"stand_health": Vector2i(3, 1), "stand_damage": Vector2i(3, 2), "stand_resist": Vector2i(3, 3),
	"vitality": Vector2i(4, 0), "armor": Vector2i(4, 1), "revive": Vector2i(4, 2),
	"hourglass": Vector2i(4, 3),
	"bandage_hits": Vector2i(5, 1), "bandage_heal": Vector2i(5, 2),
	"ward_block": Vector2i(5, 3), "ward_chance": Vector2i(5, 4),
	# Movement.
	"perfect_damage": Vector2i(6, 2), "perfect_window": Vector2i(6, 3),
	"speed": Vector2i(7, 0), "dash": Vector2i(7, 1), "reach": Vector2i(7, 2),
	"weak_damage": Vector2i(7, 3), "weak_time": Vector2i(7, 4),
	"dash_cooldown": Vector2i(8, 2), "dash_charges": Vector2i(8, 3), "dash_damage": Vector2i(8, 4),
	# The core's power.
	"ember_burn": Vector2i(9, 0), "ember_trail": Vector2i(9, 1), "ember_burst": Vector2i(9, 2),
	"gale_stun": Vector2i(9, 0), "gale_multi": Vector2i(9, 1), "gale_focus": Vector2i(9, 2),
	"spirit_uses": Vector2i(9, 0), "spirit_hp": Vector2i(9, 1), "spirit_damage": Vector2i(9, 2),
}
const BUTTON_SIZE := Vector2(215, 84)
const SPACING := Vector2(235, 110)
## The part of the screen that shows the tree, between the title and BACK.
const VIEW := Rect2(0, 68, 960, 402)
const MARGIN := 20.0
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
var _essence_label: Label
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

	_add_label("\"What will you learn, child?\"  (drag to look around)", 12)
	_essence_label = _add_label("", 40)

	root_button = _new_button()
	root_button.text = "The Explorer"
	root_button.disabled = true
	root_button.add_theme_stylebox_override("disabled", _box(Color(0.3, 0.2, 0.08), GOLD))
	root_button.add_theme_color_override("font_disabled_color", Color.WHITE)
	canvas.add_child(root_button)
	for id: String in SkillTree.SKILLS:
		if skill_tree.is_available(id):
			_add_skill_button(id)

	back_button = Button.new()
	back_button.text = "BACK"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.position = Vector2(380, 478)
	back_button.size = Vector2(200, 50)
	back_button.pressed.connect(func() -> void: close_requested.emit())
	add_child(back_button)
	refresh()
	# Open on the top of the tree.
	pan(Vector2(VIEW.size.x / 2 - (root_button.position.x + BUTTON_SIZE.x / 2), 0))


## Places the skills that can be seen, skipping empty columns.
func _arrange() -> void:
	var columns: Array[int] = []
	for id: String in buttons:
		buttons[id].visible = skill_tree.is_unlocked(id)
		if buttons[id].visible and not columns.has(LAYOUT[id].x):
			columns.append(LAYOUT[id].x)
	columns.sort()
	var roots: Array[float] = []
	for id: String in buttons:
		if buttons[id].visible:
			var cell := Vector2i(columns.find(LAYOUT[id].x), LAYOUT[id].y + 1)
			buttons[id].position = cell_position(cell)
			if SkillTree.SKILLS[id].requires == "":
				roots.append(buttons[id].position.x)
	roots.sort()
	root_button.position = Vector2((roots[0] + roots[-1]) / 2, MARGIN)
	# A control is only drawn while its own rectangle is on screen, so the canvas
	# must cover the whole tree for the links to stay visible while panning.
	canvas.size = content_rect().end + Vector2(MARGIN, MARGIN)
	canvas.queue_redraw()


## Where a cell sits on the canvas, before any panning.
static func cell_position(cell: Vector2i) -> Vector2:
	return Vector2(MARGIN, MARGIN) + Vector2(cell) * SPACING


## The smallest rectangle around every visible button, on the canvas.
func content_rect() -> Rect2:
	var content := Rect2(root_button.position, BUTTON_SIZE)
	for button: Button in buttons.values():
		if not button.visible:
			continue
		var area := Rect2(button.position, BUTTON_SIZE)
		content = content.merge(area)
	return content


## Moves the tree, never further than what is needed to see its edges.
func pan(by: Vector2) -> void:
	var content := content_rect()
	var lowest := (VIEW.size - content.end - Vector2(MARGIN, MARGIN)).min(Vector2.ZERO)
	var highest := (Vector2(MARGIN, MARGIN) - content.position).max(Vector2.ZERO)
	var moved := (canvas.position + by).clamp(lowest, highest)
	# A tree narrower than the screen stays in the middle.
	if content.size.x <= VIEW.size.x - MARGIN * 2:
		moved.x = (VIEW.size.x - content.size.x) / 2 - content.position.x
	canvas.position = moved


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
			pan(event.position - _last_at)
			_last_at = event.position
	elif event is InputEventMouseButton and event.pressed:
		var wheel := {
			MOUSE_BUTTON_WHEEL_UP: Vector2.DOWN, MOUSE_BUTTON_WHEEL_DOWN: Vector2.UP,
			MOUSE_BUTTON_WHEEL_LEFT: Vector2.RIGHT, MOUSE_BUTTON_WHEEL_RIGHT: Vector2.LEFT,
		}
		var step: Vector2 = wheel.get(event.button_index, Vector2.ZERO)
		if event.shift_pressed:
			step = Vector2(step.y, step.x)
		pan(step * KEY_PAN / 2)
	elif event is InputEventPanGesture:
		pan(-event.delta * 20.0)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed:
		return
	match event.physical_keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE:
			if not event.echo:
				close_requested.emit()
		KEY_LEFT, KEY_A:
			pan(Vector2(KEY_PAN, 0))
		KEY_RIGHT, KEY_D:
			pan(Vector2(-KEY_PAN, 0))
		KEY_UP, KEY_W:
			pan(Vector2(0, KEY_PAN))
		KEY_DOWN, KEY_S:
			pan(Vector2(0, -KEY_PAN))


func refresh() -> void:
	_essence_label.text = "Relics: %d" % skill_tree.essence
	for id: String in buttons:
		var skill: Dictionary = SkillTree.SKILLS[id]
		var price := "Maxed" if skill_tree.is_maxed(id) else "Cost: %d" % skill_tree.cost(id)
		buttons[id].text = "%s %d/%d\n%s\n%s" % [
			skill.name, skill_tree.level(id), skill.max, skill.text, price]
		buttons[id].disabled = not skill_tree.can_buy(id)
	_arrange()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color.BLACK)


## The path from a skill's parent down to it: it only runs between the rows, so
## it never goes behind another skill.
func link_points(id: String) -> PackedVector2Array:
	var parent: String = SkillTree.SKILLS[id].requires
	var above: Button = root_button if parent == "" else buttons[parent]
	var from := above.position + Vector2(BUTTON_SIZE.x / 2, BUTTON_SIZE.y)
	var to: Vector2 = buttons[id].position + Vector2(BUTTON_SIZE.x / 2, 0)
	var middle := to.y - (SPACING.y - BUTTON_SIZE.y) / 2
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
		var before: Vector2 = buttons[id].position
		refresh()
		# Keep the bought skill under the pointer when columns open up.
		pan(before - buttons[id].position)
		purchased.emit()
