extends "res://scripts/power_arena.gd"
## First floor: the Slime King in its cave. A slime that dies splits into three
## smaller ones, three times over, and three of a kind can fuse back together.
## For the whip and the powers, the arena's "boss" is whichever slime is being
## fought: _focus() points boss_position and boss_health at it.

## By size: the king, large, medium, tiny.
const HEALTH: Array[int] = [500, 250, 125, 60]
const RADIUS: Array[float] = [60.0, 36.0, 22.0, 13.0]
const CRAWL: Array[float] = [45.0, 60.0, 75.0, 90.0]
## Rest between one slime's attacks.
const PAUSE: Array[float] = [1.2, 2.2, 3.0, 3.5]
const MOVES := [["flop"], ["flop", "spit", "roll"], ["flop"], ["lunge"]]
## A slime only starts an attack it can reach with. The king leaps any distance.
const REACH := {"flop": 340.0, "spit": 2000.0, "roll": 380.0, "lunge": 150.0}
const WINDUP := {"flop": 1.0, "spit": 0.9, "roll": 0.7, "lunge": 0.5}
const FLOP_RADIUS: Array[float] = [90.0, 55.0, 40.0, 0.0]
const FLOP_DAMAGE: Array[int] = [35, 22, 14, 0]
const SPIT_RADIUS := 45.0
const SPIT_DAMAGE := 16
const ACID_TIME := 4.0
const ACID_DAMAGE := 6
const ACID_EVERY := 0.5
const ROLL_LENGTH := 420.0
const ROLL_DAMAGE := 25
const LUNGE_LENGTH := 110.0
const LUNGE_DAMAGE := 7
const OOZE_RADIUS := 26.0
const OOZE_TIME := 4.0
const OOZE_EVERY := 0.6
## The pool of slime the king leaves where it lands.
const POOL_RADIUS := 70.0
const POOL_TIME := 6.0
## The share of their speed left to someone wading through ooze.
const OOZE_SLOW := 0.6
## Only this many wind up at once, however many there are.
const MAX_ATTACKERS := 4
const SPLIT_WAIT := 1.0
const MERGE_EVERY := 12.0
const MERGE_TIME := 2.5
const KING_AT := Vector2(700, 290)

## {id, size, pos, health, cool, move, attack, merging, ooze}. An attack is
## {kind, left, to, spots} or empty.
var slimes: Array[Dictionary] = []
## Acid and ooze on the floor: {kind, pos, radius, left}.
var puddles: Array[Dictionary] = []
## The ids of the slimes fusing, where, and how long they have left to get there.
var merging: Array[int] = []
var merge_at := Vector2.ZERO
var merge_left := 0.0
var merge_wait := 0.0
var _next_id := 0
var _acid_wait := 0.0


func _init() -> void:
	floor_number = 0


func reset() -> void:
	super()
	slimes.clear()
	puddles.clear()
	merging.clear()
	merge_wait = MERGE_EVERY
	_acid_wait = 0.0
	_spawn(0, KING_AT, PAUSE[0])
	_focus(slimes[0])


func _clear_boss_things() -> void:
	super()
	puddles.clear()
	merging.clear()
	for slime in slimes:
		slime.attack = {}


func _spawn(size: int, at: Vector2, cool: float) -> Dictionary:
	_next_id += 1
	var health := Health.new(HEALTH[size])
	# Bound by number: a slime bound to its own health would never be freed.
	health.died.connect(_split.bind(_next_id))
	var slime := {"id": _next_id, "size": size, "pos": _clamp_to_arena(at, RADIUS[size]),
		"health": health, "cool": cool, "move": 0, "attack": {}, "merging": false, "ooze": 0.0}
	slimes.append(slime)
	return slime


func _find(id: int) -> Dictionary:
	for slime in slimes:
		if slime.id == id:
			return slime
	return {}


## A slime that dies comes apart into three of the next size down.
func _split(id: int) -> void:
	var slime := _find(id)
	if slime.is_empty():
		return
	slimes.erase(slime)
	if merging.has(id):
		_break_merge()
	_add_effect("slam", slime.pos, slime.pos)
	var size: int = slime.size
	if size < HEALTH.size() - 1:
		for i in 3:
			var out := Vector2.from_angle(TAU * i / 3.0 - PI / 2) * RADIUS[size]
			_spawn(size + 1, slime.pos + out, SPLIT_WAIT + 0.3 * i)
	if slimes.is_empty():
		# The core drops where the last one burst.
		boss_position = slime.pos
		boss_died.emit()
	else:
		_focus(_nearest(player_position))


