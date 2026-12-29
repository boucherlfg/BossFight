extends RefCounted
## One head of the drowned serpent and its own fight: its health, its attacks and
## its dive. It acts on the arena it is given (the player, the spirit, the floor)
## and only announces its death; the serpent's arena decides what that means.

signal died

enum Strike { LUNGE, TAIL, WAVE, MAELSTROM }

const Health := preload("res://scripts/health.gd")

const MAX_HEALTH := 40000
const RADIUS := 34.0
const LINGER := 2.0
## A head that lunged stays stuck in the floor for longer.
const STUCK := 3.0
const DIVE_TIME := 0.8
const LUNGE_RADIUS := 60.0
const LUNGE_WINDUP := 0.9
const LUNGE_DAMAGE := 80
const TAIL_WIDTH := 70.0
const TAIL_WINDUP := 1.1
const TAIL_DAMAGE := 90
const WAVE_WINDUP := 1.0
const WAVE_SPEED := 330.0
const WAVE_GAP := 90.0
const WAVE_DAMAGE := 70
const PULL_WINDUP := 0.8
const PULL_TIME := 3.0
const PULL_SPEED := 115.0
const BITE_RADIUS := 75.0
const BITE_DAMAGE := 30
const BITE_EVERY := 0.6

var health := Health.new(MAX_HEALTH)
## Where around the rim it surfaces, in degrees.
var spot: int
var pos: Vector2
## "idle", "windup", "active", "linger", "dive" or "dead".
var state := "idle"
var left := 0.0
var attack := Strike.LUNGE
## The lunge's mark, one end of the tail, or the middle of the wave's gap.
var at := Vector2.ZERO
## The other end of the tail.
var to := Vector2.ZERO
var wave_x := 0.0
var wave_dir := 1.0
var bite := 0.0
var _moved := false


func _init(start_spot: int) -> void:
	spot = start_spot
	health.died.connect(_die)


func is_hittable() -> bool:
	return state != "dive" and state != "dead"


## Attacking with something that sweeps the floor.
func is_sweeping() -> bool:
	return (state == "windup" or state == "active") \
		and (attack == Strike.WAVE or attack == Strike.MAELSTROM)


## Back to waiting, for when the fight stops.
func calm() -> void:
	if state != "dead":
		state = "idle"


## Begins one attack; its warning shows until it strikes.
func start(kind: Strike, arena: Node2D) -> void:
	attack = kind
	state = "windup"
	match kind:
		Strike.LUNGE:
			left = LUNGE_WINDUP
			at = arena._clamp_to_arena(arena.target(), RADIUS)
		Strike.TAIL:
			left = TAIL_WINDUP
			var along := Vector2.from_angle(arena.rng.randf_range(0.0, PI))
			at = arena.target() - along * 500.0
			to = arena.target() + along * 500.0
		Strike.WAVE:
			left = WAVE_WINDUP
			var middle: Vector2 = arena.FLOOR_AT
			var radii: Vector2 = arena.FLOOR_RADII * arena.dry
			wave_dir = 1.0 if pos.x <= middle.x else -1.0
			wave_x = middle.x - wave_dir * radii.x
			# The gap is always within a short run of the player.
			at = Vector2(wave_x, clampf(arena.target().y + arena.rng.randf_range(-90.0, 90.0),
				middle.y - radii.y * 0.6, middle.y + radii.y * 0.6))
		Strike.MAELSTROM:
			left = PULL_WINDUP
			bite = 0.0
	left /= arena._haste()


## Whether a lunge or tail slam would hit a body at this point.
func covers(point: Vector2, player_radius: float) -> bool:
	if attack == Strike.LUNGE:
		return point.distance_to(at) <= LUNGE_RADIUS
	var closest := Geometry2D.get_closest_point_to_segment(point, at, to)
	return point.distance_to(closest) <= TAIL_WIDTH / 2 + player_radius / 2


func step(delta: float, arena: Node2D) -> void:
	if state == "dead":
		return
	left -= delta
	match state:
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
				state = "dive"
				left = DIVE_TIME / arena._haste()
				_moved = false
		"dive":
			# It moves while it is under, half way through.
			if not _moved and left <= DIVE_TIME / arena._haste() / 2:
				_moved = true
				spot = arena.free_spot(self)
			if left <= 0.0:
				state = "idle"
	place(arena)


## Holds to the water's edge, which the tide moves, except when stuck in a lunge.
func place(arena: Node2D) -> void:
	if attack == Strike.LUNGE and state == "linger":
		pos = arena._clamp_to_arena(at, RADIUS)
	elif state != "dead":
		pos = arena.rim(spot)


func _linger(time: float, arena: Node2D) -> void:
	state = "linger"
	left = time / arena._haste()
	arena._open_weak_point()


func _land(arena: Node2D) -> void:
	match attack:
		Strike.WAVE:
			state = "active"
		Strike.MAELSTROM:
			state = "active"
			left = PULL_TIME
		_:
			arena._check_perfect_roll(covers(arena._roll_from, arena.PLAYER_RADIUS),
				covers(arena.player_position, arena.PLAYER_RADIUS))
			var lunge := attack == Strike.LUNGE
			if covers(arena.player_position, arena.PLAYER_RADIUS):
				arena.hurt_player(arena._strength(LUNGE_DAMAGE if lunge else TAIL_DAMAGE))
			if not arena.spirit.is_empty() and covers(arena.spirit.pos, arena.PLAYER_RADIUS):
				arena._hit_spirit()
			# A parting gift can take this very head.
			if state == "dead" or arena.is_over():
				return
			var struck := at if lunge else (at + to) / 2
			arena._add_effect("slam", struck, struck)
			_linger(STUCK if lunge else LINGER, arena)


func _sweep_wave(delta: float, arena: Node2D) -> void:
	var before := wave_x
	wave_x += wave_dir * WAVE_SPEED * arena._haste() * delta
	var passes := func(x: float) -> bool:
		return (x - before) * wave_dir > 0.0 and (wave_x - x) * wave_dir >= 0.0
	var caught := func(point: Vector2) -> bool:
		return passes.call(point.x) and absf(point.y - at.y) > WAVE_GAP / 2
	if caught.call(arena.player_position):
		arena.hurt_player(arena._strength(WAVE_DAMAGE))
	if not arena.spirit.is_empty() and caught.call(arena.spirit.pos):
		arena._hit_spirit()
	if state != "dead" and (wave_x - arena.FLOOR_AT.x) * wave_dir > arena.FLOOR_RADII.x * arena.dry:
		_linger(LINGER, arena)


func _pull(delta: float, arena: Node2D) -> void:
	arena.player_position = arena._clamp_to_arena(
		arena.player_position.move_toward(pos, PULL_SPEED * delta), arena.PLAYER_RADIUS)
	bite -= delta
	if bite <= 0.0 and arena.player_position.distance_to(pos) <= BITE_RADIUS:
		bite = BITE_EVERY
		arena.hurt_player(arena._strength(BITE_DAMAGE))
	if state != "dead" and left <= 0.0:
		_linger(LINGER, arena)


func _die() -> void:
	state = "dead"
	died.emit()
