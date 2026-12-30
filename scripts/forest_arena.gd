extends "res://scripts/power_arena.gd"
## Third floor: the Hollow Mother in her haunted forest.

const ForestBrain := preload("res://scripts/forest_brain.gd")

const TREE_HEALTH := 25000
const GHOST_HEALTH := TREE_HEALTH
## Both her forms shrug off this share of every blow.
const RESISTANCE := 0.2
## Below half health, either form attacks faster and hits harder.
const FURY_HASTE := 1.35
const FURY_DAMAGE := 1.4
const TREE_AT := Vector2(600, 290)
const TREE_RADIUS := 48.0
const GHOST_RADIUS := 30.0
const GHOST_SPEED := 70.0
const PAUSE := 1.0
## The ghost rushes through her target this many times in a row, and stops this
## far beyond it.
const DASHES := 2
## In her second phase, below half health, the ghost dashes and darkens harder.
const FURY_DASHES := 3
const FURY_LANTERNS := 3
const DASH_PAST := 180.0
const DASH_DAMAGE := 90
const DASH_WINDUP := 0.8
## After her dashes the ghost hangs still, neither moving nor attacking.
const REST_TIME := 3.0
const THORN_RADIUS := 30.0
const THORN_DAMAGE := 15
const MAX_THORNS := 10
const KNOCK_SPEED := 340.0
const KNOCK_TIME := 0.16
const WISP_SPEED := 120.0
const WISP_TIME := 6.0
const POSSESSED_TIME := 3.0
const LANTERN_HITS := 1
const LANTERN_GRACE := 5.0
const LANTERN_DAMAGE := 9
## How little of the lantern and the explorer shows in the dark.
const DARK_LANTERN := Color(0.4, 0.34, 0.5)
const DARK_PLAYER := Color(0.13, 0.13, 0.18)
const LANTERN_CORNERS: Array[Vector2] = [
	Vector2(120, 120), Vector2(840, 120), Vector2(120, 460), Vector2(840, 460),
]
const GALE_LANTERN_REACH := 250.0

## The warning each attack gives as it begins. The dash warns at every pass, and
## the lantern is heard in the dark it brings.
const CAST_SOUNDS := {ForestBrain.Attack.ROOTS: "warn_roots",
	ForestBrain.Attack.SWEEP: "warn_sweep", ForestBrain.Attack.SEEDS: "warn_seeds",
	ForestBrain.Attack.GRAB: "warn_grab", ForestBrain.Attack.POSSESS: "warn_possess"}
const STRIKE_SOUNDS := {ForestBrain.Attack.ROOTS: "tree_roots",
	ForestBrain.Attack.SWEEP: "tree_sweep", ForestBrain.Attack.SEEDS: "tree_seeds",
	ForestBrain.Attack.GRAB: "ghost_grab", ForestBrain.Attack.DASH: "ghost_dash"}
var pattern: ForestBrain
var ghost_phase: bool
## Telegraphed strikes: {kind, pos, radius, left, windup, damage, dir}.
var hazards: Array[Dictionary] = []
var thorns: Array[Vector2] = []
## {pos, left}, or empty.
var wisp := {}
## The arena is dark while any lantern is lit.
## Every lantern alight, each {pos, hits, age, tick}.
var lanterns: Array[Dictionary] = []
## The first of them, or {} with none.
var lantern: Dictionary:
	get:
		return {} if lanterns.is_empty() else lanterns[0]
	set(value):
		lanterns.clear()
		if not value.is_empty():
			lanterns.append(value)
var possessed_time: float
var pause_time: float
var rest_time: float
var _thorn_wait: float


func ambience() -> String:
	return "amb_wind"


func _init() -> void:
	boss_max_health = TREE_HEALTH
	floor_number = 2
	resistance = RESISTANCE


func reset() -> void:
	super()
	# Emptying the tree's health frees the ghost instead of ending the fight.
	boss_health = Health.new(boss_max_health)
	boss_health.died.connect(_tear_free)
	pattern = ForestBrain.new()
	ghost_phase = false
	footing_sound = "step_leaves"
	boss_position = TREE_AT
	boss_radius = TREE_RADIUS
	hazards.clear()
	thorns.clear()
	wisp = {}
	lantern = {}
	possessed_time = 0.0
	pause_time = PAUSE
	rest_time = 0.0
	_thorn_wait = 0.0


