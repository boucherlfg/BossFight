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
	Attack.CHARGE, Attack.CHARGE, Attack.SLAM, Attack.METEOR, Attack.SLAM, Attack.METEOR,
]
const DAMAGE := {Attack.SLAM: 60, Attack.CHARGE: 45, Attack.METEOR: 40}

var state := State.CHASE
var attack := Attack.NONE
var time_left := CHASE_TIME
## Where the current attack starts and where it is aimed, locked at windup.
var origin := Vector2.ZERO
var target := Vector2.ZERO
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
			time_left = RECOVER_TIME
			return attack
		State.RECOVER:
			state = State.CHASE
			attack = Attack.NONE
			time_left = CHASE_TIME
	return Attack.NONE


## Whether a body at this position is inside the current attack's area.
func hits(point: Vector2, radius: float) -> bool:
	match attack:
		Attack.SLAM:
			return point.distance_to(origin) <= SLAM_RADIUS
		Attack.METEOR:
			return point.distance_to(target) <= METEOR_RADIUS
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
	state = State.WINDUP
	time_left = WINDUP_TIME
	origin = boss
	target = player
	if attack == Attack.CHARGE:
		target = boss + boss.direction_to(player) * CHARGE_LENGTH
