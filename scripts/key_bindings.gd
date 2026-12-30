extends RefCounted
## Which keys and controller buttons drive which action. The menu lists them.

const ACTIONS := {
	"up": "Move up", "down": "Move down", "left": "Move left", "right": "Move right",
	"attack": "Attack / Talk", "roll": "Dash", "power": "First power", "power2": "Second power", "power3": "Third power", "give_up": "Give up",
	"menu": "Menu", "skills": "Skill tree (at camp)", "fullscreen": "Full screen",
}
const KEYS := {
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"attack": [KEY_SPACE], "roll": [KEY_SHIFT], "power": [KEY_1, KEY_KP_1], "power2": [KEY_2, KEY_KP_2], "power3": [KEY_3, KEY_KP_3], "give_up": [KEY_R],
	"menu": [KEY_ESCAPE], "skills": [KEY_K], "fullscreen": [KEY_F8],
}
## Controller buttons. The left stick moves too.
const PAD := {
	"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT,
	"right": JOY_BUTTON_DPAD_RIGHT, "attack": JOY_BUTTON_A, "power": JOY_BUTTON_X,
	"power2": JOY_BUTTON_B, "power3": JOY_BUTTON_Y, "menu": JOY_BUTTON_START, "skills": JOY_BUTTON_BACK,
}
## Actions on a trigger, which reads as an axis.
const PAD_AXES := {"roll": JOY_AXIS_TRIGGER_RIGHT}
const PAD_LABELS := {
	"up": "left stick / D-pad", "down": "left stick / D-pad", "left": "left stick / D-pad",
	"right": "left stick / D-pad", "attack": "A / Cross", "roll": "Right trigger",
	"power": "X / Square", "power2": "B / Circle", "power3": "Y / Triangle", "menu": "Start", "skills": "Back / Share",
}
## How far a trigger is pulled before it counts.
const PULLED := 0.5
## Stick movement smaller than this is drift.
const DEADZONE := 0.25


static func is_pressed(action: String) -> bool:
	for key: int in KEYS[action]:
		if Input.is_physical_key_pressed(key as Key):
			return true
	if PAD.has(action):
		for device in _pads():
			if Input.is_joy_button_pressed(device, PAD[action]):
				return true
	if PAD_AXES.has(action):
		for device in _pads():
			if Input.get_joy_axis(device, PAD_AXES[action]) > PULLED:
				return true
	return false


static func matches(action: String, event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		return PAD.has(action) and event.button_index == PAD[action]
	return event is InputEventKey and KEYS[action].has(event.physical_keycode)


## Where the left stick is pushed, or nothing inside the dead zone.
static func stick() -> Vector2:
	var furthest := Vector2.ZERO
	for device in _pads():
		var tilt := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		if tilt.length() > furthest.length():
			furthest = tilt
	return Vector2.ZERO if furthest.length() < DEADZONE else furthest.limit_length(1.0)


## The controllers plugged in, and always the first, which tests press.
static func _pads() -> Array[int]:
	var pads := Input.get_connected_joypads()
	if not pads.has(0):
		pads.append(0)
	return pads


static func label(action: String) -> String:
	var names: Array = KEYS[action].map(
		func(key: int) -> String: return OS.get_keycode_string(key as Key))
	return " / ".join(PackedStringArray(names))
