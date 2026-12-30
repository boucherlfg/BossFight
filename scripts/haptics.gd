extends RefCounted
## Buzzes a phone on the moments that matter. It listens to the sounds: every
## Sound.play passes through here, and the few named below are also felt. Sound
## turned off does not stop it; it has its own setting.

const SECTION := "vibration"
## How long each one buzzes, in milliseconds. A sound not listed is not felt.
const EVENTS := {
	"hurt": 60, "shield": 30, "revive": 200, "death": 400, "boss_death": 300,
	"transform": 200, "perfect_dash": 30, "core_pickup": 80, "upgrade": 25,
	"demon_collapse": 150, "demon_stagger": 100, "serpent_tide": 150,
}

static var enabled := true
## What has been felt lately, newest last.
static var felt: Array[int] = []


static func on_sound(sound: String) -> void:
	if not enabled or not EVENTS.has(sound):
		return
	felt.append(EVENTS[sound])
	if felt.size() > 50:
		felt.remove_at(0)
	# Does nothing on a device, or in a browser, that cannot vibrate.
	Input.vibrate_handheld(EVENTS[sound])


static func text() -> String:
	return "Vibration: on" if enabled else "Vibration: off"


## Shares the settings file with the volume, so the rest of it is kept.
static func set_enabled(on: bool, path: String) -> void:
	enabled = on
	var file := ConfigFile.new()
	file.load(path)
	file.set_value(SECTION, "enabled", on)
	file.save(path)


static func load_setting(path: String) -> void:
	var file := ConfigFile.new()
	var value: Variant = true
	if file.load(path) == OK:
		value = file.get_value(SECTION, "enabled", true)
	enabled = value if value is bool else true