## The tree's fury, the ghost rising and the ghost's fury each show themselves.
func form() -> int:
	return (2 if ghost_phase else 0) + super()


func _interrupt_boss() -> void:
	super()
	hazards.clear()
	thorns.clear()
	wisp = {}
	lantern = {}
	possessed_time = 0.0
	rest_time = 0.0


func _clear_boss_things() -> void:
	super()
	hazards.clear()
	thorns.clear()
	wisp = {}
	lantern = {}
	possessed_time = 0.0
	rest_time = 0.0


## There is nothing to bump into while she is gone.
func solid_bodies() -> Array[Dictionary]:
	return [] as Array[Dictionary] if is_vanished() else super()


## The grab hides her: she cannot be hit until it lands.
func is_vanished() -> bool:
	return hazards.any(func(h: Dictionary) -> bool: return h.kind == ForestBrain.Attack.GRAB)


func is_dark() -> bool:
	return not lantern.is_empty()


func _haste() -> float:
	return FURY_HASTE if is_furious() else 1.0


## An attack's damage, raised by her fury.
func _strength(amount: int) -> int:
	return roundi(amount * FURY_DAMAGE) if is_furious() else amount


func step(delta: float, direction: Vector2, attacking: bool, dashing: bool = false) -> void:
	if possessed_time > 0.0:
		possessed_time -= delta
		direction = -direction
	super(delta, direction, attacking, dashing)


## A gust blows the thorns away and pushes the ghost back.
func _gust_blows() -> void:
	thorns.clear()
	if ghost_phase:
		var away := player_position.direction_to(boss_position)
		boss_position = _clamp_to_arena(boss_position + away * 120.0, boss_radius)


## The lit lantern closest to the player.
func nearest_lantern() -> Dictionary:
	var best := {}
	for lit in lanterns:
		if best.is_empty() or lit.pos.distance_to(player_position) \
				< best.pos.distance_to(player_position):
			best = lit
	return best


## In the dark only a lantern can be struck.
func reach_target() -> Dictionary:
	if is_over() or not is_dark():
		return super()
	var reach: float = stats.range + PLAYER_RADIUS + 20.0
	var lit := nearest_lantern()
	if player_position.distance_to(lit.pos) <= reach:
		return {"pos": lit.pos, "radius": 20.0}
	return super()


func _attack() -> void:
	if attack_cooldown <= 0.0 and _lantern_within(stats.range + PLAYER_RADIUS + 20.0):
		var lit := nearest_lantern()
		_start_cooldown(lit.pos)
		_strike_lantern(lit)
		return
	super()


## In the dark an arrow flies to a lantern, if one is within its reach.
func _can_shoot() -> bool:
	return _lantern_within(GALE_LANTERN_REACH) or super()


func _shoot_arrow() -> void:
	if not _lantern_within(GALE_LANTERN_REACH):
		super()
		return
	var lit := nearest_lantern()
	_add_shot(lit.pos, true)
	_strike_lantern(lit)


func _lantern_within(reach: float) -> bool:
	return is_dark() and player_position.distance_to(nearest_lantern().pos) <= reach


func _strike_lantern(lit: Dictionary) -> void:
	lit.hits -= 1
	if lit.hits <= 0:
		lanterns.erase(lit)
		Sound.play("lantern_break")


func _update_boss(delta: float) -> void:
	_update_fire(delta)
	_update_spirit(delta)
	_update_lantern(delta)
	if is_over():
		return
	if stun_time > 0.0:
		# A stun pauses her pattern without skipping any of it.
		stun_time -= delta
		return
	# She holds still while lining up a dash.
	if ghost_phase and not is_vanished() and not is_dashing() and rest_time <= 0.0:
		boss_position = _clamp_to_arena(
			_approach(boss_position, target(), GHOST_SPEED * _haste() * delta), boss_radius)
	_update_wisp(delta)
	_update_thorns(delta)
	_update_hazards(delta)
	if rest_time > 0.0:
		rest_time -= delta
		return
	if hazards.is_empty() and wisp.is_empty():
		pause_time -= delta
		if pause_time <= 0.0:
			pause_time = PAUSE / _haste()
			cast(pattern.next(ghost_phase, is_dark()))


