extends "res://scripts/power_arena.gd"
## Third floor: the Ember Tyrant, on a platform in a volcano's crater.
##
## It takes its acts in turn: a chain that ends in a blast, an eruption that only
## the shadow of a pillar escapes, its imps, then it gathers energy from the
## pillars. Unless every pillar is broken in time, part of the floor falls for
## good; the fifth fall takes the last of it. Below half health it also dives.

enum Act { NONE, CHAIN, BLAST, DIVE, CLEAVE, ERUPTION, IMPS, GATHER }

const HEALTH := 15000
const FLOOR_AT := Vector2(480, 298)
const FLOOR_RADII := Vector2(420, 210)
## How much of the floor stands after 0 to 4 collapses. The fifth leaves none.
const DRY: Array[float] = [1.0, 0.87, 0.74, 0.62, 0.5]
const FINAL_COLLAPSE := 5

const PATTERN: Array[Act] = [Act.CHAIN, Act.ERUPTION, Act.IMPS, Act.GATHER]
const FURY_PATTERN: Array[Act] = [Act.CHAIN, Act.DIVE, Act.ERUPTION, Act.IMPS, Act.GATHER]
## Each warning gives this long, before fury shortens it.
const WINDUP := {Act.CHAIN: 0.9, Act.BLAST: 0.9, Act.CLEAVE: 0.8, Act.ERUPTION: 2.4}
const REST := 1.0
const FURY_HASTE := 1.3
const WALK_SPEED := 75.0

const CHAIN_WIDTH := 30.0
const CHAIN_OVERSHOOT := 90.0
const CHAIN_DAMAGE := 20
## How long the drag to its feet takes.
const DRAG_TIME := 0.2
const BLAST_RADIUS := 115.0
const BLAST_DAMAGE := 45
const ZONE_RADIUS := 75.0
const ZONE_TIME := 10.0
const FURY_ZONE_TIME := 15.0
const ZONE_DAMAGE := 8
const ZONE_EVERY := 0.5
## A dive: off the floor, a shadow that follows, then holds still, then the blow.
const DIVE_TIME := 2.2
const DIVE_LOCK := 0.55
const DIVE_RADIUS := 95.0
const DIVE_DAMAGE := 55
const CLEAVE_RADIUS := 180.0
## Half the width of the cleave's cone.
const CLEAVE_HALF := deg_to_rad(55.0)
const CLEAVE_DAMAGE := 50
const ERUPTION_DAMAGE := 75
## The safe wedge behind a pillar: this long, and this far to each side.
const SHADOW_LENGTH := 120.0
const SHADOW_HALF := 26.0

const PILLARS := 5
const PILLAR_RADIUS := 17.0
const PILLAR_HITS := 2
## Where they stand, as a share of the way from the middle to the edge.
const PILLAR_SPREAD := 0.6
const GATHER_TIME := 9.0
const STAGGER_TIME := 3.0
const STAGGER_STACKS := 6

const IMPS := 3
const IMP_RADIUS := 13.0
const IMP_HITS := 3
const IMP_RELICS := 5
const IMP_SPEED := 130.0
const FURY_IMP_SPEED := 175.0
## The ring they hold round their prey closes from the first size to the second.
const RING := Vector2(125.0, 85.0)
const RING_CLOSE := 4.0
const RING_TURN := 0.6
const DART_EVERY := 2.4
const DART_WINDUP := 0.65
const DART_SPEED := 420.0
const DART_DAMAGE := 14

const ACT_WARNINGS := {Act.CHAIN: "warn_chain", Act.BLAST: "warn_blast", Act.DIVE: "warn_dive",
	Act.CLEAVE: "warn_cleave", Act.ERUPTION: "warn_eruption", Act.GATHER: "warn_gather"}
const ACT_STRIKES := {Act.CHAIN: "demon_chain", Act.BLAST: "demon_blast", Act.DIVE: "demon_dive",
	Act.CLEAVE: "demon_cleave", Act.ERUPTION: "demon_eruption"}

