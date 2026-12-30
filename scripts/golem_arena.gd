extends "res://scripts/power_arena.gd"
## Second floor: the stone guardian of the temple. It drops the second core.

const HEALTH := 9000
## Its blows land this much harder than the bare pattern's.
const DAMAGE_SCALE := 1.4


func _init() -> void:
	boss_max_health = HEALTH
	floor_number = 1


func _strength(amount: int) -> int:
	return roundi(amount * DAMAGE_SCALE)
