extends Node2D
## On-screen controls, shown on touch devices. The left half of the screen is a
## movement stick that appears where the finger lands. Attack (held), dash and
## power are buttons. Every finger is tracked on its own.
## Outside fights the attack button becomes the talk button.

const STICK_RADIUS := 70.0
const DEAD_ZONE := 0.2
const MOVE_HOME := Vector2(130, 410)
const ATTACK_CENTER := Vector2(840, 420)
const ATTACK_RADIUS := 75.0
const DASH_CENTER := Vector2(890, 270)
const DASH_RADIUS := 48.0
const POWER_CENTER := Vector2(730, 330)
const POWER2_CENTER := Vector2(770, 222)
const POWER3_CENTER := Vector2(880, 150)

var dash_unlocked := false
var dash_ready := true
## Name of the core's power. The button only exists when it is not empty.
var power_label := ""
var power_ready := false
## How recharged the roll and the power are, like ready_fraction.
var dash_fraction := 1.0
var power_fraction := 1.0
## Rolls in hand, written on the button when more than one can be stored.
var dash_count := 0
## Uses left of a power that has a limit, or 0.
var power_count := 0
var _power_pressed := false
## The second core's power, with the same fields.
var power2_label := ""
var power2_ready := false
var power2_fraction := 1.0
var power2_count := 0
var _power2_pressed := false
## And the third's.
var power3_label := ""
var power3_ready := false
var power3_fraction := 1.0
var power3_count := 0
var _power3_pressed := false
var action_label := "ATTACK"
var action_shown := true
## How recharged the attack is, from 0 (just used) to 1 (ready).
var ready_fraction := 1.0
## Something is within reach of an attack.
var in_range := false
var _action_tapped := false
var move_finger := -1
var attack_finger := -1
var _move_origin := MOVE_HOME
var _move_position := MOVE_HOME
var _dash_pressed := false


func _ready() -> void:
	visible = DisplayServer.is_touchscreen_available()


func _input(event: InputEvent) -> void:
	handle(event)


