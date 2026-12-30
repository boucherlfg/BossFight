extends "res://scripts/power_arena.gd"
## First floor: the Slime King in its cave. A slime that dies splits into three
## smaller ones, three times over.
## For the whip and the powers, the arena's "boss" is whichever slime is being
## fought: _focus() points boss_position and boss_health at it.

## By size: the king, large, medium, tiny.
const HEALTH: Array[int] = [300, 100, 30, 10]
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
const OOZE_DAMAGE := 3
## How often a puddle stings whoever stands in it.
const STING_EVERY := 0.5
const ROLL_LENGTH := 420.0
const ROLL_DAMAGE := 25
const LUNGE_LENGTH := 110.0
const LUNGE_DAMAGE := 7
## How fast a rolling or lunging slime travels, once it lets go.
const DASH_SPEED := {"roll": 650.0, "lunge": 420.0}
const OOZE_RADIUS := 26.0
const OOZE_TIME := 4.0
const OOZE_EVERY := 0.6
## The pool of slime the king leaves where it lands.
const POOL_RADIUS := 70.0
const POOL_TIME := 6.0
## The share of their speed left to someone wading through a puddle of any kind.
const PUDDLE_SLOW := 0.35
## Only this many wind up at once, however many there are.
const MAX_ATTACKERS := 4
const SPLIT_WAIT := 1.0
const KING_AT := Vector2(700, 290)
## How each hunts, like the ghosts of a maze: straight at its prey, ahead of where
## it is going, from the far side of a chaser, or circling it.
enum Role { CHASER, AMBUSHER, FLANKER, CIRCLER }
## How far ahead of a moving player an ambusher heads.
const AHEAD := 150.0
## The furthest a flanker stands beyond its prey.
const FLANK := 180.0
const CIRCLE := 130.0
const CIRCLE_TURN := 0.9

## {id, size, pos, health, cool, move, attack, ooze}. An attack is
## {kind, left, to, spots} or empty.
var slimes: Array[Dictionary] = []
## Acid and ooze on the floor: {kind, pos, radius, left}.
var puddles: Array[Dictionary] = []
var _next_id := 0
## The way the player is walking, or zero when standing still.
var heading := Vector2.ZERO
var _last_at := Vector2.ZERO
var _sting_wait := 0.0


func _init() -> void:
	floor_number = 0


func reset() -> void:
	super()
	slimes.clear()
	puddles.clear()
	_sting_wait = 0.0
	heading = Vector2.ZERO
	_last_at = player_position
	_spawn(0, KING_AT, PAUSE[0])
	_focus(slimes[0])


func _clear_boss_things() -> void:
	super()
	puddles.clear()
	for slime in slimes:
		slime.attack = {}


func _spawn(size: int, at: Vector2, cool: float) -> Dictionary:
	_next_id += 1
	var health := Health.new(HEALTH[size])
	# Bound by number: a slime bound to its own health would never be freed.
	health.died.connect(_split.bind(_next_id))
	var slime := {"id": _next_id, "size": size, "pos": _clamp_to_arena(at, RADIUS[size]),
		"health": health, "cool": cool, "move": 0, "attack": {}, "ooze": 0.0}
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
	Sound.play("slime_split")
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


func solid_bodies() -> Array[Dictionary]:
	var bodies: Array[Dictionary] = []
	for slime in slimes:
		bodies.append({"pos": slime.pos, "radius": RADIUS[slime.size]})
	return bodies


func reach_target() -> Dictionary:
	var slime := _nearest(player_position)
	if is_over() or slime.is_empty():
		return {}
	var gap: float = player_position.distance_to(slime.pos) - RADIUS[slime.size] - PLAYER_RADIUS
	if gap > stats.range:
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
	return PUDDLE_SLOW if is_mired() else 1.0


func ambience() -> String:
	return "amb_cave"


func is_mired() -> bool:
	return _standing_in("ooze") or _standing_in("acid")