## The living slime whose edge is closest, or {} with none left.
func _nearest(point: Vector2) -> Dictionary:
	var best := {}
	var best_gap := INF
	for slime in slimes:
		var gap: float = point.distance_to(slime.pos) - RADIUS[slime.size]
		if gap < best_gap:
			best = slime
			best_gap = gap
	return best


func _focus(slime: Dictionary) -> void:
	if slime.is_empty():
		return
	boss_position = slime.pos
	boss_health = slime.health
	boss_radius = RADIUS[slime.size]


func reach_target() -> Dictionary:
	var slime := _nearest(player_position)
	if is_over() or slime.is_empty():
		return {}
	var gap: float = player_position.distance_to(slime.pos) - RADIUS[slime.size] - PLAYER_RADIUS
	if gap > stats.range and wind_shots == 0:
		return {}
	return {"pos": slime.pos, "radius": RADIUS[slime.size]}


func _attack() -> void:
	_focus(_nearest(player_position))
	super()


func use_power(slot: int = 0) -> void:
	_focus(_nearest(player_position))
	super(slot)


func _aim_spirit(from: Vector2) -> void:
	_focus(_nearest(from))


func _update_impact(delta: float) -> void:
	if not impact.is_empty():
		_focus(_nearest(impact.pos))
	super(delta)


## A dash can clip whichever slime it passes through, though only one.
func _roll_into_boss(start: Vector2) -> void:
	for slime in slimes.duplicate():
		if not _dash_has_hit:
			_focus(slime)
			super(start)


## Slimes have no fury: their numbers are threat enough.
func is_furious() -> bool:
	return false


func _speed_scale() -> float:
	return OOZE_SLOW if _standing_in("ooze") else 1.0


func _standing_in(kind: String) -> bool:
	for puddle in puddles:
		if puddle.kind == kind and puddle.pos.distance_to(player_position) <= puddle.radius:
			return true
	return false


func player_effects() -> Array[Dictionary]:
	var list := super()
	if _speed_scale() < 1.0:
		list.append({"icon": "slow", "fraction": 1.0, "count": 0})
	return list


## What a slime of this size is worth, with all that will come out of it.
static func worth(size: int) -> int:
	if size >= HEALTH.size():
		return 0
	return HEALTH[size] + 3 * worth(size + 1)


## How much of the whole swarm is left to kill.
func swarm_left() -> float:
	var left := 0
	for slime in slimes:
		left += slime.health.points + 3 * worth(slime.size + 1)
	return minf(float(left) / worth(0), 1.0)


func _update_boss(delta: float) -> void:
	_focus(_nearest(player_position))
	_update_fire(delta)
	_update_spirit(delta)
	_update_puddles(delta)
	if is_over():
		return
	if stun_time > 0.0:
		stun_time -= delta
		return
	_update_merge(delta)
	for slime in slimes.duplicate():
		if is_over():
			return
		# A parting blast may have burst it while this loop was running.
		if not slimes.has(slime) or slime.merging:
			continue
		if not slime.attack.is_empty():
			slime.attack.left -= delta
			if slime.attack.left <= 0.0:
				_land(slime)
			continue
		_crawl(slime, delta)
		slime.cool -= delta
		if slime.cool <= 0.0 and attackers() < MAX_ATTACKERS:
			_try_attack(slime)
	_focus(_nearest(player_position))


func attackers() -> int:
	var count := 0
	for slime in slimes:
		if not slime.attack.is_empty():
			count += 1
	return count


## Towards its prey, giving its fellows room.
func _crawl(slime: Dictionary, delta: float) -> void:
	var size: int = slime.size
	var at: Vector2 = slime.pos
	if at.distance_to(target()) > RADIUS[size] + PLAYER_RADIUS:
		at = at.move_toward(target(), CRAWL[size] * delta)
		# The middle sizes leave ooze behind them.
		slime.ooze -= delta
		if size == 2 and slime.ooze <= 0.0:
			slime.ooze = OOZE_EVERY
			puddles.append({"kind": "ooze", "pos": slime.pos, "radius": OOZE_RADIUS,
				"left": OOZE_TIME})
	for other in slimes:
		if other.id != slime.id:
			var room: float = (RADIUS[size] + RADIUS[other.size]) * 0.8
			var apart: float = at.distance_to(other.pos)
			if apart < room and apart > 0.0:
				at += (at - other.pos) / apart * minf(room - apart, 60.0 * delta)
	slime.pos = _clamp_to_arena(at, RADIUS[size])


