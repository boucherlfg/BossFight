extends RefCounted
## One head of the drowned serpent and its own fight: its health and its attacks.
## It stays under water until its turn, surfaces, strikes and sinks again. It acts on the arena it is given (the player, the spirit, the floor)
## and only announces its death; the serpent's arena decides what that means.

signal died

enum Strike { LUNGE, TAIL, WAVE, MAELSTROM }

const Sound := preload("res://scripts/sound.gd")
const Health := preload("res://scripts/health.gd")

const MAX_HEALTH := 60000
const RADIUS := 34.0
const LINGER := 2.0
const RISE_TIME := 0.45
const SINK_TIME := 0.45
## A lunge: the dart out at the end of its warning, the bite, and the way home.
const DART_TIME := 0.14
const HOLD_TIME := 0.2
const RETURN_TIME := 0.4
const LUNGE_RADIUS := 60.0
const LUNGE_WINDUP := 0.9
const LUNGE_DAMAGE := 80
const TAIL_WIDTH := 70.0
const TAIL_WINDUP := 1.1
const TAIL_DAMAGE := 90
## The fallen tail lies there, solid, for this long.
const TAIL_STAY := 3.5
## How near its middle line a player's center can get.
const TAIL_SOLID := 36.0
const WAVE_WINDUP := 1.0
const WAVE_SPEED := 330.0
const WAVE_GAP := 90.0
const WAVE_DAMAGE := 70
## How far ahead of the wave's middle it shoves whoever it caught.
const WAVE_FRONT := 16.0
const PULL_WINDUP := 0.8
const PULL_TIME := 3.0
const PULL_SPEED := 150.0
const BITE_RADIUS := 75.0
const BITE_DAMAGE := 30
const BITE_EVERY := 0.6

const WARNINGS := {Strike.LUNGE: "warn_bite", Strike.TAIL: "warn_tail",
	Strike.WAVE: "warn_wave", Strike.MAELSTROM: "warn_maelstrom"}
## The maelstrom is heard for as long as it pulls.
const STRIKES := {Strike.LUNGE: "serpent_lunge", Strike.TAIL: "serpent_tail",
	Strike.WAVE: "serpent_wave"}

var health := Health.new(MAX_HEALTH)
## Where around the rim it surfaces, in degrees.
var spot: int
## Its place at the water's edge, and where the head is now.
var base: Vector2
var pos: Vector2
## "hidden", "rise", "windup", "active", "linger", "sink" or "dead".
var state := "hidden"
var left := 0.0
## How long the current state lasts in all.
var span := 0.0
## Which way it looks, 1 right or -1 left. Settled as it attacks, so it never
## flips half way through a lunge.
var facing := 1.0
var attack := Strike.LUNGE
## The lunge's mark, one end of the tail, or the middle of the wave's gap.
var at := Vector2.ZERO
## The other end of the tail.
var to := Vector2.ZERO
var wave_x := 0.0
var wave_dir := 1.0
var bite := 0.0
## This wave has already hurt the player.
var soaked := false
## This attack is a decoy's.
var at_decoy := false


func _init(start_spot: int) -> void:
	spot = start_spot
	health.died.connect(_die)


## Above the water, where it can be seen and hit.
func is_hittable() -> bool:
	return state != "hidden" and state != "sink" and state != "dead"


## Back under, for when the fight stops.
func calm() -> void:
	if state != "dead":
		state = "hidden"


## Rears up where it is, attacking nothing.
func roar(time: float, arena: Node2D) -> void:
	attack = Strike.LUNGE
	at = arena.rim(spot)
	_enter("linger", time)
	place(arena)
	facing = _toward(arena.FLOOR_AT.x)


## Surfaces to make one attack.
func start(kind: Strike, arena: Node2D) -> void:
	attack = kind
	at_decoy = arena.take_turn()
	Sound.play("serpent_surface")
	_enter("rise", RISE_TIME / arena._haste())
	place(arena)
	facing = _toward(arena.FLOOR_AT.x)