var act := Act.NONE
## Time left in the act, and what it had to begin with.
var left := 0.0
var span := 0.0
var rest := REST
## Which act of the pattern comes next.
var turn := 0
## Where the act in hand is aimed.
var aim := Vector2.ZERO
## Standing pillars, each {pos, hits}.
var pillars: Array[Dictionary] = []
## Burning floor, each {pos, radius, left}.
var zones: Array[Dictionary] = []
## Each {pos, hits, state: "circle", "aim" or "dart", left, from, to, struck}.
var imps: Array[Dictionary] = []
var collapses := 0
var stagger_left := 0.0
var _ring_turn := 0.0
var _ring_age := 0.0
var _dart_wait := DART_EVERY
var _next_imp := 0
var _sting_wait := 0.0


func _init() -> void:
	boss_max_health = HEALTH
	floor_number = 2


func reset() -> void:
	collapses = 0
	super()
	act = Act.NONE
	rest = REST
	turn = 0
	stagger_left = 0.0
	zones.clear()
	imps.clear()
	_ring_age = 0.0
	_dart_wait = DART_EVERY
	_sting_wait = 0.0
	player_position = FLOOR_AT + Vector2(-220, 20)
	boss_position = FLOOR_AT + Vector2(150, -20)
	raise_pillars()


func dry() -> float:
	return DRY[mini(collapses, DRY.size() - 1)]


## Lava is solid: nothing leaves what still stands of the floor.
func _clamp_to_arena(point: Vector2, radius: float) -> Vector2:
	# Beaten, the way to the door is open, past where the floor ended.
	if is_over() and _won:
		return super(point, radius)
	var radii := FLOOR_RADII * dry() - Vector2(radius, radius * 0.4)
	var offset := point - FLOOR_AT
	var reach := (offset / radii).length()
	return point if reach <= 1.0 else FLOOR_AT + offset / reach


## A fresh ring of pillars on whatever floor is left.
func raise_pillars() -> void:
	pillars.clear()
	for i in PILLARS:
		var around := Vector2.from_angle(-PI / 2 + TAU * i / PILLARS)
		pillars.append({"pos": FLOOR_AT + around * FLOOR_RADII * dry() * PILLAR_SPREAD,
			"hits": PILLAR_HITS})


func _haste() -> float:
	return FURY_HASTE if is_furious() else 1.0


func pattern() -> Array[Act]:
	return FURY_PATTERN if is_furious() else PATTERN


## Only its dive takes it out of reach.
func is_vanished() -> bool:
	return act == Act.DIVE


func is_gathering() -> bool:
	return act == Act.GATHER


func solid_bodies() -> Array[Dictionary]:
	var bodies: Array[Dictionary] = []
	if not is_vanished():
		bodies.append({"pos": boss_position, "radius": boss_radius})
	for pillar in pillars:
		bodies.append({"pos": pillar.pos, "radius": PILLAR_RADIUS})
	return bodies


func _damage_boss(amount: int) -> void:
	# Nothing reaches it in the air, however it was thrown.
	if is_vanished():
		_critical = false
		return
	super(amount)


func vulnerable_stacks() -> int:
	return super() + (STAGGER_STACKS if stagger_left > 0.0 else 0)


func vulnerable_fraction() -> float:
	return maxf(super(), stagger_left / STAGGER_TIME)


# The player's blows.

## What a swing made now would hit: {kind, pos, radius, ref}, or {}. A pillar
## that is feeding the demon comes first; then whichever foe is closest.
func _foe() -> Dictionary:
	if is_over():
		return {}
	var best := {}
	var best_gap := INF
	if is_gathering():
		for pillar in pillars:
			var gap := player_position.distance_to(pillar.pos) - PILLAR_RADIUS - PLAYER_RADIUS
			if gap <= stats.range and gap < best_gap:
				best = {"kind": "pillar", "pos": pillar.pos, "radius": PILLAR_RADIUS, "ref": pillar}
				best_gap = gap
		if not best.is_empty():
			return best
	if not is_vanished():
		var gap := player_position.distance_to(boss_position) - boss_radius - PLAYER_RADIUS
		if gap <= stats.range:
			best = {"kind": "boss", "pos": boss_position, "radius": boss_radius}
			best_gap = gap
	for imp in imps:
		var gap := player_position.distance_to(imp.pos) - IMP_RADIUS - PLAYER_RADIUS
		if gap <= stats.range and gap < best_gap:
			best = {"kind": "imp", "pos": imp.pos, "radius": IMP_RADIUS, "ref": imp}
			best_gap = gap
	return best


