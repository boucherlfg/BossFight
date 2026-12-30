extends Button
## Toggles full screen, by click, tap or the F8 key. Browsers only allow it from
## inside an input event, so never call toggle() from _process().

const KeyBindings := preload("res://scripts/key_bindings.gd")
const ICON := preload("res://assets/fullscreen.png")

## Replaceable so that tests can run without a real window.
var get_mode := func() -> int: return DisplayServer.window_get_mode()
var set_mode := func(mode: int) -> void: DisplayServer.window_set_mode(mode)


func _init() -> void:
	icon = ICON
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tooltip_text = "Full screen"
	focus_mode = Control.FOCUS_NONE
	# Bottom right corner of the 960 by 540 screen.
	position = Vector2(908, 488)
	size = Vector2(44, 44)
	pressed.connect(toggle)


func _ready() -> void:
	# iPhone browsers have no full screen for pages: hide a button that cannot work.
	if OS.has_feature("web"):
		visible = bool(JavaScriptBridge.eval("!!document.fullscreenEnabled"))


## Unhandled, so that the menu can capture this key while rebinding it.
func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and KeyBindings.matches("fullscreen", event):
		toggle()


func toggle() -> void:
	var is_full: bool = get_mode.call() in [
		DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	set_mode.call(DisplayServer.WINDOW_MODE_WINDOWED if is_full
		else DisplayServer.WINDOW_MODE_FULLSCREEN)
