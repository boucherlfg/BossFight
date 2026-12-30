extends Control
## The old man's skill tree: spend relics, then go back to camp. A skill appears
## once the one before it is bought, and every branch grows out from the explorer
## in the middle. Drag to move around, or use the movement keys; zoom with the
## wheel, a pinch, the +/- buttons or keys.

signal close_requested
signal purchased

const SkillTree := preload("res://scripts/skill_tree.gd")
const IconText := preload("res://scripts/icon_text.gd")
const KeyBindings := preload("res://scripts/key_bindings.gd")

## Where the middle of every skill sits, the explorer being at the origin. The
## tree is a star: each branch and each power has an arm of its own, and no link
## crosses another or passes behind a skill.
const LAYOUT := {
	# Offense.
	"blade": Vector2(-407, -146), "haste": Vector2(-820, -318), "greed": Vector2(-1131, -355),
	"razor": Vector2(-1396, -304), "frenzy": Vector2(-1699, -316),
	"crit_chance": Vector2(-569, -337), "crit_power": Vector2(-726, -553),
	"crit_relics": Vector2(-963, -704), "combo_power": Vector2(-1011, -535),
	"combo_max": Vector2(-1218, -751), "combo_time": Vector2(-1436, -948),
	"combo_relics": Vector2(-1287, -607),
	"heavy": Vector2(-1967, -350),
	# Movement.
	"speed": Vector2(367, -161), "dash": Vector2(725, -349), "reach": Vector2(1057, -339),
	"weak_damage": Vector2(1296, -494), "weak_time": Vector2(1543, -623),
	"perfect_damage": Vector2(975, -458), "perfect_window": Vector2(1099, -707),
	"dash_cooldown": Vector2(862, -593), "dash_charges": Vector2(1018, -820),
	"dash_damage": Vector2(1168, -1075),
	"momentum": Vector2(637, -161),
	# Survival.
	"vitality": Vector2(8, 411), "armor": Vector2(257, 510), "stand_health": Vector2(129, 652),
	"stand_damage": Vector2(261, 916), "stand_resist": Vector2(330, 1193),
	"bandage_hits": Vector2(-77, 807), "bandage_heal": Vector2(39, 1037),
	"grace": Vector2(-150, 1182), "revive": Vector2(-230, 1519),
	"ward_block": Vector2(-260, 1820), "ward_chance": Vector2(-88, 2040),
	"hourglass": Vector2(-474, 1654), "sandglass": Vector2(-685, 1875),
	"appraiser": Vector2(-12, 1649),
	"knots": Vector2(340, 767), "gilded": Vector2(413, 1450),
	# Ember.
	"ember": Vector2(-401, 216), "ember_burn": Vector2(-677, 488),
	"ember_deep": Vector2(-933, 574), "ember_wildfire": Vector2(-881, 688),
	"ember_trail": Vector2(-704, 350), "ember_cauterize": Vector2(-966, 451),
	"ember_burst": Vector2(-690, 223), "ember_kindling": Vector2(-958, 331),
	"ember_quick": Vector2(-429, 457),
	# Gale.
	"gale": Vector2(-24, -362), "gale_stun": Vector2(-177, -624),
	"gale_exposed": Vector2(-18, -857), "gale_squall": Vector2(-279, -905),
	"gale_multi": Vector2(74, -684), "gale_eye": Vector2(226, -940),
	"gale_quiver": Vector2(239, -446), "gale_focus": Vector2(175, -570),
	"gale_sharp": Vector2(337, -780),
	# Spirit.
	"spirit": Vector2(450, 270), "spirit_quick": Vector2(752, 245),
	"spirit_uses": Vector2(816, 368), "spirit_pace": Vector2(1109, 395),
	"spirit_kinship": Vector2(1071, 527), "spirit_hp": Vector2(793, 515),
	"spirit_siphon": Vector2(1090, 642), "spirit_damage": Vector2(548, 547),
	"spirit_gift": Vector2(819, 648),
}
const BUTTON_SIZE := Vector2(215, 84)
## The part of the screen that shows the tree, between the title and BACK.
const VIEW := Rect2(0, 68, 960, 402)
## Kept free around the outermost skills on the canvas.
const MARGIN := 20.0
const MIN_ZOOM := 0.25
const MAX_ZOOM := 1.4
## The zoom the tree opens at is never further out than this, to stay readable.
const OPENING_ZOOM := 0.6
const ZOOM_STEP := 1.2
## A press that moves further than this is a drag, not a purchase.
const DRAG_THRESHOLD := 10.0
const KEY_PAN := 80.0
const GOLD := Color(0.6, 0.5, 0.25)

