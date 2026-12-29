extends RefCounted
## Hit points that never drop below zero.

## Emitted by the blow that takes the last point.
signal died

var max_points: int
var points: int


func _init(maximum: int) -> void:
	max_points = maximum
	points = maximum


func damage(amount: int) -> void:
	if points == 0:
		return
	points = maxi(points - maxi(amount, 0), 0)
	if points == 0:
		died.emit()


func is_dead() -> bool:
	return points == 0


func ratio() -> float:
	return float(points) / max_points
