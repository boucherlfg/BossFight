extends "res://scripts/arena.gd"
## The powers a core grants, on top of a fight's own rules. Every floor's arena
## builds on this; used by itself it is the guardian's fight with powers in hand.

const STACK_TIME := 5.0
## A dying decoy's parting blast reaches this far.
const GIFT_RADIUS := 120.0
const POWER_NAMES := {"ember": "BURST", "gale": "GUST", "spirit": "SPIRIT"}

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
## Fire strikes in ticks, so that its numbers show what it is worth.
const BURN_TICK := 0.5
var _burning_for := 0.0
## The boss is standing in the fire a roll left behind.
var in_fire: bool
## Healing still short of a whole point.
var _mend: float
var _trail: float
var _power_was_pressed: bool
var _power2_was_pressed: bool
var _power3_was_pressed: bool


func _ready() -> void:
	super()
	label_powers(touch, stats)


## B both leaves a menu and casts: still held, it must not do both.
func swallow_held() -> void:
	super()
	_power_was_pressed = true
	_power2_was_pressed = true
	_power3_was_pressed = true


static func has_power(of: Dictionary, name: String) -> bool:
	return name in of.cores


## Names the power buttons after the powers in hand.
static func label_powers(controls: Node2D, of: Dictionary) -> void:
	var cores: Array = of.cores
	controls.power_label = POWER_NAMES[cores[0]] if cores.size() > 0 else ""
	controls.power2_label = POWER_NAMES[cores[1]] if cores.size() > 1 else ""
	controls.power3_label = POWER_NAMES[cores[2]] if cores.size() > 2 else ""


func reset() -> void:
	super()
	fires.clear()
	spirit = {}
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
	_burning_for = 0.0
	in_fire = false
	_mend = 0.0
	_trail = 0.0
	_power_was_pressed = false
	_power2_was_pressed = false
	_power3_was_pressed = false


func step(delta: float, direction: Vector2, attacking: bool, dashing: bool = false) -> void:
	if not is_over():
		for name: String in cooldowns:
			cooldowns[name] = maxf(cooldowns[name] - delta, 0.0)
		idle_time += delta
		_recharge_spirits(delta)
	super(delta, direction, attacking, dashing)
	_show_powers()


## Nothing is about to land while the boss is stunned.
func is_dodge_window() -> bool:
	return stun_time <= 0.0 and super()


## The gust puts a bow in the player's hands for as long as its shots last.
func holds_bow() -> bool:
	return wind_shots > 0


## What a gust does to the floor itself as it blows.
func _gust_blows() -> void:
	pass


## A gust's shots reach anywhere.
func reach_target() -> Dictionary:
	var gap := player_position.distance_to(boss_position) - boss_radius - PLAYER_RADIUS
	if is_over() or is_vanished() or (gap > stats.range and wind_shots == 0):
		return {}
	return {"pos": boss_position, "radius": boss_radius}


func _attack() -> void:
	if attack_cooldown > 0.0:
		return
	# Only Gale's gust charges the whip with wind.
	var windy := wind_shots > 0
	var gap := player_position.distance_to(boss_position) - boss_radius - PLAYER_RADIUS
	if is_vanished() or (gap > stats.range and not windy):
		return
	var damage: float = stats.damage
	if windy:
		# Shots reach anywhere, and a sharpshooter's hit harder the further they fly.
		damage *= 1.0 + stats.sharp * clampf((gap - 40.0) / 360.0, 0.0, 1.0)
		damage *= 1.0 + 0.25 * stats.multi
	if idle_time >= 1.5:
		damage *= 1.0 + 0.5 * stats.focus
	# Spent by the swing itself, however long it was saved.
	wind_shots = maxi(wind_shots - 1, 0)
	_hit_boss(damage)
	# Each arrow stuns what it hits.
	if windy:
		stun_time = stats.stun_time
	if has_power(stats, "ember"):
		stacks = mini(stacks + 1, stats.max_stacks)
		stack_time = STACK_TIME
	_start_cooldown(boss_position, windy)


## The guardian, with powers about: its pattern waits out a stun, and it goes for
## decoys by turns.
func _update_boss(delta: float) -> void:
	_update_fire(delta)
	_update_spirit(delta)
	if is_over():
		return
	if stun_time > 0.0:
		stun_time -= delta
		return
	super(delta)


func _after_strike() -> void:
	for ghost: Dictionary in spirits.duplicate():
		if boss_brain.hits(ghost.pos, PLAYER_RADIUS):
			_hit_spirit(ghost)
	take_turn()


func player_effects() -> Array[Dictionary]:
	var list := super()
	if wind_shots > 0:
		list.append({"icon": "wind", "fraction": float(wind_shots) / stats.wind_shots,
			"count": wind_shots})
	return list


func _draw_under() -> void:
	for fire in fires:
		Art.flame(self, fire.pos, anim_time)


func _draw_allies() -> void:
	for ghost in spirits:
		Art.decoy(self, ghost, facing)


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
	var third := KeyBindings.is_pressed("power3")
	if touch.take_power3() or (third and not _power3_was_pressed):
		use_power(2)
	_power3_was_pressed = third
	super(delta)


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
	if cores.size() > 2:
		touch.power3_ready = _power_ready(cores[2])
		touch.power3_fraction = power_fraction(cores[2])
		touch.power3_count = spirit_uses if cores[2] == "spirit" else 0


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


## Uses the power in the given slot: 0 for the first core's, 1 for the second's, 2
## for the third's.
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
			wind_shots = stats.wind_shots
			_gust_blows()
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


func _hit_boss(base: float) -> void:
	# More for every spirit standing.
	base *= 1.0 + stats.kinship * spirits.size()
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


func _start_cooldown(at: Vector2, windy := false) -> void:
	idle_time = 0.0
	attack_cooldown = stats.cooldown
	facing = 1.0 if at.x >= player_position.x else -1.0
	_add_effect("whip", player_position, at + at.direction_to(player_position) * 16.0)
	# A shot from the bow counts as the whip's blow, but looks like an arrow.
	effects[-1].bow = windy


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
	if _burn + _trail <= 0.0:
		return
	_burning_for += delta
	# The last tick comes early rather than never, once the flames are out.
	if _burning_for < BURN_TICK - 0.001 and (stacks > 0 or in_fire):
		return
	_burning_for = 0.0
	var whole := floori(_burn + 0.001) + floori(_trail + 0.001)
	_burn = maxf(_burn - floorf(_burn + 0.001), 0.0)
	_trail = maxf(_trail - floorf(_trail + 0.001), 0.0)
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
