extends RefCounted
## Boss attack cycle: chase, wind up, slam, recover.

enum State { CHASE, WINDUP, RECOVER }

const TRIGGER_RANGE := 100.0
const SLAM_RADIUS := 130.0
const WINDUP_TIME := 0.8
const RECOVER_TIME := 1.2

var state := State.CHASE
var time_left := 0.0


## Advances the cycle. Returns true on the step where the slam lands.
func step(delta: float, distance_to_player: float) -> bool:
	if state == State.CHASE:
		if distance_to_player <= TRIGGER_RANGE:
			state = State.WINDUP
			time_left = WINDUP_TIME
		return false

	time_left -= delta
	if time_left > 0.0:
		return false

	if state == State.WINDUP:
		state = State.RECOVER
		time_left = RECOVER_TIME
		return true

	state = State.CHASE
	return false