var skill_tree: SkillTree
var buttons := {}
## The starting point of every branch. It is not a skill.
var root_button: Button
var back_button: Button
## Holds the buttons and links; panning moves it and zooming scales it.
var canvas: Control
## The +/- buttons.
var zoom_in_button: Button
var zoom_out_button: Button
var _essence_label: RichTextLabel
## What is written on each skill's button.
var labels := {}
var _pressing := false
var _dragged := false
var _press_at := Vector2.ZERO
var _last_at := Vector2.ZERO
## Fingers on the screen, by index: two of them pinch.
var _fingers := {}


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

	_add_label("\"What will you learn, child?\"", 12)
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
	zoom_out_button = _new_zoom_button("-", 20, 1.0 / ZOOM_STEP)
	zoom_in_button = _new_zoom_button("+", 80, ZOOM_STEP)
	refresh()
	open_view()


func _new_zoom_button(text: String, x: float, factor: float) -> Button:
	var button := _new_button()
	button.text = text
	button.add_theme_font_size_override("font_size", 26)
	button.position = Vector2(x, 478)
	button.size = Vector2(50, 50)
	button.pressed.connect(func() -> void: zoom_at(VIEW.get_center(), factor))
	add_child(button)
	return button


## Shows the skills that can be seen. Each keeps its own place.
func _arrange() -> void:
	var extent := _extent()
	root_button.position = node_position(Vector2.ZERO)
	for id: String in buttons:
		buttons[id].visible = skill_tree.is_available(id) and skill_tree.is_unlocked(id)
		buttons[id].position = node_position(LAYOUT[id])
	# A control is only drawn while its own rectangle is on screen, so the canvas
	# must cover the whole tree for the links to stay visible while moving.
	canvas.size = extent.size
	canvas.queue_redraw()


## Around every place in the layout, whether or not it is shown.
static func _extent() -> Rect2:
	var extent := Rect2(-BUTTON_SIZE / 2, BUTTON_SIZE)
	for at: Vector2 in LAYOUT.values():
		extent = extent.merge(Rect2(at - BUTTON_SIZE / 2, BUTTON_SIZE))
	return extent.grow(MARGIN)


## Where the button of a skill centred there in the layout goes on the canvas.
static func node_position(at: Vector2) -> Vector2:
	return at - BUTTON_SIZE / 2 - _extent().position


## The smallest rectangle around every visible button, on the canvas.
func content_rect() -> Rect2:
	var content := Rect2(root_button.position, BUTTON_SIZE)
	for button: Button in buttons.values():
		if not button.visible:
			continue
		var area := Rect2(button.position, BUTTON_SIZE)
		content = content.merge(area)
	return content


func zoom() -> float:
	return canvas.scale.x


## Where a point of the canvas shows on screen.
func screen_point(on_canvas: Vector2) -> Vector2:
	return VIEW.position + canvas.position + on_canvas * zoom()


## Opens on all there is to see, or around the explorer once that is too much to
## stay readable.
func open_view() -> void:
	var content := content_rect()
	var fit := minf((VIEW.size.x - 2 * MARGIN) / content.size.x,
		(VIEW.size.y - 2 * MARGIN) / content.size.y)
	var middle := content.get_center()
	if fit < OPENING_ZOOM:
		middle = root_button.position + BUTTON_SIZE / 2
	var factor := clampf(fit, OPENING_ZOOM, 1.0)
	canvas.scale = Vector2(factor, factor)
	canvas.position = VIEW.size / 2 - middle * factor
	pan(Vector2.ZERO)