## The next of its moves that would reach, if any does.
func _try_attack(slime: Dictionary) -> void:
	var moves: Array = MOVES[slime.size]
	for i in moves.size():
		var kind: String = moves[(slime.move + i) % moves.size()]
		var prey := player_position if spirits.is_empty() else target()
		var reach: float = INF if slime.size == 0 else REACH[kind]
		if slime.pos.distance_to(prey) <= reach:
			slime.move += i + 1
			start_attack(slime, kind)
			return


func start_attack(slime: Dictionary, kind: String) -> void:
	take_turn()
	var aim := target()
	var size: int = slime.size
	var attack := {"kind": kind, "left": WINDUP[kind], "to": _clamp_to_arena(aim, RADIUS[size]),
		"spots": []}
	match kind:
		"spit":
			attack.spots.append(_clamp_to_arena(aim, 20.0))
		"roll", "lunge":
			var way: Vector2 = slime.pos.direction_to(aim)
			if way == Vector2.ZERO:
				way = Vector2.LEFT
			var length := ROLL_LENGTH if kind == "roll" else LUNGE_LENGTH
			attack.to = _clamp_to_arena(slime.pos + way * length, RADIUS[size])
	slime.attack = attack


## Whether an attack of this slime's would strike a body at this point.
func covers(slime: Dictionary, point: Vector2) -> bool:
	var attack: Dictionary = slime.attack
	match attack.kind:
		"flop":
			return point.distance_to(attack.to) <= FLOP_RADIUS[slime.size]
		"spit":
			return attack.spots.any(func(at: Vector2) -> bool:
				return point.distance_to(at) <= SPIT_RADIUS)
	var closest := Geometry2D.get_closest_point_to_segment(point, slime.pos, attack.to)
	return point.distance_to(closest) <= RADIUS[slime.size] * 0.7 + PLAYER_RADIUS


func _land(slime: Dictionary) -> void:
	var size: int = slime.size
	var attack: Dictionary = slime.attack
	var damage: int = {"flop": FLOP_DAMAGE[size], "spit": SPIT_DAMAGE, "roll": ROLL_DAMAGE,
		"lunge": LUNGE_DAMAGE}[attack.kind]
	_check_perfect_roll(covers(slime, _roll_from), covers(slime, player_position))
	var struck := covers(slime, player_position)
	var caught := spirits.filter(func(g: Dictionary) -> bool: return covers(slime, g.pos))
	slime.attack = {}
	slime.cool = PAUSE[size]
	match attack.kind:
		"flop":
			slime.pos = attack.to
			_add_effect("slam", attack.to, attack.to)
			if size == 0:
				puddles.append({"kind": "ooze", "pos": attack.to, "radius": POOL_RADIUS,
					"left": POOL_TIME})
		"spit":
			for at: Vector2 in attack.spots:
				puddles.append({"kind": "acid", "pos": at, "radius": SPIT_RADIUS,
					"left": ACID_TIME})
				_add_effect("boulder", at, at)
		_:
			_add_effect("charge", slime.pos, attack.to)
			slime.pos = attack.to
	if struck:
		hurt_player(damage)
	for ghost: Dictionary in caught:
		_hit_spirit(ghost)
	# The big ones are left open after a blow.
	if size <= 1:
		_open_weak_point()


func _update_puddles(delta: float) -> void:
	for puddle in puddles:
		puddle.left -= delta
	puddles = puddles.filter(func(p: Dictionary) -> bool: return p.left > 0.0)
	_acid_wait = maxf(_acid_wait - delta, 0.0)
	if _acid_wait == 0.0 and _standing_in("acid"):
		_acid_wait = ACID_EVERY
		hurt_player(ACID_DAMAGE)