func _enter(next: String, time: float) -> void:
	state = next
	left = time
	span = time


func _toward(x: float) -> float:
	return 1.0 if x >= base.x else -1.0


## Takes aim; the warning shows until the strike.
func _wind_up(arena: Node2D) -> void:
	var time := 0.0
	# Other heads have had their turns since this one surfaced.
	arena.decoy_turn = at_decoy
	match attack:
		Strike.LUNGE:
			time = LUNGE_WINDUP
			at = arena._clamp_to_arena(arena.target(), RADIUS)
			if absf(at.x - base.x) > 20.0:
				facing = _toward(at.x)
		Strike.TAIL:
			time = TAIL_WINDUP
			var along := Vector2.from_angle(arena.rng.randf_range(0.0, PI))
			at = arena.target() - along * 500.0
			to = arena.target() + along * 500.0
		Strike.WAVE:
			time = WAVE_WINDUP
			soaked = false
			var middle: Vector2 = arena.FLOOR_AT
			var radii: Vector2 = arena.FLOOR_RADII * arena.dry
			wave_dir = 1.0 if base.x <= middle.x else -1.0
			wave_x = middle.x - wave_dir * radii.x
			# The gap is always within a short run of the player.
			at = Vector2(wave_x, clampf(arena.player_position.y + arena.rng.randf_range(-90.0, 90.0),
				middle.y - radii.y * 0.6, middle.y + radii.y * 0.6))
			# It means to take the decoy that has its attention: no gap there.
			if arena.aims_at_decoy() and absf(arena.spirit.pos.y - at.y) <= WAVE_GAP / 2:
				var aside := WAVE_GAP / 2 + 20.0
				at.y = arena.spirit.pos.y + (aside if arena.spirit.pos.y < middle.y else -aside)
		Strike.MAELSTROM:
			time = PULL_WINDUP
			bite = 0.0
	Sound.play(WARNINGS[attack])
	_enter("windup", time / arena._haste())


## A fallen tail is in the way.
func is_solid() -> bool:
	return attack == Strike.TAIL and state == "linger"


## Whether a lunge or tail slam would hit a body at this point.
func covers(point: Vector2, player_radius: float) -> bool:
	if attack == Strike.LUNGE:
		return point.distance_to(at) <= LUNGE_RADIUS
	var closest := Geometry2D.get_closest_point_to_segment(point, at, to)
	return point.distance_to(closest) <= TAIL_WIDTH / 2 + player_radius / 2


func step(delta: float, arena: Node2D) -> void:
	if state == "dead" or state == "hidden":
		return
	left -= delta
	match state:
		"rise":
			if left <= 0.0:
				_wind_up(arena)
		"windup":
			if left <= 0.0:
				_land(arena)
		"active":
			if attack == Strike.WAVE:
				_sweep_wave(delta, arena)
			else:
				_pull(delta, arena)
		"linger":
			if left <= 0.0:
				_enter("sink", SINK_TIME / arena._haste())
				Sound.play("serpent_surface")
		"sink":
			if left <= 0.0:
				state = "hidden"
	place(arena)


## Holds to the water's edge, which the tide moves. A lunge darts out from
## there and draws back.
func place(arena: Node2D) -> void:
	if state == "dead":
		return
	base = arena.rim(spot)
	pos = base
	if attack != Strike.LUNGE:
		return
	var mark: Vector2 = arena._clamp_to_arena(at, RADIUS)
	if state == "windup" and left < DART_TIME:
		pos = base.lerp(mark, clampf(1.0 - left / DART_TIME, 0.0, 1.0))
	elif state == "linger":
		var back := clampf((span - left - HOLD_TIME) / RETURN_TIME, 0.0, 1.0)
		pos = mark.lerp(base, smoothstep(0.0, 1.0, back))


func _linger(time: float, arena: Node2D) -> void:
	_enter("linger", time / arena._haste())
	arena._open_weak_point()