func handle(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == move_finger:
			_move_position = event.position
	queue_redraw()


## Movement, from zero to full length. Zero inside the dead zone.
func direction() -> Vector2:
	var offset := (_move_position - _move_origin) / STICK_RADIUS
	if move_finger == -1 or offset.length() < DEAD_ZONE:
		return Vector2.ZERO
	return offset.limit_length(1.0)


func is_attacking() -> bool:
	return attack_finger != -1


## The abilities in hand and how recharged each is, for the icons in the corner.
func abilities() -> Array[Dictionary]:
	var list: Array[Dictionary] = [{"icon": "whip", "fraction": ready_fraction,
		"ready": ready_fraction >= 0.98, "count": 0}]
	if dash_unlocked:
		list.append({"icon": "roll", "fraction": dash_fraction, "ready": dash_ready,
			"count": dash_count})
	var icons := {"BURST": "ember", "GUST": "gale", "SPIRIT": "spirit"}
	if power_label != "":
		list.append({"icon": icons[power_label], "fraction": power_fraction,
			"ready": power_ready, "count": power_count})
	if power2_label != "":
		list.append({"icon": icons[power2_label], "fraction": power2_fraction,
			"ready": power2_ready, "count": power2_count})
	if power3_label != "":
		list.append({"icon": icons[power3_label], "fraction": power3_fraction,
			"ready": power3_ready, "count": power3_count})
	return list


## True once per tap on the dash button.
func take_dash() -> bool:
	var pressed := _dash_pressed
	_dash_pressed = false
	return pressed


## True once per tap on the power button.
func take_power() -> bool:
	var pressed := _power_pressed
	_power_pressed = false
	return pressed


## True once per tap on the second power button.
func take_power2() -> bool:
	var pressed := _power2_pressed
	_power2_pressed = false
	return pressed


## True once per tap on the third power button.
func take_power3() -> bool:
	var pressed := _power3_pressed
	_power3_pressed = false
	return pressed


## True once per tap on the attack button, however short.
func take_action_tap() -> bool:
	var tapped := _action_tapped
	_action_tapped = false
	return tapped


## Forgets every finger, for when releases may have been missed.
func reset() -> void:
	_release(move_finger)
	_release(attack_finger)
	_action_tapped = false


func _press(finger: int, at: Vector2) -> void:
	visible = true
	if dash_unlocked and at.distance_to(DASH_CENTER) <= DASH_RADIUS:
		_dash_pressed = true
	elif power_label != "" and at.distance_to(POWER_CENTER) <= DASH_RADIUS:
		_power_pressed = true
	elif power2_label != "" and at.distance_to(POWER2_CENTER) <= DASH_RADIUS:
		_power2_pressed = true
	elif power3_label != "" and at.distance_to(POWER3_CENTER) <= DASH_RADIUS:
		_power3_pressed = true
	elif action_shown and at.distance_to(ATTACK_CENTER) <= ATTACK_RADIUS:
		attack_finger = finger
		_action_tapped = true
	elif at.x < 480 and move_finger == -1:
		move_finger = finger
		_move_origin = at
		_move_position = at


func _release(finger: int) -> void:
	if finger == move_finger:
		move_finger = -1
		_move_origin = MOVE_HOME
		_move_position = MOVE_HOME
	elif finger == attack_finger:
		attack_finger = -1


func _draw() -> void:
	_draw_stick(_move_origin, _move_position, Color(0.3, 0.7, 1.0))
	if action_shown:
		draw_circle(ATTACK_CENTER, ATTACK_RADIUS, Color(1.0, 0.5, 0.3, 0.18))
		_draw_fill(ready_fraction, ATTACK_CENTER, ATTACK_RADIUS,
			Color(1.0, 0.5, 0.3, 0.7 if is_attacking() else 0.45))
		draw_arc(ATTACK_CENTER, ATTACK_RADIUS, 0, TAU, 48, Color(1.0, 0.7, 0.5, 0.7), 3)
		if in_range and action_label == "ATTACK":
			draw_arc(ATTACK_CENTER, ATTACK_RADIUS + 7.0, 0, TAU, 48, Color(1.0, 0.85, 0.3), 6)
		_draw_label(action_label, ATTACK_CENTER + Vector2(0, 6))
	if dash_unlocked:
		draw_circle(DASH_CENTER, DASH_RADIUS, Color(1, 1, 1, 0.08))
		_draw_fill(dash_fraction, DASH_CENTER, DASH_RADIUS,
			Color(1, 1, 1, 0.3 if dash_ready else 0.15))
		draw_arc(DASH_CENTER, DASH_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.6 if dash_ready else 0.2), 3)
		var label := "DASH" if dash_count < 2 else "DASH %d" % dash_count
		_draw_label(label, DASH_CENTER + Vector2(0, 6))
	if power_label != "":
		_draw_power(POWER_CENTER, power_label, power_fraction, power_ready)
	if power2_label != "":
		_draw_power(POWER2_CENTER, power2_label, power2_fraction, power2_ready)
	if power3_label != "":
		_draw_power(POWER3_CENTER, power3_label, power3_fraction, power3_ready)
	var window := DisplayServer.window_get_size()
	if window.x < window.y:
		_draw_label("Turn your phone sideways", Vector2(480, 140), 48)


func _draw_power(center: Vector2, label: String, fraction: float, ready: bool) -> void:
	draw_circle(center, DASH_RADIUS, Color(0.5, 0.9, 0.85, 0.1))
	_draw_fill(fraction, center, DASH_RADIUS, Color(0.5, 0.9, 0.85, 0.45 if ready else 0.2))
	draw_arc(center, DASH_RADIUS, 0, TAU, 48, Color(0.6, 1.0, 0.95, 0.7 if ready else 0.2), 3)
	_draw_label(label, center + Vector2(0, 6))


## The filled part of a button, as a polygon: the circle cut by a level that
## rises from the bottom as it recharges.
static func fill_points(fraction: float, center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	if fraction <= 0.02:
		return points
	var level := asin(clampf(1.0 - 2.0 * minf(fraction, 0.98), -1.0, 1.0))
	for i in 33:
		var angle := lerpf(level, PI - level, i / 32.0)
		points.append(center + Vector2.from_angle(angle) * radius)
	return points


func _draw_fill(fraction: float, center: Vector2, radius: float, color: Color) -> void:
	if fraction >= 0.98:
		draw_circle(center, radius, color)
		return
	var points := fill_points(fraction, center, radius)
	if not points.is_empty():
		draw_colored_polygon(points, color)


func _draw_stick(origin: Vector2, at: Vector2, color: Color) -> void:
	draw_circle(origin, STICK_RADIUS, Color(color, 0.18))
	draw_circle(origin + (at - origin).limit_length(STICK_RADIUS), 30, Color(color, 0.5))


func _draw_label(text: String, center: Vector2, size: int = 18) -> void:
	draw_string(ThemeDB.fallback_font, center - Vector2(300, 0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 600, size)
