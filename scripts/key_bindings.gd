extends RefCounted
## Which keys drive which action. Kept apart from the save, so that resetting
## progression leaves the keys alone.

const ACTIONS := {
	"up": "Move up", "down": "Move down", "left": "Move left", "right": "Move right",
	"attack": "Attack / Talk", "roll": "Roll", "power": "Power", "give_up": "Give up",
	"menu": "Menu", "fullscreen": "Full screen",
}
const DEFAULTS := {
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"attack": [KEY_SPACE], "roll": [KEY_SHIFT], "power": [KEY_E], "give_up": [KEY_R],
	"menu": [KEY_P], "fullscreen": [KEY_F],
}

static var path := "user://keys.json"
## Only the actions that were changed: action to an array of physical keycodes.
static var overrides := {}


static func keys_for(action: String) -> Array:
	return overrides.get(action, DEFAULTS[action])


static func is_pressed(action: String) -> bool:
	for key: int in keys_for(action):
		if Input.is_physical_key_pressed(key as Key):
			return true
	return false


static func matches(action: String, event: InputEvent) -> bool:
	return event is InputEventKey and keys_for(action).has(event.physical_keycode)


## Gives the action this key alone. An action that loses its only key takes the
## one this action had.
static func bind(action: String, key: int) -> void:
	var previous: int = keys_for(action)[0]
	for other: String in ACTIONS:
		if other == action or not keys_for(other).has(key):
			continue
		var rest := keys_for(other).duplicate()
		rest.erase(key)
		overrides[other] = rest if not rest.is_empty() else [previous]
	overrides[action] = [key]


static func restore_defaults() -> void:
	overrides.clear()


static func label(action: String) -> String:
	var names: Array = keys_for(action).map(
		func(key: int) -> String: return OS.get_keycode_string(key as Key))
	return " / ".join(PackedStringArray(names))


static func save() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(overrides))


static func load_saved() -> void:
	overrides.clear()
	if not FileAccess.file_exists(path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return
	for action: String in ACTIONS:
		var saved: Variant = data.get(action)
		if saved is Array and not saved.is_empty():
			overrides[action] = saved.map(func(key: Variant) -> int: return int(key))
