extends RefCounted
## Which keys and controller buttons drive which action. The menu lists them.

const ACTIONS := {
	"up": "Move up", "down": "Move down", "left": "Move left", "right": "Move right",
	"attack": "Attack / Talk", "roll": "Dash", "power": "First power", "power2": "Second power", "give_up": "Give up",
	"menu": "Menu", "skills": "Skill tree (at camp)", "fullscreen": "Full screen",
}
const KEYS := {
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"attack": [KEY_SPACE], "roll": [KEY_SHIFT], "power": [KEY_1, KEY_KP_1], "power2": [KEY_2, KEY_KP_2], "give_up": [KEY_R],
	"menu": [KEY_ESCAPE], "skills": [KEY_K], "fullscreen": [KEY_F8],
}
## Controller buttons. Moving is the left stick's job, as the D-pad casts powers.
const PAD := {
	"attack": JOY_BUTTON_A, "roll": JOY_BUTTON_B, "power": JOY_BUTTON_DPAD_LEFT,
	"power2": JOY_BUTTON_DPAD_RIGHT, "menu": JOY_BUTTON_START, "skills": JOY_BUTTON_BACK,
}
const PAD_LABELS := {
	"up": "left stick", "down": "left stick", "left": "left stick", "right": "left stick",
	"attack": "A / Cross", "roll": "B / Circle", "power": "D-pad left", "power2": "D-pad right",
	"menu": "Start", "skills": "Back / Share",
}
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