func reach_target() -> Dictionary:
	return _foe()


func _attack() -> void:
	if attack_cooldown > 0.0:
		return
	var foe := _foe()
	if foe.is_empty():
		return
	match foe.kind:
		"pillar":
			_start_cooldown(foe.pos)
			_strike_pillar(foe.ref)
		"imp":
			_start_cooldown(foe.pos)
			_strike_imp(foe.ref)
		_:
			super()


## While it gathers, a gale arrow can fly to a pillar.
func _can_shoot() -> bool:
	return (is_gathering() and not pillars.is_empty()) or super()


func _shoot_arrow() -> void:
	if not is_gathering() or pillars.is_empty():
		super()
		return
	var nearest := pillars[0]
	for pillar in pillars:
		if player_position.distance_to(pillar.pos) < player_position.distance_to(nearest.pos):
			nearest = pillar
	_add_shot(nearest.pos, true)
	_strike_pillar(nearest)


func _strike_pillar(pillar: Dictionary) -> void:
	pillar.hits -= 1
	Sound.play("pillar_hit")
	if pillar.hits <= 0:
		_break_pillar(pillar)


func _break_pillar(pillar: Dictionary) -> void:
	pillars.erase(pillar)
	Sound.play("pillar_break")
	_add_effect("boulder", pillar.pos, pillar.pos)


func _strike_imp(imp: Dictionary) -> void:
	imp.hits -= 1
	_add_effect("strike", imp.pos, imp.pos)
	if imp.hits <= 0:
		_kill_imp(imp)


func _kill_imp(imp: Dictionary) -> void:
	imps.erase(imp)
	bonus_relics += IMP_RELICS
	Sound.play("imp_die")
	_add_effect("slam", imp.pos, imp.pos)


# The demon.

func _update_boss(delta: float) -> void:
	_update_fire(delta)
	_update_spirit(delta)
	_update_zones(delta)
	if is_over():
		return
	if stun_time > 0.0:
		# A stun holds it, and its imps, without skipping anything.
		stun_time -= delta
		return
	_update_imps(delta)
	if is_over():
		return
	if stagger_left > 0.0:
		stagger_left = maxf(stagger_left - delta, 0.0)
		return
	if act == Act.NONE:
		rest -= delta
		boss_position = _clamp_to_arena(
			_approach(boss_position, target(), WALK_SPEED * _haste() * delta), boss_radius)
		if rest <= 0.0:
			var list := pattern()
			var next := list[turn % list.size()]
			turn += 1
			begin(next)
		return
	left -= delta
	if act == Act.GATHER and pillars.is_empty():
		_break_gathering()
	elif act == Act.DIVE and left > DIVE_LOCK / _haste():
		aim = _clamp_to_arena(target(), PLAYER_RADIUS)
	elif left <= 0.0:
		_land()


## Starts an act: takes aim and gives its warning.
func begin(next: Act) -> void:
	if next == Act.IMPS:
		summon_imps()
		act = Act.NONE
		rest = REST / _haste()
		return
	act = next
	# The blast and the cleave follow on within a turn already taken.
	if act in [Act.CHAIN, Act.DIVE, Act.ERUPTION]:
		take_turn()
		aim = _clamp_to_arena(target(), PLAYER_RADIUS)
	match act:
		Act.CHAIN:
			var way := boss_position.direction_to(aim)
			if way == Vector2.ZERO:
				way = Vector2.LEFT
			aim = _clamp_to_arena(aim + way * CHAIN_OVERSHOOT, PLAYER_RADIUS)
			span = WINDUP[act] / _haste()
		Act.CLEAVE:
			aim = target()
			span = WINDUP[act] / _haste()
		Act.DIVE:
			span = DIVE_TIME / _haste()
		Act.GATHER:
			span = GATHER_TIME
		_:
			span = WINDUP[act] / _haste()
	left = span
	Sound.play(ACT_WARNINGS[act])


