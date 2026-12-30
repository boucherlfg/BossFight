extends "res://scripts/arena.gd"
## Second floor: the Hollow Mother, and the powers granted by the core.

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
const STACK_TIME := 5.0
const GALE_LANTERN_REACH := 250.0
## How long a gust leaves the whip charged with wind, and so long ranged.
const GIFT_RADIUS := 120.0
const POWER_NAMES := {"ember": "BURST", "gale": "GUST", "spirit": "SPIRIT"}

var pattern: ForestBrain
var ghost_phase: bool
## Telegraphed strikes: {kind, pos, radius, left, windup, damage, dir}.
var hazards: Array[Dictionary] = []
var thorns: Array[Vector2] = []
## {pos, left}, or empty.
var wisp := {}
## {pos, hits, age, tick}, or empty. The arena is dark while one is lit.
var lantern := {}
var possessed_time: float
var pause_time: float
var rest_time: float
# Powers.
## Time left before each power can be used again, by name.
var cooldowns := {}
## The first power's cooldown.
var power_cooldown: float:
	get:
		return cooldowns.get(stats.core, 0.0)
	set(value):
		cooldowns[stats.core] = value
var stacks: int
var stack_time: float
var stun_time: float
## Wind-charged shots left from the last gust.
var wind_shots: int
var idle_time: float
## Fire left behind by rolls: {pos, left}.
var fires: Array[Dictionary] = []
## {pos, hp, left, tick}, or empty.
## Every spirit standing, each {pos, hp, tick}.
var spirits: Array[Dictionary] = []
## The newest of them, or {} with none: the one that draws her attention.
var spirit: Dictionary:
	get:
		return {} if spirits.is_empty() else spirits[-1]
	set(value):
		spirits.clear()
		if not value.is_empty():
			spirits.append(value)
var spirit_uses: int
## Time left before the next summon charge comes back.
var spirit_recharge: float
## The current attack goes for a decoy, if there is one.
var decoy_turn := true
var _decoy_next := true
var _burn: float
## The boss is standing in the fire a roll left behind.
var in_fire: bool
## Healing still short of a whole point.
var _mend: float
var _trail: float
var _thorn_wait: float
var _power_was_pressed: bool
var _power2_was_pressed: bool


func _init() -> void:
	boss_max_health = TREE_HEALTH
	floor_number = 1
	resistance = RESISTANCE


func _ready() -> void:
	super()
	label_powers(touch, stats)


static func has_power(of: Dictionary, name: String) -> bool:
	return name in of.cores


## Names the power buttons after the powers in hand.
static func label_powers(controls: Node2D, of: Dictionary) -> void:
	var cores: Array = of.cores
	controls.power_label = POWER_NAMES[cores[0]] if cores.size() > 0 else ""
	controls.power2_label = POWER_NAMES[cores[1]] if cores.size() > 1 else ""


func reset() -> void:
	super()
	# Emptying the tree's health frees the ghost instead of ending the fight.
	boss_health = Health.new(boss_max_health)
	boss_health.died.connect(_tear_free)
	pattern = ForestBrain.new()
	ghost_phase = false
	boss_position = TREE_AT
	boss_radius = TREE_RADIUS
	hazards.clear()
	thorns.clear()
	fires.clear()
	wisp = {}
	lantern = {}
	spirit = {}
	possessed_time = 0.0
	pause_time = PAUSE
	rest_time = 0.0
	cooldowns = {}
	stacks = 0
	stack_time = 0.0
	stun_time = 0.0
	wind_shots = 0
	idle_time = 0.0
	spirit_uses = stats.spirit_uses
	spirit_recharge = 0.0
	decoy_turn = true
	_decoy_next = true
	_burn = 0.0
	in_fire = false
	_mend = 0.0
	_trail = 0.0
	_thorn_wait = 0.0
	_power_was_pressed = false
	_power2_was_pressed = false


func _clear_boss_things() -> void:
	super()
	hazards.clear()
	thorns.clear()
	wisp = {}
	lantern = {}
	possessed_time = 0.0
	rest_time = 0.0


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


## What the boss aims at: a decoy on its turn, otherwise the player.
func target() -> Vector2:
	return spirit.pos if aims_at_decoy() else player_position


func aims_at_decoy() -> bool:
	return decoy_turn and not spirit.is_empty()


## While decoys stand, attacks go to a decoy and to the player by turns. Returns
## whether the attack beginning now is a decoy's.
func take_turn() -> bool:
	decoy_turn = _decoy_next
	_decoy_next = not decoy_turn
	return decoy_turn