## The tree has fallen: the ghost rises with health of its own.
func _tear_free() -> void:
	ghost_phase = true
	boss_health = Health.new(GHOST_HEALTH)
	boss_health.died.connect(boss_died.emit)
	wisp = {}
	boss_radius = GHOST_RADIUS
	hazards.clear()
	thorns.clear()
	pause_time = 1.5
	_add_effect("slam", TREE_AT, TREE_AT)


## Starts one attack. Its warning zones show until each strike lands.
func cast(attack: ForestBrain.Attack) -> void:
	# A rest is aimed at nobody, so it takes no decoy's turn.
	if attack == ForestBrain.Attack.REST:
		rest_time = REST_TIME
		return
	take_turn()
	if CAST_SOUNDS.has(attack):
		Sound.play(CAST_SOUNDS[attack])
	var aim := target()
	match attack:
		ForestBrain.Attack.ROOTS:
			var toward := boss_position.direction_to(aim)
			for i in 6:
				_add_hazard(attack, boss_position + toward * (90.0 + i * 85.0), 45.0, 0.7 + i * 0.12, 68)
		ForestBrain.Attack.SWEEP:
			_add_hazard(attack, boss_position, 190.0, 0.9, 105, boss_position.direction_to(aim))
		ForestBrain.Attack.SEEDS:
			for offset: Vector2 in [Vector2.ZERO, Vector2(110, 60), Vector2(-110, 60),
					Vector2(60, -110), Vector2(-60, -110)]:
				_add_hazard(attack, _clamp_to_arena(aim + offset, 38.0), 38.0, 1.1, 53)
		ForestBrain.Attack.GRAB:
			_add_hazard(attack, aim, 80.0, 0.9, 98)
		ForestBrain.Attack.POSSESS:
			wisp = {"pos": boss_position, "left": WISP_TIME}
		ForestBrain.Attack.LANTERN:
			_light_lantern()
		ForestBrain.Attack.DASH:
			_add_dash((FURY_DASHES if is_furious() else DASHES) - 1)


## A dash from where she floats straight through her target, with more to
## follow it, each aimed afresh.
func _add_dash(more: int) -> void:
	Sound.play("warn_dash")
	var aim := target()
	var way := boss_position.direction_to(aim)
	if way == Vector2.ZERO:
		way = Vector2.LEFT if boss_position.x > BOUNDS.get_center().x else Vector2.RIGHT
	_add_hazard(ForestBrain.Attack.DASH, boss_position, boss_radius, DASH_WINDUP, DASH_DAMAGE)
	hazards[-1].to = _along(boss_position, way, boss_position.distance_to(aim) + DASH_PAST)
	hazards[-1].more = more


## As far as that in a straight line, stopping short of the walls.
func _along(from: Vector2, way: Vector2, length: float) -> Vector2:
	var inner := BOUNDS.grow(-boss_radius)
	for axis in 2:
		if way[axis] > 0.0:
			length = minf(length, (inner.end[axis] - from[axis]) / way[axis])
		elif way[axis] < 0.0:
			length = minf(length, (inner.position[axis] - from[axis]) / way[axis])
	return from + way * maxf(length, 0.0)


func is_dashing() -> bool:
	return hazards.any(func(h: Dictionary) -> bool: return h.kind == ForestBrain.Attack.DASH)


## Lights lanterns in the corners farthest from the player: one, or three once
## the ghost is furious. All must be broken to see again.
func _light_lantern() -> void:
	var corners := LANTERN_CORNERS.duplicate()
	corners.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_to(player_position) > b.distance_to(player_position))
	lanterns.clear()
	for i in (FURY_LANTERNS if ghost_phase and is_furious() else 1):
		lanterns.append({"pos": corners[i], "hits": LANTERN_HITS, "age": 0.0, "tick": 0.0})
	Sound.play("ghost_darkness")


