extends Node
## The game's sounds. The rules call Sound.play("name") wherever something would
## be heard; the node the game adds turns that into audio. With no node, as in
## most tests, the call is only noted.

const Haptics := preload("res://scripts/haptics.gd")
const FOLDER := "res://assets/sounds/"
const SETTINGS_PATH := "user://settings.cfg"
const VOICES := 12
## Voices kept for warnings, so that no crowd of other sounds can drown one.
const WARNING_VOICES := 4
## The same sound is not started again sooner than this, in seconds.
const MIN_GAP := 0.05
const GAPS := {"heal": 0.6, "spirit_strike": 0.12, "slime_puddle": 0.4}
## These go round for as long as they are asked for.
const LOOPS: Array[String] = ["burn_loop", "serpent_maelstrom", "instant_death"]
## In decibels; a sound not listed plays as recorded.
const LEVELS := {
	"whip": -6.0, "whip_hit": -4.0, "dash": -6.0, "step_stone": -16.0,
	"step_leaves": -14.0, "step_planks": -16.0, "spirit_strike": -12.0, "heal": -8.0,
	"power_ready": -10.0, "menu_move": -10.0, "menu_confirm": -8.0, "heartbeat": 0.0,
	"burn_loop": -16.0, "demon_burn": -8.0, "serpent_maelstrom": -8.0, "instant_death": -10.0,
}
## The volume setting goes round these.
const VOLUMES: Array[float] = [1.0, 0.75, 0.5, 0.25, 0.0]

## What has been played lately, newest last.
static var heard: Array[String] = []
static var current: Node
static var volume := 1.0

var settings_path := SETTINGS_PATH
## The loops now going, by name.
var loops := {}
var _voices: Array[AudioStreamPlayer] = []
var _warnings: Array[AudioStreamPlayer] = []
var _last := {}
var _next := 0
var _next_warning := 0


static func play(sound: String) -> void:
	heard.append(sound)
	if heard.size() > 200:
		heard.remove_at(0)
	Haptics.on_sound(sound)
	if is_instance_valid(current):
		current._start(sound)


static func stream(sound: String) -> AudioStreamWAV:
	return load(FOLDER + sound + ".wav")


## The next setting down, and round to full again.
static func next_volume(from: float) -> float:
	for step in VOLUMES:
		if step < from - 0.001:
			return step
	return VOLUMES[0]


static func volume_text() -> String:
	return "Sound: off" if volume == 0.0 else "Sound: %d%%" % roundi(volume * 100)


func _enter_tree() -> void:
	current = self
	load_volume()
	Haptics.load_setting(settings_path)


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	for i in VOICES + WARNING_VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		(_voices if i < VOICES else _warnings).append(voice)


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	_apply()
	var file := ConfigFile.new()
	# Other settings live in the same file.
	file.load(settings_path)
	file.set_value("sound", "volume", volume)
	file.save(settings_path)


## Kept apart from the save, so that starting over does not turn the sound back up.
func load_volume() -> void:
	var file := ConfigFile.new()
	var value: Variant = 1.0
	if file.load(settings_path) == OK:
		value = file.get_value("sound", "volume", 1.0)
	volume = clampf(value, 0.0, 1.0) if value is float else 1.0
	_apply()


func _apply() -> void:
	AudioServer.set_bus_mute(0, volume == 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))


## Starts the loops named that are not yet going, and stops all the others.
func set_loops(wanted: Array) -> void:
	for sound: String in loops.keys():
		if sound not in wanted:
			loops[sound].queue_free()
			loops.erase(sound)
	for sound: String in wanted:
		if loops.has(sound):
			continue
		var player := AudioStreamPlayer.new()
		var wave := stream(sound)
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_end = int(wave.get_length() * wave.mix_rate)
		player.stream = wave
		player.volume_db = LEVELS.get(sound, 0.0)
		add_child(player)
		player.play()
		loops[sound] = player


func _start(sound: String) -> void:
	if _voices.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - _last.get(sound, -100000) < GAPS.get(sound, MIN_GAP) * 1000.0:
		return
	_last[sound] = now
	var warning := sound.begins_with("warn_")
	var pool: Array[AudioStreamPlayer] = _warnings if warning else _voices
	# A free voice, else the one that has been going longest.
	var from := _next_warning if warning else _next
	var voice: AudioStreamPlayer = pool[from % pool.size()]
	for other in pool:
		if not other.playing:
			voice = other
			break
	if warning:
		_next_warning += 1
	else:
		_next += 1
	voice.stream = stream(sound)
	voice.volume_db = LEVELS.get(sound, 0.0)
	voice.play()
