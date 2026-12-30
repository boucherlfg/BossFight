extends RefCounted
## Which keys drive which action. The menu lists them.

const ACTIONS := {
	"up": "Move up", "down": "Move down", "left": "Move left", "right": "Move right",
	"attack": "Attack / Talk", "roll": "Dash", "power": "First power", "power2": "Second power", "give_up": "Give up",
	"menu": "Menu", "skills": "Skill tree (at camp)", "fullscreen": "Full screen",
}
const KEYS := {
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"attack": [KEY_SPACE], "roll": [KEY_SHIFT], "power": [KEY_1, KEY_KP_1], "power2": [KEY_2, KEY_KP_2], "give_up": [KEY_R],
	"menu": [KEY_ESCAPE, KEY_P], "skills": [KEY_K], "fullscreen": [KEY_F8],
}


static func is_pressed(action: String) -> bool:
	for key: int in KEYS[action]:
		if Input.is_physical_key_pressed(key as Key):
			return true
	return false


static func matches(action: String, event: InputEvent) -> bool:
	return event is InputEventKey and KEYS[action].has(event.physical_keycode)


static func label(action: String) -> String:
	var names: Array = KEYS[action].map(
		func(key: int) -> String: return OS.get_keycode_string(key as Key))
	return " / ".join(PackedStringArray(names))