func _add_hazard(kind: ForestBrain.Attack, at: Vector2, radius: float, windup: float,
		damage: int, direction := Vector2.ZERO) -> void:
	windup /= _haste()
	hazards.append({"kind": kind, "pos": at, "radius": radius, "left": windup,
		"windup": windup, "damage": _strength(damage), "dir": direction})


func time_to_strike() -> float:
	var soonest := INF
	for hazard in hazards:
		if _hazard_covers(hazard, player_position):
			soonest = minf(soonest, hazard.left)
	return soonest


func _hazard_covers(hazard: Dictionary, point: Vector2) -> bool:
	if hazard.kind == ForestBrain.Attack.DASH:
		var closest := Geometry2D.get_closest_point_to_segment(point, hazard.pos, hazard.to)
		return point.distance_to(closest) <= hazard.radius + PLAYER_RADIUS
	var offset: Vector2 = point - hazard.pos
	if offset.length() > hazard.radius:
		return false
	return hazard.dir == Vector2.ZERO or offset.dot(hazard.dir) >= 0.0


func _update_hazards(delta: float) -> void:
	for hazard in hazards:
		hazard.left -= delta
	var landed := hazards.filter(func(h: Dictionary) -> bool: return h.left <= 0.0)
	hazards = hazards.filter(func(h: Dictionary) -> bool: return h.left > 0.0)
	var form := ghost_phase
	for hazard: Dictionary in landed:
		if is_over():
			return
		_check_perfect_roll(_hazard_covers(hazard, _roll_from),
			_hazard_covers(hazard, player_position))
		if _hazard_covers(hazard, player_position):
			hurt_player(hazard.damage)
		for ghost: Dictionary in spirits.duplicate():
			if _hazard_covers(hazard, ghost.pos):
				_hit_spirit(ghost)
		# A parting gift can finish a form in the middle of its own attack.
		if is_over() or ghost_phase != form:
			return
		Sound.play(STRIKE_SOUNDS[hazard.kind])
		match hazard.kind:
			ForestBrain.Attack.SEEDS:
				thorns.append(hazard.pos)
				if thorns.size() > MAX_THORNS:
					thorns.pop_front()
				_add_effect("boulder", hazard.pos, hazard.pos)
			ForestBrain.Attack.ROOTS:
				_add_effect("boulder", hazard.pos, hazard.pos)
			ForestBrain.Attack.GRAB:
				boss_position = _clamp_to_arena(hazard.pos, boss_radius)
				_add_effect("slam", hazard.pos, hazard.pos)
			ForestBrain.Attack.DASH:
				boss_position = hazard.to
				_add_effect("charge", hazard.pos, hazard.to)
				if hazard.more > 0:
					_add_dash(hazard.more - 1)
			ForestBrain.Attack.SWEEP:
				_add_effect("sweep", hazard.pos, hazard.pos + hazard.dir * hazard.radius)
			_:
				_add_effect("slam", hazard.pos, hazard.pos)
	if not landed.is_empty() and hazards.is_empty():
		_open_weak_point()


func _update_thorns(delta: float) -> void:
	_thorn_wait = maxf(_thorn_wait - delta, 0.0)
	if _thorn_wait > 0.0:
		return
	for thorn in thorns:
		if thorn.distance_to(player_position) <= THORN_RADIUS + PLAYER_RADIUS:
			var before := player_health.points
			hurt_player(_strength(THORN_DAMAGE))
			# Shoved off it, so that the sting is felt.
			if player_health.points < before:
				var away: Vector2 = thorn.direction_to(player_position)
				if away == Vector2.ZERO:
					away = Vector2(-facing, 0.0)
				knock_back(away * KNOCK_SPEED, KNOCK_TIME)
			_thorn_wait = 0.8
			return


func _update_wisp(delta: float) -> void:
	if wisp.is_empty():
		return
	wisp.pos = wisp.pos.move_toward(target(), WISP_SPEED * _haste() * delta)
	wisp.left -= delta
	if not spirit.is_empty() and wisp.pos.distance_to(spirit.pos) <= 24.0:
		_hit_spirit()
		wisp = {}
	elif wisp.pos.distance_to(player_position) <= 24.0 and dash_time == 0.0 and safe_time == 0.0:
		possessed_time = POSSESSED_TIME
		Sound.play("possession")
		wisp = {}
	elif wisp.left <= 0.0:
		wisp = {}