func _standing_in(kind: String) -> bool:
	for puddle in puddles:
		if puddle.kind == kind and puddle.pos.distance_to(player_position) <= puddle.radius:
			return true
	return false


func player_effects() -> Array[Dictionary]:
	var list := super()
	if is_mired():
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
	heading = _last_at.direction_to(player_position)
	_last_at = player_position
	if is_over():
		return
	if stun_time > 0.0:
		stun_time -= delta
		return
	for slime in slimes.duplicate():
		if is_over():
			return
		# A parting blast may have burst it while this loop was running.
		if not slimes.has(slime):
			continue
		if is_dashing(slime):
			_slide(slime, delta)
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


## The king simply gives chase; its spawn share out the roles.
func role(slime: Dictionary) -> Role:
	return Role.CHASER if slime.size == 0 else (slime.id % Role.size()) as Role


## Where a slime is heading.
func goal(slime: Dictionary) -> Vector2:
	var prey := target()
	var size: int = slime.size
	var to := prey
	match role(slime):
		Role.AMBUSHER:
			to = prey + heading * AHEAD
		Role.FLANKER:
			# Across from the chaser, so that the two close on it from both sides.
			var chaser := _chaser(slime)
			if not chaser.is_empty():
				to = prey + (prey - chaser.pos).limit_length(FLANK)
		Role.CIRCLER:
			to = prey + Vector2.from_angle(anim_time * CIRCLE_TURN + slime.id) * CIRCLE
	return _clamp_to_arena(to, RADIUS[size])


## The chaser nearest this slime, or {} with none left.
func _chaser(of: Dictionary) -> Dictionary:
	var best := {}
	for slime in slimes:
		if slime.id != of.id and role(slime) == Role.CHASER and (best.is_empty()
				or slime.pos.distance_to(of.pos) < best.pos.distance_to(of.pos)):
			best = slime
	return best


## Towards its goal, giving its fellows room.
func _crawl(slime: Dictionary, delta: float) -> void:
	var size: int = slime.size
	var at: Vector2 = slime.pos
	var to := goal(slime)
	if at.distance_to(to) > 2.0:
		var next := at.move_toward(to, CRAWL[size] * delta)
		# Never crawling on top of its prey, though it may slide around it.
		var touch_at: float = RADIUS[size] + PLAYER_RADIUS
		var gap := next.distance_to(target())
		if gap >= touch_at or gap >= at.distance_to(target()):
			at = next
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
	Sound.play("warn_" + kind)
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


func time_to_strike() -> float:
	var soonest := INF
	for slime in slimes:
		if not slime.attack.is_empty() and not is_dashing(slime) \
				and covers(slime, player_position):
			soonest = minf(soonest, slime.attack.left)
	return soonest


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
	return point.distance_to(closest) <= RADIUS[slime.size] + PLAYER_RADIUS


## A roll or a lunge under way: the slime itself is crossing the floor.
func is_dashing(slime: Dictionary) -> bool:
	return slime.attack.get("going", false)


## Carries a dashing slime on, hurting whatever it runs into, each only once.
func _slide(slime: Dictionary, delta: float) -> void:
	var attack: Dictionary = slime.attack
	var size: int = slime.size
	slime.pos = slime.pos.move_toward(attack.to, DASH_SPEED[attack.kind] * delta)
	var touch_at: float = RADIUS[size] + PLAYER_RADIUS
	if not attack.struck and slime.pos.distance_to(player_position) < touch_at \
			and dash_time == 0.0:
		attack.struck = true
		hurt_player(ROLL_DAMAGE if attack.kind == "roll" else LUNGE_DAMAGE)
	for ghost: Dictionary in spirits.duplicate():
		if ghost not in attack.caught and slime.pos.distance_to(ghost.pos) < touch_at:
			attack.caught.append(ghost)
			_hit_spirit(ghost)
	# A decoy's parting blast may have burst it.
	if slime.pos.is_equal_approx(attack.to) and slimes.has(slime):
		slime.attack = {}
		slime.cool = PAUSE[size]
		if size <= 1:
			_open_weak_point()