func _process(delta: float) -> void:
	var pressed := KeyBindings.is_pressed("power")
	if touch.take_power() or (pressed and not _power_was_pressed):
		use_power()
	_power_was_pressed = pressed
	var second := KeyBindings.is_pressed("power2")
	if touch.take_power2() or (second and not _power2_was_pressed):
		use_power(1)
	_power2_was_pressed = second
	super(delta)


func step(delta: float, direction: Vector2, attacking: bool, dashing: bool = false) -> void:
	if possessed_time > 0.0:
		possessed_time -= delta
		direction = -direction
	if not is_over():
		for name: String in cooldowns:
			cooldowns[name] = maxf(cooldowns[name] - delta, 0.0)
		idle_time += delta
		_recharge_spirits(delta)
	super(delta, direction, attacking, dashing)
	_show_powers()


## Spent summons come back one at a time.
func _recharge_spirits(delta: float) -> void:
	if not has_power(stats, "spirit") or spirit_uses >= stats.spirit_uses:
		return
	spirit_recharge -= delta
	if spirit_recharge <= 0.0:
		spirit_uses += 1
		spirit_recharge = stats.spirit_cooldown


## Tells the power buttons how recharged they are.
func _show_powers() -> void:
	var cores: Array = stats.cores
	if cores.size() > 0:
		touch.power_ready = _power_ready(cores[0])
		touch.power_fraction = power_fraction(cores[0])
		touch.power_count = spirit_uses if cores[0] == "spirit" else 0
	if cores.size() > 1:
		touch.power2_ready = _power_ready(cores[1])
		touch.power2_fraction = power_fraction(cores[1])
		touch.power2_count = spirit_uses if cores[1] == "spirit" else 0


## How recharged a power is. With no spirit left the button stays empty.
func power_fraction(name: String) -> float:
	var left: float = cooldowns.get(name, 0.0)
	match name:
		"ember":
			return 1.0 - clampf(left / stats.burst_cooldown, 0.0, 1.0)
		"gale":
			return 1.0 - clampf(left / stats.gust_cooldown, 0.0, 1.0)
		"spirit":
			# The fill follows the next charge, even while others are in hand.
			if spirit_uses >= stats.spirit_uses:
				return 1.0
			return 1.0 - clampf(spirit_recharge / stats.spirit_cooldown, 0.0, 1.0)
	return 1.0


## Uses the power in the given slot: 0 for the first core's, 1 for the second's.
func use_power(slot: int = 0) -> void:
	var cores: Array = stats.cores
	if is_over() or slot >= cores.size() or not _power_ready(cores[slot]):
		return
	var name: String = cores[slot]
	match name:
		"ember":
			_damage_boss(stacks * stats.burst_damage)
			_heal_player(stacks * stats.cauterize)
			stacks = mini(stacks, stats.kindling)
			stack_time = STACK_TIME
			cooldowns[name] = stats.burst_cooldown
			_add_effect("burst", boss_position, boss_position)
		"gale":
			cooldowns[name] = stats.gust_cooldown
			stun_time = stats.stun_time
			wind_shots = stats.wind_shots
			thorns.clear()
			if ghost_phase:
				var away := player_position.direction_to(boss_position)
				boss_position = _clamp_to_arena(boss_position + away * 120.0, boss_radius)
			_add_effect("gust", player_position, player_position)
		"spirit":
			if spirit_uses == stats.spirit_uses:
				spirit_recharge = stats.spirit_cooldown
			spirit_uses -= 1
			# A new first decoy draws the next attack.
			if spirits.is_empty():
				decoy_turn = true
				_decoy_next = true
			spirits.append({"pos": player_position, "hp": stats.spirit_hp, "tick": stats.spirit_interval})
			_add_effect("summon", player_position, player_position)


func _power_ready(name: String) -> bool:
	var recharged: bool = cooldowns.get(name, 0.0) == 0.0
	match name:
		"ember":
			return stacks > 0 and recharged and not is_vanished()
		"gale":
			return recharged
		"spirit":
			return spirit_uses > 0
	return false


## In the dark only the lantern can be struck; a gust's shots reach anywhere.
func reach_target() -> Dictionary:
	if is_over():
		return {}
	if is_dark():
		var reach: float = GALE_LANTERN_REACH if wind_shots > 0 \
			else stats.range + PLAYER_RADIUS + 20.0
		if player_position.distance_to(lantern.pos) <= reach:
			return {"pos": lantern.pos, "radius": 20.0}
	var gap := player_position.distance_to(boss_position) - boss_radius - PLAYER_RADIUS
	if is_vanished() or (gap > stats.range and wind_shots == 0):
		return {}
	return {"pos": boss_position, "radius": boss_radius}