## Whether the act in hand would strike a body at this point.
func covers(point: Vector2) -> bool:
	match act:
		Act.CHAIN:
			var closest := Geometry2D.get_closest_point_to_segment(point, boss_position, aim)
			return point.distance_to(closest) <= CHAIN_WIDTH / 2 + PLAYER_RADIUS / 2
		Act.BLAST:
			return point.distance_to(aim) <= BLAST_RADIUS
		Act.DIVE:
			return point.distance_to(aim) <= DIVE_RADIUS
		Act.CLEAVE:
			var offset := point - boss_position
			return offset.length() <= CLEAVE_RADIUS \
				and absf(offset.angle_to(aim - boss_position)) <= CLEAVE_HALF
		Act.ERUPTION:
			return shelter(point).is_empty()
	return false


## The pillar whose shadow a point lies in, seen from the demon, or {}.
func shelter(point: Vector2) -> Dictionary:
	for pillar in pillars:
		var to_pillar: Vector2 = pillar.pos - boss_position
		var way := to_pillar.normalized()
		var beyond := (point - boss_position).dot(way) - to_pillar.length()
		if beyond > 0.0 and beyond <= SHADOW_LENGTH \
				and absf((point - boss_position).cross(way)) <= SHADOW_HALF:
			return pillar
	return {}


func _land() -> void:
	if act == Act.GATHER:
		_collapse()
		return
	Sound.play(ACT_STRIKES[act])
	var done := act
	if done == Act.DIVE:
		boss_position = _clamp_to_arena(aim, boss_radius)
		aim = boss_position
	_check_perfect_roll(covers(_roll_from), covers(player_position))
	var caught := covers(player_position)
	var before := player_health.points
	var shield_before := shields
	if caught:
		hurt_player(_damage_of(done))
	# A blow that a dash, a moment of safety or a shield turned aside does not
	# also throw the player about.
	var struck := player_health.points < before and shields == shield_before
	for ghost: Dictionary in spirits.duplicate():
		if covers(ghost.pos):
			_hit_spirit(ghost)
	# Its own fire spares nobody: lure the imps out of the shadows.
	if done == Act.ERUPTION:
		for imp: Dictionary in imps.duplicate():
			if covers(imp.pos):
				_kill_imp(imp)
	if is_over() or act != done:
		return
	match done:
		Act.CHAIN:
			var spot := aim
			if struck:
				_drag()
				spot = boss_position
			begin(Act.BLAST)
			aim = spot
		Act.BLAST:
			zones.append({"pos": aim, "radius": ZONE_RADIUS,
				"left": FURY_ZONE_TIME if is_furious() else ZONE_TIME})
			_add_effect("slam", aim, aim)
			_finish()
		Act.DIVE:
			for pillar: Dictionary in pillars.duplicate():
				if pillar.pos.distance_to(aim) <= DIVE_RADIUS + PILLAR_RADIUS:
					_break_pillar(pillar)
			if struck:
				var away := aim.direction_to(player_position)
				knock_back((away if away != Vector2.ZERO else Vector2.LEFT) * 500.0, 0.15)
			_add_effect("slam", aim, aim)
			begin(Act.CLEAVE)
		Act.CLEAVE:
			_add_effect("sweep", boss_position,
				boss_position + boss_position.direction_to(aim) * CLEAVE_RADIUS)
			_finish()
		Act.ERUPTION:
			# The pillar that sheltered the player is spent.
			var used := shelter(player_position)
			if not used.is_empty():
				_break_pillar(used)
			_finish()


func _damage_of(blow: Act) -> int:
	match blow:
		Act.CHAIN:
			return CHAIN_DAMAGE
		Act.BLAST:
			return BLAST_DAMAGE
		Act.DIVE:
			return DIVE_DAMAGE
		Act.CLEAVE:
			return CLEAVE_DAMAGE
	return ERUPTION_DAMAGE


## Hauls the player to its feet.
func _drag() -> void:
	var way := player_position.direction_to(boss_position)
	var far := maxf(player_position.distance_to(boss_position)
		- boss_radius - PLAYER_RADIUS - 6.0, 0.0)
	knock_back(way * far / DRAG_TIME, DRAG_TIME)


func _finish() -> void:
	act = Act.NONE
	rest = REST / _haste()
	_open_weak_point()


## Every pillar broken in time: it reels, and new ones rise.
func _break_gathering() -> void:
	Sound.play("demon_stagger")
	stagger_left = STAGGER_TIME
	raise_pillars()
	_finish()


