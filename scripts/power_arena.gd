extends "res://scripts/arena.gd"
## The powers a core grants, on top of a fight's own rules. Every floor's arena
## builds on this; used by itself it is the guardian's fight with powers in hand.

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
var stun_time: float
## Gale's arrows in hand. A spent one comes back each time the gust recharges.
var gale_uses: int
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
var _trailing_for := 0.0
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
	stun_time = 0.0
	gale_uses = stats.gale_uses
	idle_time = 0.0
	spirit_uses = stats.spirit_uses
	spirit_recharge = 0.0
	decoy_turn = true
	_decoy_next = true
	_trailing_for = 0.0
	in_fire = false
	_mend = 0.0
	_trail = 0.0
	_power_was_pressed = false
	_power2_was_pressed = false
	_power3_was_pressed = false


func step(delta: float, direction: Vector2, attacking: bool, dashing: bool = false) -> void:
	if not is_over():
		for name: String in cooldowns:
			var waiting: float = cooldowns[name]
			cooldowns[name] = maxf(waiting - delta, 0.0)
			if name == "ember" and waiting > 0.0 and cooldowns[name] == 0.0:
				Sound.play("power_ready")
		idle_time += delta
		_recharge_spirits(delta)
		_recharge_gale()
	super(delta, direction, attacking, dashing)
	_show_powers()


## Nothing is about to land while the boss is stunned.
func is_dodge_window() -> bool:
	return stun_time <= 0.0 and super()


## The bow is in hand while an arrow is on its way.
func holds_bow() -> bool:
	return effects.any(func(e: Dictionary) -> bool: return e.kind == "whip" and e.get("bow", false))


func _attack() -> void:
	if attack_cooldown > 0.0:
		return
	var gap := player_position.distance_to(boss_position) - boss_radius - PLAYER_RADIUS
	if is_vanished() or gap > stats.range:
		return
	_strike_boss(stats.damage)
	_start_cooldown(boss_position)


## A blow reaching the boss, by whip or by arrow.
func _strike_boss(damage: float) -> void:
	if idle_time >= 1.5:
		damage *= 1.0 + 0.5 * stats.focus
	_hit_boss(damage)
	if has_power(stats, "ember"):
		# Ember's own hits stop at its limit, whatever else is burning.
		var added := 1 if ember_stacks < stats.max_stacks else 0
		ember_stacks += added
		add_stacks(added, STACK_TIME)


## Whether an arrow has something to fly to.
func _can_shoot() -> bool:
	return not is_vanished() and not is_transforming()


## Gale's arrow: it reaches anywhere, stuns what it hits, and leaves the whip's
## own cooldown alone.
func _shoot_arrow() -> void:
	var gap := player_position.distance_to(boss_position) - boss_radius - PLAYER_RADIUS
	# A sharpshooter's arrows hit harder the further they fly.
	var damage: float = stats.damage * (1.0 + 0.25 * stats.multi) \
		* (1.0 + stats.sharp * clampf((gap - 40.0) / 360.0, 0.0, 1.0))
	_strike_boss(damage)
	# A boss changing form shakes off a stun.
	if not is_transforming():
		stun_time = stats.stun_time
		Sound.play("stun")
	_add_shot(boss_position, true)


func _interrupt_boss() -> void:
	stun_time = 0.0
	super()


## The whip's reach, round a boss of any size.
func reach_target() -> Dictionary:
	var gap := player_position.distance_to(boss_position) - boss_radius - PLAYER_RADIUS
	if is_over() or is_vanished() or gap > stats.range:
		return {}
	return {"pos": boss_position, "radius": boss_radius}


## What a gust does to the floor itself as it blows.
func _gust_blows() -> void:
	pass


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
		Sound.play("power_ready")
		spirit_recharge = stats.spirit_cooldown


## Spent arrows come back one at a time, each after the gust's cooldown, which is
## kept with the other powers'.
func _recharge_gale() -> void:
	if not has_power(stats, "gale") or gale_uses >= stats.gale_uses \
			or cooldowns.get("gale", 0.0) > 0.0:
		return
	gale_uses += 1
	Sound.play("power_ready")
	if gale_uses < stats.gale_uses:
		cooldowns["gale"] = stats.gust_cooldown


