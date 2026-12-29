extends RefCounted
## Base class for test files.

var tree: SceneTree
var assertions := 0
var failures: Array[String] = []


## Stands in for the game, which ends a fight when somebody dies.
func referee(arena: Node) -> void:
	arena.boss_died.connect(arena.end_fight.bind(true))
	arena.player_died.connect(arena.end_fight.bind(false))


func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, expected, actual])