## Now and then three of a kind draw together, and unless one is killed on the
## way they fuse into the size above.
func _update_merge(delta: float) -> void:
	if merging.is_empty():
		merge_wait -= delta
		if merge_wait <= 0.0:
			merge_wait = MERGE_EVERY
			_start_merge()
		return
	merge_left -= delta
	for id in merging:
		var slime := _find(id)
		slime.pos = slime.pos.move_toward(merge_at,
			slime.pos.distance_to(merge_at) * minf(delta / maxf(merge_left + delta, delta), 1.0))
	if merge_left <= 0.0:
		_fuse()


func _start_merge() -> void:
	# The smallest first: they are the most numerous.
	for size: int in [3, 2, 1]:
		var kin := slimes.filter(func(s: Dictionary) -> bool: return s.size == size)
		if kin.size() < 3:
			continue
		var first: Vector2 = kin[0].pos
		kin.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.pos.distance_to(first) < b.pos.distance_to(first))
		merge_at = Vector2.ZERO
		for slime: Dictionary in kin.slice(0, 3):
			slime.merging = true
			slime.attack = {}
			merging.append(slime.id)
			merge_at += slime.pos / 3.0
		merge_left = MERGE_TIME
		return


func _break_merge() -> void:
	for id in merging:
		var slime := _find(id)
		if not slime.is_empty():
			slime.merging = false
	merging.clear()


func _fuse() -> void:
	var size := 0
	var points := 0
	for id in merging:
		var slime := _find(id)
		size = slime.size - 1
		points += slime.health.points
		slimes.erase(slime)
	merging.clear()
	var whole := _spawn(size, merge_at, PAUSE[size])
	whole.health.points = mini(points, HEALTH[size])
	_add_effect("slam", merge_at, merge_at)


func _draw_boss_bar() -> void:
	_draw_bar(BOSS_BAR, swarm_left(), Color(0.45, 0.85, 0.35))


func _draw() -> void:
	Art.cave(self, anim_time)
	for puddle in puddles:
		var fade := minf(puddle.left, 1.0)
		if puddle.kind == "acid":
			draw_circle(puddle.pos, puddle.radius, Color(0.7, 0.95, 0.2, 0.35 * fade))
		else:
			draw_circle(puddle.pos, puddle.radius, Color(0.3, 0.7, 0.45, 0.3 * fade))
	_draw_under()
	for slime in slimes:
		if not slime.attack.is_empty():
			_draw_warning(slime)
	_draw_ground_effects()
	if _won and drops_core:
		_draw_aftermath()
		return
	var hit := maxf(effect_progress("whip"), effect_progress("strike"))
	for slime in slimes:
		_draw_slime(slime, hit >= 0.0 and hit < 0.5 and slime.health == boss_health)
	_draw_player()
	_draw_allies()
	_draw_hud()


func _draw_warning(slime: Dictionary) -> void:
	var attack: Dictionary = slime.attack
	match attack.kind:
		"flop":
			draw_circle(attack.to, FLOP_RADIUS[slime.size], Color(1.0, 0.25, 0.2, 0.3))
		"spit":
			for at: Vector2 in attack.spots:
				draw_circle(at, SPIT_RADIUS, Color(0.8, 1.0, 0.2, 0.3))
		_:
			draw_line(slime.pos, attack.to, Color(1.0, 0.8, 0.2, 0.3), RADIUS[slime.size] * 1.4)


func _draw_slime(slime: Dictionary, flash: bool) -> void:
	var at: Vector2 = slime.pos
	var lift := 0.0
	var squash := 0.0
	var attack: Dictionary = slime.attack
	if not attack.is_empty():
		var done: float = clampf(1.0 - attack.left / WINDUP[attack.kind], 0.0, 1.0)
		# Crouches, then for a flop leaps across to where it will land.
		if attack.kind == "flop" and done > 0.55:
			var leap := (done - 0.55) / 0.45
			at = at.lerp(attack.to, leap)
			lift = sin(leap * PI * 0.75) * 130.0
		else:
			squash = done
	if slime.merging:
		draw_circle(at, RADIUS[slime.size] * 1.7, Color(0.8, 1.0, 0.6, 0.25))
	var tint := Color(1.7, 1.7, 1.7) if flash else Color.WHITE
	Art.slime(self, at, RADIUS[slime.size], lift, squash, anim_time + slime.id * 0.37, tint,
		slime.size == 0)