## Time ran out with a pillar standing: part of the floor falls for good.
func _collapse() -> void:
	collapses += 1
	Sound.play("demon_collapse")
	if collapses >= FINAL_COLLAPSE:
		# No floor, no armor, no second chance.
		player_health.damage(player_health.points)
		return
	player_position = _clamp_to_arena(player_position, PLAYER_RADIUS)
	boss_position = _clamp_to_arena(boss_position, boss_radius)
	for zone in zones:
		zone.pos = _clamp_to_arena(zone.pos, 0.0)
	for imp in imps:
		imp.pos = _clamp_to_arena(imp.pos, IMP_RADIUS)
		imp.state = "circle"
	raise_pillars()
	_finish()


func _update_zones(delta: float) -> void:
	for zone in zones:
		zone.left -= delta
	zones = zones.filter(func(z: Dictionary) -> bool: return z.left > 0.0)
	_sting_wait = maxf(_sting_wait - delta, 0.0)
	# Overlapping zones do not add up.
	if _sting_wait == 0.0 and is_in_zone(player_position):
		_sting_wait = ZONE_EVERY
		Sound.play("demon_burn")
		hurt_over_time(ZONE_DAMAGE)


func is_in_zone(point: Vector2) -> bool:
	for zone in zones:
		if point.distance_to(zone.pos) <= zone.radius:
			return true
	return false


# The imps.

## A new three, once the last are all dead.
func summon_imps() -> void:
	if not imps.is_empty():
		return
	Sound.play("warn_imp")
	_ring_age = 0.0
	_dart_wait = DART_EVERY
	for i in IMPS:
		var out := Vector2.from_angle(TAU * i / IMPS) * (boss_radius + 30.0)
		imps.append({"pos": _clamp_to_arena(boss_position + out, IMP_RADIUS), "hits": IMP_HITS,
			"state": "circle", "left": 0.0, "from": Vector2.ZERO, "to": Vector2.ZERO,
			"struck": false})
	_add_effect("summon", boss_position, boss_position)


## Where the imp of this place in the ring is heading.
func ring_slot(index: int) -> Vector2:
	var size := lerpf(RING.x, RING.y, clampf(_ring_age / RING_CLOSE, 0.0, 1.0))
	var angle := _ring_turn + TAU * index / maxi(imps.size(), 1)
	return _clamp_to_arena(target() + Vector2.from_angle(angle) * size, IMP_RADIUS)


func _update_imps(delta: float) -> void:
	if imps.is_empty():
		return
	_ring_age += delta
	_ring_turn += RING_TURN * _haste() * delta
	_dart_wait -= delta
	if _dart_wait <= 0.0:
		_dart_wait = DART_EVERY / _haste()
		_send_darts()
	var speed := FURY_IMP_SPEED if is_furious() else IMP_SPEED
	for i in imps.size():
		# A decoy's parting blast can end the fight mid loop.
		if i >= imps.size() or is_over():
			return
		var imp := imps[i]
		match imp.state:
			"circle":
				imp.pos = imp.pos.move_toward(ring_slot(i), speed * delta)
			"aim":
				imp.left -= delta
				if imp.left <= 0.0:
					imp.state = "dart"
					imp.struck = false
					_check_perfect_roll(_dart_covers(imp, _roll_from),
						_dart_covers(imp, player_position))
			"dart":
				_dart(imp, delta)


## One imp takes aim, or two once it is furious.
func _send_darts() -> void:
	var sent := 0
	for i in imps.size():
		var imp := imps[(_next_imp + i) % imps.size()]
		if imp.state != "circle":
			continue
		var prey := target()
		var way: Vector2 = imp.pos.direction_to(prey)
		imp.state = "aim"
		imp.left = DART_WINDUP / _haste()
		imp.from = imp.pos
		imp.to = _clamp_to_arena(prey + way * imp.pos.distance_to(prey), IMP_RADIUS)
		Sound.play("warn_imp")
		sent += 1
		if sent >= (2 if is_furious() else 1):
			break
	_next_imp += 1


func _dart_covers(imp: Dictionary, point: Vector2) -> bool:
	var closest := Geometry2D.get_closest_point_to_segment(point, imp.from, imp.to)
	return point.distance_to(closest) <= IMP_RADIUS + PLAYER_RADIUS