func _land(arena: Node2D) -> void:
	if STRIKES.has(attack):
		Sound.play(STRIKES[attack])
	match attack:
		Strike.WAVE:
			_enter("active", 0.0)
		Strike.MAELSTROM:
			_enter("active", PULL_TIME)
		_:
			arena._check_perfect_roll(covers(arena._roll_from, arena.PLAYER_RADIUS),
				covers(arena.player_position, arena.PLAYER_RADIUS))
			var lunge := attack == Strike.LUNGE
			if covers(arena.player_position, arena.PLAYER_RADIUS):
				arena.hurt_player(arena._strength(LUNGE_DAMAGE if lunge else TAIL_DAMAGE))
			for ghost: Dictionary in arena.spirits.duplicate():
				if covers(ghost.pos, arena.PLAYER_RADIUS):
					arena._hit_spirit(ghost)
			# A parting gift can take this very head.
			if state == "dead" or arena.is_over():
				return
			var struck := at if lunge else (at + to) / 2
			arena._add_effect("slam", struck, struck)
			_linger(LINGER if lunge else TAIL_STAY, arena)


func _sweep_wave(delta: float, arena: Node2D) -> void:
	var before := wave_x
	wave_x += wave_dir * WAVE_SPEED * arena._haste() * delta
	var passes := func(x: float) -> bool:
		return (x - before) * wave_dir > 0.0 and (wave_x - x) * wave_dir >= 0.0
	var caught := func(point: Vector2) -> bool:
		return passes.call(point.x) and absf(point.y - at.y) > WAVE_GAP / 2
	_shove(WAVE_SPEED * arena._haste() * delta, arena)
	for ghost: Dictionary in arena.spirits.duplicate():
		if caught.call(ghost.pos):
			arena._hit_spirit(ghost)
	if state != "dead" and (wave_x - arena.FLOOR_AT.x) * wave_dir > arena.FLOOR_RADII.x * arena.dry:
		_linger(LINGER, arena)


## Carries the player along, unless they are in the gap or rolling through.
func _shove(travel: float, arena: Node2D) -> void:
	var player: Vector2 = arena.player_position
	var ahead := (player.x - wave_x) * wave_dir
	if ahead > WAVE_FRONT or ahead < -WAVE_FRONT - travel \
			or absf(player.y - at.y) <= WAVE_GAP / 2 or arena.dash_time > 0.0:
		return
	# Sure footing gives ground more slowly, letting the wave pass over.
	var carried := Vector2(wave_x + wave_dir * WAVE_FRONT, player.y)
	arena.player_position = arena._clamp_to_arena(
		player.lerp(carried, 1.0 - arena.stats.footing), arena.PLAYER_RADIUS)
	if not soaked:
		soaked = true
		arena.hurt_player(arena._strength(WAVE_DAMAGE))


func _pull(delta: float, arena: Node2D) -> void:
	arena.player_position = arena._clamp_to_arena(arena.player_position.move_toward(
		pos, PULL_SPEED * (1.0 - arena.stats.footing) * delta), arena.PLAYER_RADIUS)
	# Decoys are dragged in and bitten too.
	for ghost: Dictionary in arena.spirits:
		ghost.pos = arena._clamp_to_arena(ghost.pos.move_toward(pos, PULL_SPEED * delta),
			arena.PLAYER_RADIUS)
	bite -= delta
	if bite <= 0.0:
		var within: Array = arena.spirits.filter(func(g: Dictionary) -> bool:
			return g.pos.distance_to(pos) <= BITE_RADIUS)
		var reached: bool = arena.player_position.distance_to(pos) <= BITE_RADIUS
		if reached or not within.is_empty():
			bite = BITE_EVERY
		for ghost: Dictionary in within:
			arena._hit_spirit(ghost)
		if reached:
			arena.hurt_player(arena._strength(BITE_DAMAGE))
	if state != "dead" and left <= 0.0:
		_linger(LINGER, arena)


func _die() -> void:
	state = "dead"
	died.emit()