## Moves the tree. The middle of the screen never leaves what there is to see.
func pan(by: Vector2) -> void:
	var content := content_rect()
	var middle := (VIEW.size / 2 - canvas.position - by) / zoom()
	middle = middle.clamp(content.position, content.end)
	canvas.position = VIEW.size / 2 - middle * zoom()


## Zooms by a factor, keeping what is under this screen point where it is.
func zoom_at(point: Vector2, factor: float) -> void:
	var target := clampf(zoom() * factor, MIN_ZOOM, MAX_ZOOM)
	var local := point - VIEW.position
	var held := (local - canvas.position) / zoom()
	canvas.scale = Vector2(target, target)
	canvas.position = local - held * target
	pan(Vector2.ZERO)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = event.position
		else:
			_fingers.erase(event.index)
	elif event is InputEventScreenDrag:
		_pinch(event)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Touches arrive as mouse events too. This runs before the buttons see them.
		_pressing = event.pressed and VIEW.has_point(event.position)
		if event.pressed:
			_dragged = false
			_press_at = event.position
			_last_at = event.position
	elif event is InputEventMouseMotion and _pressing:
		if not _dragged and event.position.distance_to(_press_at) > DRAG_THRESHOLD:
			_dragged = true
		if _dragged:
			# Two fingers pinch instead.
			if _fingers.size() < 2:
				pan(event.position - _last_at)
			_last_at = event.position
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(event.position, ZOOM_STEP)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(event.position, 1.0 / ZOOM_STEP)
	elif event is InputEventPanGesture:
		pan(-event.delta * 20.0)
	elif event is InputEventMagnifyGesture:
		zoom_at(event.position, event.factor)


## Fingers moving apart zoom in, around the point between them, which they also
## carry along.
func _pinch(event: InputEventScreenDrag) -> void:
	if _fingers.size() != 2 or not _fingers.has(event.index):
		_fingers[event.index] = event.position
		return
	var other := Vector2.ZERO
	for index: int in _fingers:
		if index != event.index:
			other = _fingers[index]
	var before: Vector2 = _fingers[event.index]
	_fingers[event.index] = event.position
	_dragged = true
	var was := before.distance_to(other)
	if was > 1.0:
		zoom_at((before + other) / 2, event.position.distance_to(other) / was)
	pan((event.position - before) / 2)


func _unhandled_key_input(event: InputEvent) -> void:
	# A closed screen lasts until the end of the frame.
	if not event.pressed or is_queued_for_deletion():
		return
	if KeyBindings.matches("up", event):
		pan(Vector2(0, KEY_PAN))
	elif KeyBindings.matches("down", event):
		pan(Vector2(0, -KEY_PAN))
	elif KeyBindings.matches("left", event):
		pan(Vector2(KEY_PAN, 0))
	elif KeyBindings.matches("right", event):
		pan(Vector2(-KEY_PAN, 0))
	elif event.physical_keycode in [KEY_EQUAL, KEY_KP_ADD]:
		zoom_at(VIEW.get_center(), ZOOM_STEP)
	elif event.physical_keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
		zoom_at(VIEW.get_center(), 1.0 / ZOOM_STEP)
	elif event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE] and not event.echo:
		# The screen hears keys before the menu does: Escape stops here.
		get_viewport().set_input_as_handled()
		close_requested.emit()


func refresh() -> void:
	var held := "%d {relic}" % skill_tree.essence
	if skill_tree.cores() > 0:
		held += "    %d {core}" % skill_tree.cores()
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


## The straight line from the middle of a skill's parent to its own.
func link_points(id: String) -> PackedVector2Array:
	var parent: String = SkillTree.SKILLS[id].requires
	var above: Button = root_button if parent == "" else buttons[parent]
	return PackedVector2Array(
		[above.position + BUTTON_SIZE / 2, buttons[id].position + BUTTON_SIZE / 2])


func _draw_links() -> void:
	for id: String in buttons:
		if buttons[id].visible:
			var points := link_points(id)
			canvas.draw_line(points[0], points[1], GOLD, 4.0, true)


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
		refresh()
		purchased.emit()