func _land(slime: Dictionary) -> void:
	var size: int = slime.size
	var attack: Dictionary = slime.attack
	_check_perfect_roll(covers(slime, _roll_from), covers(slime, player_position))
	if attack.kind == "roll" or attack.kind == "lunge":
		# Letting go: from here it hurts by running into things.
		attack.going = true
		attack.struck = false
		attack.caught = []
		_add_effect("charge", slime.pos, attack.to)
		Sound.play("slime_roll" if attack.kind == "roll" else "slime_hop")
		return
	var damage: int = FLOP_DAMAGE[size] if attack.kind == "flop" else SPIT_DAMAGE
	Sound.play("slime_land" if attack.kind == "flop" else "slime_spit")
	var struck := covers(slime, player_position)
	var caught := spirits.filter(func(g: Dictionary) -> bool: return covers(slime, g.pos))
	slime.attack = {}
	slime.cool = PAUSE[size]
	if attack.kind == "flop":
		slime.pos = attack.to
		_add_effect("slam", attack.to, attack.to)
		if size == 0:
			puddles.append({"kind": "ooze", "pos": attack.to, "radius": POOL_RADIUS,
				"left": POOL_TIME})
	else:
		for at: Vector2 in attack.spots:
			puddles.append({"kind": "acid", "pos": at, "radius": SPIT_RADIUS,
				"left": ACID_TIME})
			_add_effect("boulder", at, at)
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
	_sting_wait = maxf(_sting_wait - delta, 0.0)
	# Overlapping puddles do not add up: the worst of them stings.
	if _sting_wait == 0.0 and is_mired():
		_sting_wait = STING_EVERY
		Sound.play("slime_puddle")
		hurt_over_time(ACID_DAMAGE if _standing_in("acid") else OOZE_DAMAGE)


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
	if is_mired() and not is_over():
		Art.goo(self, player_position, anim_time)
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
			if not is_dashing(slime):
				_draw_path(slime)


## Arrows marching along the way a slime is about to hurl itself.
func _draw_path(slime: Dictionary) -> void:
	var from: Vector2 = slime.pos
	var to: Vector2 = slime.attack.to
	var way := from.direction_to(to)
	var side := way.orthogonal() * RADIUS[slime.size] * 0.7
	var length := from.distance_to(to)
	var along := RADIUS[slime.size] + fmod(anim_time * 90.0, 36.0)
	while along < length:
		var tip := from + way * along
		draw_polyline(PackedVector2Array([tip - way * 14.0 + side, tip,
			tip - way * 14.0 - side]), Color(1.0, 0.8, 0.2, 0.65), 4.0)
		along += 36.0


func _draw_slime(slime: Dictionary, flash: bool) -> void:
	var at: Vector2 = slime.pos
	var lift := 0.0
	var squash := 0.0
	var attack: Dictionary = slime.attack
	if is_dashing(slime):
		# Ghostly copies stream out behind it.
		var back: Vector2 = attack.to.direction_to(at) * RADIUS[slime.size] * 0.8
		for i in [3, 2, 1]:
			Art.slime(self, at + back * i, RADIUS[slime.size] * (1.0 - 0.12 * i), 0.0, 0.0,
				anim_time, Color(1, 1, 1, 0.45 - 0.11 * i), false)
		squash = 0.8
	elif not attack.is_empty():
		var done: float = clampf(1.0 - attack.left / WINDUP[attack.kind], 0.0, 1.0)
		# Crouches, then for a flop leaps across to where it will land.
		if attack.kind == "flop" and done > 0.55:
			var leap := (done - 0.55) / 0.45
			at = at.lerp(attack.to, leap)
			lift = sin(leap * PI * 0.75) * 130.0
		else:
			squash = done
	var tint := Color(1.7, 1.7, 1.7) if flash else Color.WHITE
	Art.slime(self, at, RADIUS[slime.size], lift, squash, anim_time + slime.id * 0.37, tint,
		slime.size == 0)