func _dart(imp: Dictionary, delta: float) -> void:
	imp.pos = imp.pos.move_toward(imp.to, DART_SPEED * delta)
	if not imp.struck and imp.pos.distance_to(player_position) < IMP_RADIUS + PLAYER_RADIUS:
		imp.struck = true
		hurt_player(DART_DAMAGE)
	for ghost: Dictionary in spirits.duplicate():
		if not imp.struck and imp.pos.distance_to(ghost.pos) < IMP_RADIUS + PLAYER_RADIUS:
			imp.struck = true
			_hit_spirit(ghost)
	if imp.pos.is_equal_approx(imp.to):
		imp.state = "circle"


func time_to_strike() -> float:
	var soonest := INF
	# A chain, blast, cleave or eruption is dodged to the instant; so is a dive.
	if act not in [Act.NONE, Act.GATHER] and covers(player_position):
		soonest = left
	for imp in imps:
		if imp.state == "aim" and _dart_covers(imp, player_position):
			soonest = minf(soonest, imp.left)
	return soonest


# Changes of form, and the end.

func _interrupt_boss() -> void:
	super()
	act = Act.NONE
	rest = REST
	turn = 0
	stagger_left = 0.0
	for imp in imps:
		imp.state = "circle"
	raise_pillars()


func _clear_boss_things() -> void:
	super()
	act = Act.NONE
	stagger_left = 0.0
	zones.clear()
	imps.clear()
	# The pillars fall with it and the floor is whole again, to walk to the door.
	pillars.clear()
	collapses = 0


# Drawing.

func _draw() -> void:
	Art.volcano(self, anim_time)
	_draw_floor()
	if _won and drops_core:
		_draw_ground_effects()
		_draw_aftermath()
		return
	for fire in fires:
		Art.flame(self, fire.pos, anim_time)
	for zone in zones:
		draw_circle(zone.pos, zone.radius, Color(1.0, 0.42, 0.05, 0.5))
		draw_arc(zone.pos, zone.radius - 3.0 - 2.0 * sin(anim_time * 6.0), 0, TAU, 40,
			Color(1.0, 0.82, 0.3, 0.8), 3.0)
	_draw_warnings()
	_draw_ground_effects()
	_draw_fighters()
	_draw_hud()
	if is_gathering() and not is_over():
		# How long is left to break the pillars.
		var box := Rect2(boss_position + Vector2(-50, -112), Vector2(100, 9))
		draw_rect(box.grow(2), Color.BLACK)
		draw_rect(Rect2(box.position, Vector2(box.size.x * clampf(left / span, 0.0, 1.0),
			box.size.y)), Color(1.0, 0.85, 0.35))


func _draw_floor() -> void:
	if collapses >= FINAL_COLLAPSE:
		return
	var rim := PackedVector2Array()
	for k in 48:
		var around := Vector2.from_angle(TAU * k / 48.0)
		var ragged := 1.0 + 0.018 * sin(k * 7.0) + 0.012 * sin(k * 3.0 + 1.0)
		rim.append(FLOOR_AT + around * FLOOR_RADII * dry() * ragged + Vector2(0, 8))
	var below := PackedVector2Array()
	for point in rim:
		below.append(point + Vector2(0, 18))
	draw_colored_polygon(below, Color(0.13, 0.07, 0.09))
	draw_colored_polygon(rim, Color(0.22, 0.175, 0.2))
	rim.append(rim[0])
	draw_polyline(rim, Color(1.0, 0.66, 0.2), 3.0)
	# Old cracks in the rock.
	for k in 14:
		var at := FLOOR_AT + Vector2.from_angle(k * 2.4) * FLOOR_RADII * dry() \
			* (0.15 + 0.055 * k)
		draw_polyline(PackedVector2Array([at, at + Vector2(14, -5), at + Vector2(22, 6),
			at + Vector2(38, 3)]), Color(0.46, 0.2, 0.15), 2.0)


