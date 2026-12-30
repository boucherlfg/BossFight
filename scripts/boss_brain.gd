extends RefCounted
## Boss attack cycle: chase, wind up a telegraphed attack, strike, recover.
## Attacks always come in the same order so that players can learn them.

enum State { CHASE, WINDUP, RECOVER }
enum Attack { NONE, SLAM, CHARGE, METEOR }

const CHASE_TIME := 0.6
const WINDUP_TIME := 0.7
const RECOVER_TIME := 0.8
const SLAM_RADIUS := 130.0
const METEOR_RADIUS := 90.0
const CHARGE_LENGTH := 450.0
const CHARGE_WIDTH := 80.0
const ENRAGED_HASTE := 1.35
const PATTERN: Array[Attack] = [
	Attack.CHARGE, Attack.SLAM, Attack.METEOR, Attack.METEOR, Attack.SLAM,
]
## Used once the boss is enraged (half health), starting from its first attack.
const ENRAGED_PATTERN: Array[Attack] = [
	Attack.CHARGE, Attack.SLAM, Attack.METEOR, Attack.SLAM, Attack.METEOR,
]
## Once enraged, these come several times in a row, each with its own warning.
const CHAINED: Array[Attack] = [Attack.CHARGE, Attack.METEOR]
const CHAIN_LENGTH := 3
const METEOR_COUNT := 3
const DAMAGE := {Attack.SLAM: 60, Attack.CHARGE: 45, Attack.METEOR: 40}

var state := State.CHASE
var attack := Attack.NONE
var time_left := CHASE_TIME
## Where the current attack starts and where it is aimed, locked at windup.
var origin := Vector2.ZERO
var target := Vector2.ZERO
## Where the meteors of the current attack will fall.
var meteors: Array[Vector2] = []
## Where meteors may fall.
var bounds := Rect2(0, 0, 960, 540)
var random := RandomNumberGenerator.new()
## Strikes of the current attack still to follow this one.
var repeats_left := 0
var _index := 0
var _enraged := false


## Advances the cycle. Returns the attack that lands on this step, or NONE.
## An enraged boss is faster and follows its second pattern.
func step(delta: float, boss: Vector2, player: Vector2, enraged: bool = false) -> Attack:
	time_left -= delta * (ENRAGED_HASTE if enraged else 1.0)
	if time_left > 0.0:
		return Attack.NONE

	match state:
		State.CHASE:
			_wind_up(boss, player, enraged)
		State.WINDUP:
			state = State.RECOVER
			# No rest between the strikes of a chain.
			time_left = RECOVER_TIME if repeats_left == 0 else 0.0
			return attack
		State.RECOVER:
			if repeats_left > 0:
				# Aimed afresh, from wherever the last strike left the boss.
				repeats_left -= 1
				_aim(boss, player)
				return Attack.NONE
			state = State.CHASE
			attack = Attack.NONE
			time_left = CHASE_TIME
	return Attack.NONE


## Drops the attack in hand, and starts again from the chase.
func interrupt() -> void:
	state = State.CHASE
	attack = Attack.NONE
	time_left = CHASE_TIME
	repeats_left = 0


## Whether a body at this position is inside the current attack's area.
func hits(point: Vector2, radius: float) -> bool:
	match attack:
		Attack.SLAM:
			return point.distance_to(origin) <= SLAM_RADIUS
		Attack.METEOR:
			return meteors.any(func(at: Vector2) -> bool:
				return point.distance_to(at) <= METEOR_RADIUS)
		Attack.CHARGE:
			var closest := Geometry2D.get_closest_point_to_segment(point, origin, target)
			return point.distance_to(closest) <= CHARGE_WIDTH / 2 + radius
	return false


func _wind_up(boss: Vector2, player: Vector2, enraged: bool) -> void:
	if enraged != _enraged:
		_enraged = enraged
		_index = 0
	var pattern := ENRAGED_PATTERN if _enraged else PATTERN
	attack = pattern[_index % pattern.size()]
	_index += 1
	repeats_left = CHAIN_LENGTH - 1 if _enraged and attack in CHAINED else 0
	_aim(boss, player)


func _aim(boss: Vector2, player: Vector2) -> void:
	state = State.WINDUP
	time_left = WINDUP_TIME
	origin = boss
	target = player
	if attack == Attack.CHARGE:
		target = boss + boss.direction_to(player) * CHARGE_LENGTH
	elif attack == Attack.METEOR:
		_scatter_meteors()


## One on the player, the rest at random spots, kept apart where possible so that
## they cover more ground.
func _scatter_meteors() -> void:
	meteors.clear()
	var area := bounds.grow(-METEOR_RADIUS / 2)
	# The first is aimed, as locked in at windup.
	meteors.append(target)
	for i in METEOR_COUNT - 1:
		var spot := Vector2.ZERO
		for attempt in 20:
			spot = Vector2(random.randf_range(area.position.x, area.end.x),
				random.randf_range(area.position.y, area.end.y))
			if meteors.all(func(other: Vector2) -> bool:
					return other.distance_to(spot) >= METEOR_RADIUS * 2):
				break
		meteors.append(spot)
