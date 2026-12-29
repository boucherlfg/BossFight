extends Node2D
## On-screen controls, shown on touch devices. The left half of the screen is a
## movement stick that appears where the finger lands. Attack (held), dash and
## give up are buttons. Every finger is tracked on its own.
## Outside fights the attack button becomes the talk button.

const STICK_RADIUS := 70.0
const DEAD_ZONE := 0.2
const MOVE_HOME := Vector2(130, 410)
const ATTACK_CENTER := Vector2(840, 420)
const ATTACK_RADIUS := 75.0
const DASH_CENTER := Vector2(890, 270)
const DASH_RADIUS := 48.0
const GIVE_UP := Rect2(340, 12, 90, 40)

var dash_unlocked := false
var action_label := "ATTACK"
var action_shown := true
var give_up_shown := true
var _action_tapped := false
var move_finger := -1
var attack_finger := -1
var _move_origin := MOVE_HOME
var _move_position := MOVE_HOME
var _dash_pressed := false
var _give_up_pressed := false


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


## True once per tap on the dash button.
func take_dash() -> bool:
	var pressed := _dash_pressed
	_dash_pressed = false
	return pressed


## True once per tap on the give up button.
func take_give_up() -> bool:
	var pressed := _give_up_pressed
	_give_up_pressed = false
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
	if give_up_shown and GIVE_UP.has_point(at):
		_give_up_pressed = true
	elif dash_unlocked and at.distance_to(DASH_CENTER) <= DASH_RADIUS:
		_dash_pressed = true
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
		var alpha := 0.55 if is_attacking() else 0.25
		draw_circle(ATTACK_CENTER, ATTACK_RADIUS, Color(1.0, 0.5, 0.3, alpha))
		_draw_label(action_label, ATTACK_CENTER + Vector2(0, 6))
	if dash_unlocked:
		draw_circle(DASH_CENTER, DASH_RADIUS, Color(1, 1, 1, 0.2))
		_draw_label("ROLL", DASH_CENTER + Vector2(0, 6))
	if give_up_shown:
		draw_rect(GIVE_UP, Color(1, 1, 1, 0.15))
		_draw_label("Give up", GIVE_UP.get_center() + Vector2(0, 6))
	var window := DisplayServer.window_get_size()
	if window.x < window.y:
		_draw_label("Turn your phone sideways", Vector2(480, 140), 48)


func _draw_stick(origin: Vector2, at: Vector2, color: Color) -> void:
	draw_circle(origin, STICK_RADIUS, Color(color, 0.18))
	draw_circle(origin + (at - origin).limit_length(STICK_RADIUS), 30, Color(color, 0.5))


func _draw_label(text: String, center: Vector2, size: int = 18) -> void:
	draw_string(ThemeDB.fallback_font, center - Vector2(300, 0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 600, size)
