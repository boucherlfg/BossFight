extends RefCounted
## The order of the Hollow Mother's attacks. One fixed pattern per form, and one
## for the dark.

enum Attack { ROOTS, SWEEP, SEEDS, GRAB, POSSESS, LANTERN, DASH, REST }

## First form: she is the rooted tree.
const TREE_PATTERN: Array[Attack] = [Attack.ROOTS, Attack.SWEEP, Attack.SEEDS]
## Second form: the ghost tears free.
const GHOST_PATTERN: Array[Attack] = [Attack.GRAB, Attack.DASH, Attack.REST, Attack.POSSESS,
	Attack.LANTERN]

## While her lantern is lit she grabs and sends her wisp.
const DARK_PATTERN: Array[Attack] = [Attack.GRAB, Attack.POSSESS]

var _index := 0
var _dark_index := 0
var _ghost := false


## The next attack. In the dark her usual pattern waits.
func next(ghost: bool, dark: bool) -> Attack:
	if ghost != _ghost:
		_ghost = ghost
		_index = 0
	if dark:
		var hidden := DARK_PATTERN[_dark_index % DARK_PATTERN.size()]
		_dark_index += 1
		return hidden
	_dark_index = 0
	var pattern := GHOST_PATTERN if _ghost else TREE_PATTERN
	var attack := pattern[_index % pattern.size()]
	_index += 1
	return attack