## How many uses of a power are in hand, for those that have charges.
func charges(name: String) -> int:
	match name:
		"gale":
			return gale_uses
		"spirit":
			return spirit_uses
	return 0


## Tells the power buttons how recharged they are.
func _show_powers() -> void:
	var cores: Array = stats.cores
	if cores.size() > 0:
		touch.power_ready = _power_ready(cores[0])
		touch.power_fraction = power_fraction(cores[0])
		touch.power_count = charges(cores[0])
	if cores.size() > 1:
		touch.power2_ready = _power_ready(cores[1])
		touch.power2_fraction = power_fraction(cores[1])
		touch.power2_count = charges(cores[1])
	if cores.size() > 2:
		touch.power3_ready = _power_ready(cores[2])
		touch.power3_fraction = power_fraction(cores[2])
		touch.power3_count = charges(cores[2])


## How recharged a power is. With no spirit left the button stays empty.
func power_fraction(name: String) -> float:
	var left: float = cooldowns.get(name, 0.0)
	match name:
		"ember":
			return 1.0 - clampf(left / stats.burst_cooldown, 0.0, 1.0)
		"gale":
			# Like the spirits', the fill follows the next charge.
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
			# Only Ember's stacks go up; the rest keep burning.
			var spent := ember_stacks
			_damage_boss(spent * stats.burst_damage)
			_heal_player(spent * stats.cauterize)
			ember_stacks = mini(spent, stats.kindling)
			stacks -= spent - ember_stacks
			stack_time = maxf(stack_time, STACK_TIME)
			cooldowns[name] = stats.burst_cooldown
			_add_effect("burst", boss_position, boss_position)
			Sound.play("ember_burst")
		"gale":
			if gale_uses == stats.gale_uses:
				cooldowns[name] = stats.gust_cooldown
			gale_uses -= 1
			_gust_blows()
			_add_effect("gust", player_position, player_position)
			Sound.play("gale_arrow")
			_shoot_arrow()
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
			Sound.play("spirit_summon")


func _power_ready(name: String) -> bool:
	var recharged: bool = cooldowns.get(name, 0.0) == 0.0
	match name:
		"ember":
			return ember_stacks > 0 and recharged and not is_vanished() \
				and not is_transforming()
		"gale":
			return gale_uses > 0 and _can_shoot()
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
	if whole > 0 and player_health.points < player_health.max_points:
		Sound.play("heal")
	player_health.points = mini(player_health.points + whole, player_health.max_points)


func _start_cooldown(at: Vector2) -> void:
	Sound.play("whip")
	attack_cooldown = stats.cooldown
	_add_shot(at, false)


## The blow as it is seen: the whip's lash, or an arrow from the bow.
func _add_shot(at: Vector2, arrow: bool) -> void:
	idle_time = 0.0
	facing = 1.0 if at.x >= player_position.x else -1.0
	_add_effect("whip", player_position, at + at.direction_to(player_position) * 16.0)
	effects[-1].bow = arrow


## The fire a dash leaves behind, apart from the stacks on the boss.
func _update_fire(delta: float) -> void:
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
	if _trail <= 0.0:
		return
	_trailing_for += delta
	if _trailing_for < BURN_TICK - 0.001 and in_fire:
		return
	_trailing_for = 0.0
	var whole := floori(_trail + 0.001)
	_trail = maxf(_trail - whole, 0.0)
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
				Sound.play("spirit_strike")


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
	Sound.play("spirit_death")
	if stats.gift_damage == 0:
		return
	_add_effect("slam", at, at)
	_aim_spirit(at)
	if not is_vanished() and at.distance_to(boss_position) <= GIFT_RADIUS + boss_radius:
		_spirit_strike(stats.gift_damage)


func boss_effects() -> Array[Dictionary]:
	var list := super()
	if stun_time > 0.0:
		list.append({"icon": "stun", "fraction": stun_time / stats.stun_time, "count": 0})
	if in_fire:
		list.append({"icon": "trail", "fraction": 1.0, "count": 0})
	if not spirit.is_empty():
		list.append({"icon": "taunt", "fraction": float(spirit.hp) / stats.spirit_hp,
			"count": spirits.size()})
	return list