func _attack() -> void:
	if attack_cooldown > 0.0:
		return
	# Only Gale's gust charges the whip with wind.
	var windy := wind_shots > 0
	if is_dark():
		var reach: float = GALE_LANTERN_REACH if windy else stats.range + PLAYER_RADIUS + 20.0
		if player_position.distance_to(lantern.pos) <= reach:
			_start_cooldown(lantern.pos)
			wind_shots = maxi(wind_shots - 1, 0)
			lantern.hits -= 1
			if lantern.hits <= 0:
				lantern = {}
			return
	var gap := player_position.distance_to(boss_position) - boss_radius - PLAYER_RADIUS
	if is_vanished() or (gap > stats.range and not windy):
		return
	var damage: float = stats.damage
	if windy:
		# Shots reach anywhere but weaken with distance.
		damage *= 1.0 - stats.falloff * clampf((gap - 40.0) / 360.0, 0.0, 1.0)
		damage *= 1.0 + 0.25 * stats.multi
	if idle_time >= 1.5:
		damage *= 1.0 + 0.5 * stats.focus
	# Spent by the swing itself, however long it was saved.
	wind_shots = maxi(wind_shots - 1, 0)
	_hit_boss(damage)
	if has_power(stats, "ember"):
		stacks = mini(stacks + 1, stats.max_stacks)
		stack_time = STACK_TIME
	_start_cooldown(boss_position)


func _hit_boss(base: float) -> void:
	if not spirit.is_empty():
		base *= 1.0 + stats.kinship
	super(base)


## A stun makes the boss vulnerable too.
func vulnerable_stacks() -> int:
	return super() + (stats.exposed_stacks if stun_time > 0.0 else 0)


func vulnerable_fraction() -> float:
	var stunned: float = stun_time / stats.stun_time if stun_time > 0.0 \
		and stats.exposed_stacks > 0 else 0.0
	return maxf(super(), stunned)


## Hurting a stunned boss can heal.
func _damage_boss(amount: int) -> void:
	var stunned := stun_time > 0.0
	# Read from the tally: a blow that frees the ghost brings a new health bar.
	var before := damage_dealt
	super(amount)
	if stunned:
		_heal_player((damage_dealt - before) * stats.storm_heal)


func _heal_player(amount: float) -> void:
	if player_health.is_dead():
		return
	_mend += amount
	var whole := floori(_mend)
	_mend -= whole
	player_health.points = mini(player_health.points + whole, player_health.max_points)


func _start_cooldown(at: Vector2) -> void:
	idle_time = 0.0
	attack_cooldown = stats.cooldown
	facing = 1.0 if at.x >= player_position.x else -1.0
	_add_effect("whip", player_position, at + at.direction_to(player_position) * 16.0)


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
			boss_position.move_toward(target(), GHOST_SPEED * _haste() * delta), boss_radius)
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
			_add_dash(DASHES - 1)


## A dash from where she floats straight through her target, with more to
## follow it, each aimed afresh.
func _add_dash(more: int) -> void:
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


## Lights a lantern in the corner farthest from the player.
func _light_lantern() -> void:
	var far := LANTERN_CORNERS[0]
	for corner in LANTERN_CORNERS:
		if corner.distance_to(player_position) > far.distance_to(player_position):
			far = corner
	lantern = {"pos": far, "hits": LANTERN_HITS, "age": 0.0, "tick": 0.0}


func _add_hazard(kind: ForestBrain.Attack, at: Vector2, radius: float, windup: float,
		damage: int, direction := Vector2.ZERO) -> void:
	windup /= _haste()
	hazards.append({"kind": kind, "pos": at, "radius": radius, "left": windup,
		"windup": windup, "damage": _strength(damage), "dir": direction})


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
		wisp = {}
	elif wisp.left <= 0.0:
		wisp = {}


func _update_lantern(delta: float) -> void:
	if lantern.is_empty():
		return
	lantern.age += delta
	if lantern.age < LANTERN_GRACE:
		return
	lantern.tick -= delta
	if lantern.tick <= 0.0:
		lantern.tick = 0.5
		hurt_player(_strength(LANTERN_DAMAGE))