func _draw_warnings() -> void:
	var red := Color(1.0, 0.2, 0.15, 0.34)
	for imp in imps:
		if imp.state == "aim":
			draw_line(imp.from, imp.to, red, IMP_RADIUS * 2)
	match act:
		Act.CHAIN:
			draw_line(boss_position, aim, red, CHAIN_WIDTH)
		Act.BLAST:
			draw_circle(aim, BLAST_RADIUS, red)
		Act.DIVE:
			var locked := left <= DIVE_LOCK / _haste()
			# The shadow grows as it comes down.
			var near := 1.0 - clampf(left / span, 0.0, 1.0)
			draw_circle(aim, DIVE_RADIUS * (0.3 + 0.7 * near), Color(0, 0, 0, 0.35 + 0.25 * near))
			draw_arc(aim, DIVE_RADIUS, 0, TAU, 48, Color(1.0, 0.2, 0.15, 0.95 if locked else 0.45),
				4.0 if locked else 2.0)
		Act.CLEAVE:
			var facing_angle := (aim - boss_position).angle()
			var cone := PackedVector2Array([boss_position])
			for k in 13:
				cone.append(boss_position + Vector2.from_angle(
					facing_angle - CLEAVE_HALF + CLEAVE_HALF * 2.0 * k / 12.0) * CLEAVE_RADIUS)
			draw_colored_polygon(cone, red)
		Act.ERUPTION:
			# The whole floor, but for the shadows the pillars throw.
			var share := 1.0 - clampf(left / span, 0.0, 1.0)
			draw_set_transform(FLOOR_AT, 0.0, FLOOR_RADII / FLOOR_RADII.x * dry())
			draw_circle(Vector2.ZERO, FLOOR_RADII.x, Color(1.0, 0.3, 0.05, 0.2 + 0.3 * share))
			draw_set_transform(Vector2.ZERO)
			for pillar in pillars:
				var way: Vector2 = boss_position.direction_to(pillar.pos)
				var side := way.orthogonal() * SHADOW_HALF
				var start: Vector2 = pillar.pos
				var end := start + way * SHADOW_LENGTH
				draw_colored_polygon(PackedVector2Array([start + side, end + side, end - side,
					start - side]), Color(0.12, 0.1, 0.16, 0.9))


## Pillars, the demon, its imps and the player, the nearer drawn over the further.
func _draw_fighters() -> void:
	var order: Array = []
	for pillar in pillars:
		order.append([pillar.pos.y, _draw_pillar.bind(pillar)])
	if not is_vanished():
		order.append([boss_position.y + 10.0, _draw_demon])
	for imp in imps:
		order.append([imp.pos.y, _draw_imp.bind(imp)])
	order.append([player_position.y, _draw_player])
	for ghost in spirits:
		order.append([ghost.pos.y, _draw_decoy.bind(ghost)])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry: Array in order:
		entry[1].call()


func _draw_imp(imp: Dictionary) -> void:
	Art.imp(self, imp.pos, is_furious(), anim_time, imp.hits)


func _draw_decoy(ghost: Dictionary) -> void:
	Art.decoy(self, ghost, facing)


func _draw_pillar(pillar: Dictionary) -> void:
	if is_gathering():
		# It feeds the demon.
		var end := boss_position + Vector2(0, -20)
		var start: Vector2 = pillar.pos + Vector2(0, -50)
		draw_line(start, end, Color(1.0, 0.6, 0.15, 0.55), 7.0)
		draw_line(start, end, Color(1.0, 0.92, 0.6), 2.0)
		draw_circle(start.lerp(end, fmod(anim_time * 1.6, 1.0)), 6.0, Color(1.0, 0.9, 0.5))
	Art.pillar(self, pillar.pos, is_gathering(), pillar.hits < PILLAR_HITS)


func _draw_demon() -> void:
	var tint := Color.WHITE
	if stagger_left > 0.0:
		tint = Color(0.7, 0.7, 1.0)
	elif effect_progress("whip") >= 0.0 or effect_progress("strike") >= 0.0:
		tint = Color(1.4, 1.2, 1.2)
	var winged := is_furious()
	if is_transforming() and _flickering():
		winged = not winged
	var toward := -1.0 if player_position.x < boss_position.x else 1.0
	Art.demon(self, boss_position, winged, toward, tint, anim_time)
	if is_gathering():
		draw_circle(boss_position + Vector2(0, -24), 10.0 + 8.0 * (1.0 - left / span),
			Color(1.0, 0.85, 0.4, 0.85))
