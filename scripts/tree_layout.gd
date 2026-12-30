extends RefCounted
## Places the skill tree from nothing but who grows from whom. Each branch gets a
## slice of the circle as wide as it has tips, its children share that slice, and
## each generation sits on a ring of its own around the explorer. Links stay in
## their slices, so they do not cross.

const NODE := Vector2(215, 84)
## The least room between two skills.
const GAP := 10.0
## How much further out each ring starts than the one inside it.
const RING_STEP := 150.0
## Rings are wider than tall, like the skills and the screen.
const STRETCH := 1.4
## The branches clockwise from the bottom. Any not named here follow.
const ORDER: Array[String] = ["vitality", "ember", "blade", "gale", "speed", "attunement",
	"spirit"]


## Where the middle of each skill goes, the explorer being at the origin.
static func positions(skills: Dictionary) -> Dictionary:
	var children := {"": []}
	for id: String in skills:
		var parent: String = skills[id].requires
		if not children.has(parent):
			children[parent] = []
		children[parent].append(id)
	var roots: Array = ORDER.filter(func(id: String) -> bool: return id in children[""])
	roots.append_array(children[""].filter(func(id: String) -> bool: return id not in ORDER))
	children[""] = roots

	var angles := {}
	var rings: Array[Array] = []
	# The first branch points straight down.
	var first: float = TAU * _tips(children, roots[0]) / _tips(children, "")
	_slice(children, "", PI / 2 - first / 2, TAU, -1, angles, rings)

	var places := {"": Vector2.ZERO}
	var radius := 0.0
	for ring: Array in rings:
		radius += RING_STEP
		var placed := _ring(ring, angles, radius)
		# Out until nothing touches.
		while radius < 10000.0 and not _clear(placed, places, skills):
			radius += 20.0
			placed = _ring(ring, angles, radius)
		places.merge(placed)
	places.erase("")
	return places


## The ends of branches at or below a skill.
static func _tips(children: Dictionary, id: String) -> int:
	var tips := 0
	for child: String in children.get(id, []):
		tips += _tips(children, child)
	return maxi(tips, 1)


## Gives a skill the middle of its slice, and shares the slice among its children.
static func _slice(children: Dictionary, id: String, from: float, width: float, depth: int,
		angles: Dictionary, rings: Array[Array]) -> void:
	if id != "":
		angles[id] = from + width / 2
		while rings.size() <= depth:
			rings.append([])
		rings[depth].append(id)
	var at := from
	for child: String in children.get(id, []):
		var share: float = width * _tips(children, child) / _tips(children, id)
		_slice(children, child, at, share, depth + 1, angles, rings)
		at += share


static func _ring(ring: Array, angles: Dictionary, radius: float) -> Dictionary:
	var placed := {}
	for id: String in ring:
		placed[id] = (Vector2(cos(angles[id]) * STRETCH, sin(angles[id])) * radius).round()
	return placed


## Whether a new ring overlaps no skill, and none of its links passes behind one.
static func _clear(ring: Dictionary, places: Dictionary, skills: Dictionary) -> bool:
	var all := places.merged(ring)
	for id: String in ring:
		var parent: String = skills[id].requires
		var from: Vector2 = all[parent]
		var to: Vector2 = all[id]
		for other: String in all:
			if other == id:
				continue
			var apart: Vector2 = (all[other] - to).abs()
			if apart.x < NODE.x + GAP and apart.y < NODE.y + GAP:
				return false
			if other != parent and _behind(from, to, all[other]):
				return false
	return true


static func _behind(from: Vector2, to: Vector2, centre: Vector2) -> bool:
	var box := Rect2(centre - NODE / 2, NODE).grow(2.0)
	for step in 101:
		if box.has_point(from.lerp(to, step / 100.0)):
			return true
	return false