func _update_fire(delta: float) -> void:
	if stacks > 0:
		stack_time -= delta
		var fury: float = 1.0 + stats.wildfire if stacks >= stats.max_stacks else 1.0
		_burn += stacks * stats.burn_dps * fury * delta
		if stack_time <= 0.0:
			stacks = 0
	if dash_time > 0.0 and stats.trail_dps > 0:
		if fires.is_empty() or fires[-1].pos.distance_to(player_position) > 20.0:
			fires.append({"pos": player_position, "left": 3.0})
	for fire in fires:
		fire.left -= delta
	fires = fires.filter(func(f: Dictionary) -> bool: return f.left > 0.0)
	# Overlapping flames do not add up.
	in_fire = fires.any(func(f: Dictionary) -> bool:
		return f.pos.distance_to(boss_position) <= boss_radius + 20.0)
	if in_fire:
		_trail += stats.trail_dps * delta
	var whole := floori(_burn) + floori(_trail)
	_burn -= floorf(_burn)
	_trail -= floorf(_trail)
	if whole > 0 and not is_vanished():
		_damage_boss(whole)


func _update_spirit(delta: float) -> void:
	# Each stays until it has been struck down, and strikes in its own time.
	for ghost: Dictionary in spirits.duplicate():
		ghost.tick -= delta
		if ghost.tick <= 0.0:
			ghost.tick += stats.spirit_interval
			_aim_spirit(ghost.pos)
			if not is_vanished():
				_spirit_strike(stats.spirit_damage)
				_add_effect("bolt", ghost.pos + Vector2(0, -16), boss_position)


## A boss with more than one body picks here which one a spirit reaches.
func _aim_spirit(_from: Vector2) -> void:
	pass


## Damage dealt by the spirit, which can heal its summoner.
func _spirit_strike(amount: int) -> void:
	var before := damage_dealt
	_damage_boss(amount)
	var health := player_health.points
	_heal_player((damage_dealt - before) * stats.siphon)
	# Said over the player's head, so that the siphon is seen to work.
	if player_health.points > health:
		numbers.append({"amount": player_health.points - health, "age": 0.0, "crit": false,
			"heal": true, "pos": player_position + Vector2(0, -44)})


## Takes a hit off a spirit: the newest unless another is named.
func _hit_spirit(ghost: Dictionary = {}) -> void:
	if ghost.is_empty():
		ghost = spirit
	if ghost.is_empty():
		return
	ghost.hp -= 1
	if ghost.hp <= 0:
		_end_spirit(ghost)


func _end_spirit(ghost: Dictionary) -> void:
	var at: Vector2 = ghost.pos
	spirits.erase(ghost)
	if stats.gift_damage == 0:
		return
	_add_effect("slam", at, at)
	_aim_spirit(at)
	if not is_vanished() and at.distance_to(boss_position) <= GIFT_RADIUS + boss_radius:
		_spirit_strike(stats.gift_damage)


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
		draw_circle(lantern.pos, 30, Color(0.7, 0.4, 1.0, 0.09))
		Art.lantern(self, lantern.pos, DARK_LANTERN)
		if fall_progress() >= 0.0:
			Art.fallen(self, player_position, facing, fall_progress(), DARK_PLAYER)
		else:
			Art.explorer(self, player_position, facing, stride, DARK_PLAYER)
		_draw_text("Break the lantern!", 110, 20)
	# Warning zones are drawn last so that they glow even in the dark.
	_draw_hazards()
	if not wisp.is_empty():
		draw_circle(wisp.pos, 16 + sin(anim_time * 10.0) * 3.0, Color(0.6, 1.0, 0.5, 0.35))
		draw_circle(wisp.pos, 7, Color(0.85, 1.0, 0.8))

	_draw_hud()


func boss_effects() -> Array[Dictionary]:
	var list := super()
	if stacks > 0:
		list.append({"icon": "burn", "fraction": stack_time / STACK_TIME, "count": stacks})
	if stun_time > 0.0:
		list.append({"icon": "stun", "fraction": stun_time / stats.stun_time, "count": 0})
	if in_fire:
		list.append({"icon": "trail", "fraction": 1.0, "count": 0})
	if not spirit.is_empty():
		list.append({"icon": "taunt", "fraction": float(spirit.hp) / stats.spirit_hp,
			"count": spirits.size()})
	return list


func player_effects() -> Array[Dictionary]:
	var list := super()
	if wind_shots > 0:
		list.append({"icon": "wind", "fraction": float(wind_shots) / stats.wind_shots,
			"count": wind_shots})
	if possessed_time > 0.0:
		list.append({"icon": "possessed", "fraction": possessed_time / POSSESSED_TIME, "count": 0})
	return list


func _draw_mother() -> void:
	var hit := maxf(effect_progress("whip"), effect_progress("strike"))
	var tint := Color(1.4, 0.65, 0.65) if is_furious() else Color.WHITE
	if hit >= 0.0 and hit < 0.5:
		tint = Color(1.6, 1.6, 1.6)
	if not ghost_phase:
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
