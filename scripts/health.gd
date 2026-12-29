extends RefCounted
## Hit points that never drop below zero.

var max_points: int
var points: int


func _init(maximum: int) -> void:
	max_points = maximum
	points = maximum


func damage(amount: int) -> void:
	points = maxi(points - maxi(amount, 0), 0)


func is_dead() -> bool:
	return points == 0


func ratio() -> float:
	return float(points) / max_points
