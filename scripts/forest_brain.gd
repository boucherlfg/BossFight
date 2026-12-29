extends RefCounted
## The order of the Hollow Mother's attacks. One fixed pattern per phase.

enum Attack { ROOTS, SWEEP, SEEDS, GRAB, POSSESS, LANTERN }

## First phase: she is the rooted tree.
const TREE_PATTERN: Array[Attack] = [Attack.ROOTS, Attack.SWEEP, Attack.SEEDS]
## Second phase: the ghost tears free.
const GHOST_PATTERN: Array[Attack] = [Attack.GRAB, Attack.POSSESS, Attack.GRAB, Attack.LANTERN]

var _index := 0
var _ghost := false


## The next attack. While her lantern is lit she only grabs, and her pattern waits.
func next(ghost: bool, dark: bool) -> Attack:
	if ghost != _ghost:
		_ghost = ghost
		_index = 0
	if dark:
		return Attack.GRAB
	var pattern := GHOST_PATTERN if _ghost else TREE_PATTERN
	var attack := pattern[_index % pattern.size()]
	_index += 1
	return attack
