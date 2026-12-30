extends RefCounted
## Turns a controller's D-pad and left stick into single steps through a screen.

const DPAD := {
	JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN,
	JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT,
}
## The stick steps once past PUSH, and again only after falling back under REST.
const PUSH := 0.6
const REST := 0.3

var _held := {}


## The way this event steps, or zero.
func way(event: InputEvent) -> Vector2:
	if event is InputEventJoypadButton:
		return DPAD.get(event.button_index, Vector2.ZERO) if event.pressed else Vector2.ZERO
	if not event is InputEventJoypadMotion:
		return Vector2.ZERO
	var axis: int = event.axis
	if axis != JOY_AXIS_LEFT_X and axis != JOY_AXIS_LEFT_Y:
		return Vector2.ZERO
	var value: float = event.axis_value
	if absf(value) < REST:
		_held.erase(axis)
	elif absf(value) > PUSH and not _held.has(axis):
		_held[axis] = true
		return (Vector2.RIGHT if axis == JOY_AXIS_LEFT_X else Vector2.DOWN) * signf(value)
	return Vector2.ZERO
