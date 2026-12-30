extends "res://scripts/power_arena.gd"
## Second floor: the stone guardian of the temple. It drops the second core.

const HEALTH := 5000
## Its blows land this much harder than the bare pattern's.
const DAMAGE_SCALE := 1.4
## It circles its prey at this distance, close enough for its slam to reach.
const ORBIT_DISTANCE := 110.0
const ORBIT_SPEED := 200.0

## Which way round it goes: 1 or -1.
var orbit := 1.0


func _init() -> void:
	boss_max_health = HEALTH
	floor_number = 1


func _strength(amount: int) -> int:
	return roundi(amount * DAMAGE_SCALE)


func reset() -> void:
	orbit = 1.0
	super()


## Circles rather than walking straight up: in or out until at arm's length, then
## round. A wall in the way turns it back.
func _walk(delta: float, haste: float) -> void:
	var toward := boss_position.direction_to(target())
	var radial := clampf((boss_position.distance_to(target()) - ORBIT_DISTANCE) / 60.0, -1.0, 1.0)
	var heading := toward * radial + toward.orthogonal() * orbit * (1.0 - 0.5 * absf(radial))
	var length := ORBIT_SPEED * haste * delta
	var next := _clamp_to_arena(boss_position + heading.normalized() * length, BOSS_RADIUS)
	if next.distance_to(boss_position) < length * 0.6:
		orbit = -orbit
	boss_position = next


## It changes direction after each attack.
func _after_strike() -> void:
	super()
	if boss_brain.repeats_left == 0:
		orbit = -orbit
