extends RefCounted
## Boss attack cycle: chase, wind up a telegraphed attack, strike, recover.

enum State { CHASE, WINDUP, RECOVER }
enum Attack { NONE, SLAM, CHARGE, METEOR }

const CHASE_TIME := 0.6
const WINDUP_TIME := 0.7
const RECOVER_TIME := 0.8
const SLAM_TRIGGER := 130.0
const SLAM_RADIUS := 130.0
const METEOR_RADIUS := 90.0
const CHARGE_LENGTH := 450.0
const CHARGE_WIDTH := 80.0
const DAMAGE := {Attack.SLAM: 60, Attack.CHARGE: 45, Attack.METEOR: 40}

var state := State.CHASE
var attack := Attack.NONE
var time_left := CHASE_TIME
## Where the current attack starts and where it is aimed, locked at windup.
var origin := Vector2.ZERO
var target := Vector2.ZERO
var _next_ranged := Attack.CHARGE


## Advances the cycle. Returns the attack that lands on this step, or NONE.
## A haste above 1 shortens every phase.
func step(delta: float, boss: Vector2, player: Vector2, haste: float = 1.0) -> Attack:
	time_left -= delta * haste
	if time_left > 0.0:
		return Attack.NONE

	match state:
		State.CHASE:
			_wind_up(boss, player)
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


func _wind_up(boss: Vector2, player: Vector2) -> void:
	state = State.WINDUP
	time_left = WINDUP_TIME
	origin = boss
	target = player
	if boss.distance_to(player) <= SLAM_TRIGGER:
		attack = Attack.SLAM
		return
	attack = _next_ranged
	_next_ranged = Attack.METEOR if attack == Attack.CHARGE else Attack.CHARGE
	if attack == Attack.CHARGE:
		target = boss + boss.direction_to(player) * CHARGE_LENGTH