func _update_lantern(delta: float) -> void:
	if lanterns.is_empty():
		return
	for lit in lanterns:
		lit.age += delta
	# However many burn, they sting as one.
	if lantern.age < LANTERN_GRACE:
		return
	lantern.tick -= delta
	if lantern.tick <= 0.0:
		lantern.tick = 0.5
		hurt_player(_strength(LANTERN_DAMAGE))


func _draw() -> void:
	Art.forest(self)
	for fire in fires:
		Art.flame(self, fire.pos, anim_time)
	for thorn in thorns:
		Art.thorns(self, thorn)
	_draw_ground_effects()
	if _won and drops_core:
		_draw_aftermath()
		return
	if not is_dark():
		_draw_mother()
	_draw_player()
	for ghost in spirits:
		Art.decoy(self, ghost, facing)

	if is_dark():
		# Everything is black but the lantern's glow and a dim explorer.
		draw_rect(BOUNDS, Color.BLACK)
		for lit in lanterns:
			draw_circle(lit.pos, 30, Color(0.7, 0.4, 1.0, 0.09))
			Art.lantern(self, lit.pos, DARK_LANTERN)
		if fall_progress() >= 0.0:
			Art.fallen(self, player_position, facing, fall_progress(), DARK_PLAYER)
		else:
			Art.explorer(self, player_position, facing, stride, DARK_PLAYER)
		_draw_text("Break the lanterns!" if lanterns.size() > 1 else "Break the lantern!", 110, 20)
	# Warning zones are drawn last so that they glow even in the dark.
	_draw_hazards()
	if not wisp.is_empty():
		draw_circle(wisp.pos, 16 + sin(anim_time * 10.0) * 3.0, Color(0.6, 1.0, 0.5, 0.35))
		draw_circle(wisp.pos, 7, Color(0.85, 1.0, 0.8))

	_draw_hud()


func player_effects() -> Array[Dictionary]:
	var list := super()
	if possessed_time > 0.0:
		list.append({"icon": "possessed", "fraction": possessed_time / POSSESSED_TIME, "count": 0})
	return list


func _draw_mother() -> void:
	var hit := maxf(effect_progress("whip"), effect_progress("strike"))
	var tint := Color(1.4, 0.65, 0.65) if is_furious() else Color.WHITE
	if hit >= 0.0 and hit < 0.5:
		tint = Color(1.6, 1.6, 1.6)
	if _flickering():
		tint = Color(1.8, 0.5, 0.5)
	if ghost_phase and is_transforming() and _form == 2:
		# The tree fades as the ghost rises out of it.
		var risen := transformation_progress()
		Art.hollow_tree(self, TREE_AT, Color(tint, 1.0 - risen))
		Art.ghost(self, boss_position + Vector2(0, 40.0 * (1.0 - risen)), anim_time,
			Color(tint, risen))
	elif not ghost_phase:
		Art.hollow_tree(self, boss_position, tint)
	elif not is_vanished():
		Art.ghost(self, boss_visual_position(), anim_time, tint)


func _draw_hazards() -> void:
	for hazard in hazards:
		var color := Color(1.0, 0.25, 0.2, 0.3)
		if hazard.kind == ForestBrain.Attack.SWEEP:
			var points := PackedVector2Array([hazard.pos])
			var middle: float = hazard.dir.angle()
			for i in 25:
				var angle := middle - PI / 2 + PI * i / 24.0
				points.append(hazard.pos + Vector2.from_angle(angle) * hazard.radius)
			draw_colored_polygon(points, color)
			continue
		if hazard.kind == ForestBrain.Attack.DASH:
			draw_line(hazard.pos, hazard.to, Color(0.7, 0.4, 1.0, 0.35), hazard.radius * 2.0)
			continue
		if hazard.kind == ForestBrain.Attack.SEEDS:
			color = Color(1.0, 0.8, 0.2, 0.3)
		elif hazard.kind == ForestBrain.Attack.GRAB:
			color = Color(0.7, 0.4, 1.0, 0.35)
		draw_circle(hazard.pos, hazard.radius, color)
