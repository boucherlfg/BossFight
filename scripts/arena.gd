extends Node2D
## One fight: owns its state and draws it. It announces deaths and leaves the
## game to decide what they mean: the fight goes on until end_fight() is called.

signal boss_died
signal player_died
## The player walked through the door that opens once the core is picked up.
signal exited
const Sound := preload("res://scripts/sound.gd")
const KeyBindings := preload("res://scripts/key_bindings.gd")

const Health := preload("res://scripts/health.gd")
const BossBrain := preload("res://scripts/boss_brain.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const Art := preload("res://scripts/art.gd")

const BOUNDS := Rect2(20, 60, 920, 460)
## Both bars are 300 by 18. The boss bar leaves the corner to the two icons.
const BOSS_BAR := Vector2(550, 24)
## The boss's effects end under the right end of its health bar.
const EFFECTS_END := Vector2(850, 50)
const POWER_EFFECTS: Array[String] = ["burst", "gust", "summon"]
## The cooldown icons, under the player's health. The player's effects follow on
## to their right.
const ABILITIES_AT := Vector2(20, 50)
const EFFECTS_GAP := 10.0
const PLAYER_RADIUS := 14.0
const BOSS_RADIUS := 40.0
const BOSS_HEALTH := 3000
const BOSS_SPEED := 130.0
const RAGE_TIME := 60.0
## Share of full health the rage takes each second, and how fast that share grows.
const RAGE_DRAIN := 0.02
const RAGE_DRAIN_GROWTH := 0.01
const DASH_TIME := 0.15
const DASH_SPEED_FACTOR := 4.0
const REVIVE_SAFE_TIME := 1.5
## How long the knees take to give way.
const FALL_TIME := 0.5
## The core needs a moment to drop before it can be picked up.
const CORE_DROP_TIME := 0.6
const CORE_REACH := 30.0
const DOOR_AT := Vector2(480, 93)
const DOORWAY := Rect2(450, 60, 60, 36)
## A perfect roll leaves an impact behind.
const IMPACT_DELAY := 0.25
const IMPACT_RADIUS := 150.0
## How long each animation lasts, in seconds.
## Each stack of vulnerability adds this share to the damage the boss takes.
const VULNERABLE_STACK := 0.05
## The guardian's charge carries the player off the way it was going.
const CHARGE_KNOCK_SPEED := 750.0
const CHARGE_KNOCK_TIME := 0.18
## Burn stacks strike in ticks, so that their numbers show what they are worth.
const BURN_TICK := 0.5
## How long stacks last after the latest one is added.
const STACK_TIME := 5.0
## The wound a critical opens.
const WOUND_TIME := 3.0
## A boss changing form shows it for this long, and cannot be hurt meanwhile.
const TRANSFORM_TIME := 2.0
## A stone shield spent leaves at least this long a moment of safety.
const SHIELD_SAFE_TIME := 0.5
const PATIENCE := 2.0
const GRUDGE_TIME := 4.0
const TAILWIND_TIME := 1.5
## How long a damage number floats.
const NUMBER_TIME := 0.8
## How far, in pixels, the view jolts when the player is hurt.
const SHAKE := 6.0

const HEARTBEAT_FROM := 10.0
const WARNINGS := {BossBrain.Attack.SLAM: "warn_slam", BossBrain.Attack.CHARGE: "warn_charge",
	BossBrain.Attack.METEOR: "warn_meteor"}
const STRIKES := {BossBrain.Attack.SLAM: "golem_slam", BossBrain.Attack.CHARGE: "golem_charge",
	BossBrain.Attack.METEOR: "golem_meteor"}
const EFFECT_TIME := {"whip": 0.2, "strike": 0.2, "slam": 0.45, "charge": 0.22, "boulder": 0.45, "sweep": 0.4, "hurt": 0.3, "crit": 0.45,
	"burst": 0.5, "gust": 0.55, "summon": 0.6, "bolt": 0.3}

const ATTACK_COLORS := {
	BossBrain.Attack.SLAM: Color(1.0, 0.2, 0.2, 0.3),
	BossBrain.Attack.CHARGE: Color(1.0, 0.8, 0.2, 0.3),
	BossBrain.Attack.METEOR: Color(0.8, 0.3, 1.0, 0.3),
}

## Set before adding the arena to the tree, or call reset() after changing it.
var stats: Dictionary = SkillTree.new().stats()

var touch: TouchControls
## Changed by later floors before reset().
var boss_max_health := BOSS_HEALTH
var boss_radius := BOSS_RADIUS
## Starts true, so that a key already down has to be let go first.
var _attack_was_held := true
## Health the rage has taken but not yet a whole point of.
var _rage_bite: float
## Rage time of this run, with the hourglass.
var rage_limit: float
## Replaceable so that tests can pick the outcome of chances.
var rng := RandomNumberGenerator.new()
## Relics earned on top of the damage, from criticals and combos.
var bonus_relics: int
## Critical hits landed, so that their numbers can be told apart.
var crits: int
## The share of every blow the boss shrugs off.
var resistance := 0.0
## 0 for the cave, 1 for the temple, 2 for the forest, 3 for the drowned temple.
var floor_number := 1
## Every guardian but the last leaves a core behind.
var drops_core := true
var core_position: Vector2
var core_age: float
var core_taken: bool
var _left: bool
var combo: int
var combo_left: float
var bandage_count: int
var weak_left: float
## {pos, left}, or empty: the impact a perfect roll leaves behind.
var impact := {}
var _roll_from: Vector2
var _roll_age: float
var _roll_rewarded: bool
var player_position: Vector2
var boss_position: Vector2
var player_health: Health
var boss_health: Health
var boss_brain: BossBrain
var damage_dealt: int
var revives_left: int
var elapsed: float
var attack_cooldown: float
var dash_charges: int
## Time left before the next roll charge comes back.
var dash_recharge: float
var _dash_was_pressed: bool
var _dash_has_hit: bool
var dash_time: float
var safe_time: float
## Running animations: {kind, age, from, to}. They never affect the rules.
var effects: Array[Dictionary] = []
## Damage numbers over the boss: {amount, age, crit, pos}. Healing seen on the
## player is listed here too, marked "heal".
var numbers: Array[Dictionary] = []
## A shove, and how long it still carries the player.
var knock := Vector2.ZERO
var knock_left := 0.0
## Burn stacks on the boss, fed by Ember's hits and by Bleeding Edge's criticals.
var stacks := 0
## How many of those are Ember's: only they are limited, and only they explode.
var ember_stacks := 0
var stack_time := 0.0
var _burn := 0.0
var _burning_for := 0.0
var wound_left := 0.0
## How much of the boss's transformation is still to play.
var transform_left := 0.0
## The furthest form it has taken.
var _form := 0
## Stone shields in hand, and the time left before the next comes back.
var shields := 0
var shield_wait := 0.0
## How long since the last swing.
var patience := 0.0
var grudge_left := 0.0
var tailwind_left := 0.0
## The blow being dealt is a critical one.
var _critical := false
var anim_time: float
var facing := 1.0
var stride: float
var _dash_direction: Vector2
var _over: bool
var _won: bool
## Time since the player died.
var death_age: float


## What the player's steps sound like here.
var footing_sound := "step_stone"
var _beat_wait := 0.0


func _ready() -> void:
	touch = TouchControls.new()
	touch.dash_unlocked = stats.dash
	add_child(touch)
	reset()


func reset() -> void:
	player_position = Vector2(200, 290)
	boss_position = Vector2(700, 290)
	player_health = Health.new(stats.health)
	boss_health = Health.new(boss_max_health)
	player_health.died.connect(player_died.emit)
	boss_health.died.connect(boss_died.emit)
	boss_brain = BossBrain.new()
	boss_brain.bounds = BOUNDS
	_rage_bite = 0.0
	_beat_wait = 0.0
	damage_dealt = 0
	revives_left = stats.revives
	elapsed = 0.0
	attack_cooldown = 0.0
	dash_charges = stats.dash_charges
	dash_recharge = 0.0
	_dash_was_pressed = false
	_dash_has_hit = false
	dash_time = 0.0
	safe_time = 0.0
	numbers.clear()
	_critical = false
	knock_left = 0.0
	stacks = 0
	ember_stacks = 0
	stack_time = 0.0
	_burn = 0.0
	_burning_for = 0.0
	wound_left = 0.0
	transform_left = 0.0
	_form = 0
	shields = stats.shields
	shield_wait = 0.0
	patience = 0.0
	grudge_left = 0.0
	tailwind_left = 0.0
	touch.ready_fraction = 1.0
	touch.dash_fraction = 1.0
	touch.power_fraction = 1.0
	_over = false
	_won = false
	death_age = 0.0
	rage_limit = RAGE_TIME + stats.extra_time
	bonus_relics = 0
	crits = 0
	core_position = Vector2.ZERO
	core_age = 0.0
	core_taken = false
	_left = false
	combo = 0
	combo_left = 0.0
	bandage_count = 0
	weak_left = 0.0
	impact = {}
	_roll_from = Vector2.ZERO
	_roll_age = 100.0
	_roll_rewarded = true
	effects.clear()
	anim_time = 0.0
	facing = 1.0
	stride = 0.0
	queue_redraw()


func is_over() -> bool:
	return _over


## How far the player has collapsed, from 0 to 1, or -1 while still standing.
func fall_progress() -> float:
	if not _over or _won:
		return -1.0
	return minf(death_age / FALL_TIME, 1.0)


## Stops the fight. Only the first call counts.
func end_fight(won: bool) -> void:
	if _over:
		return
	_over = true
	_won = won
	# These stop counting down now, and would leave the player see-through.
	safe_time = 0.0
	dash_time = 0.0
	Sound.play("boss_death" if won else "death")
	if won:
		_clear_boss_things()
		if drops_core:
			core_position = boss_position
			_add_effect("boulder", boss_position, boss_position)
	queue_redraw()


func give_up() -> void:
	if not is_over():
		player_health.damage(player_health.points)


func _process(delta: float) -> void:
	var dash_tapped := touch.take_dash()
	if KeyBindings.is_pressed("give_up"):
		give_up()
		return
	step(delta, (_read_direction() + touch.direction()).limit_length(1.0),
		attack_pressed(KeyBindings.is_pressed("attack"), touch.take_action_tap()),
		KeyBindings.is_pressed("roll") or dash_tapped)


## Buttons already down have to be let go before they count.
func swallow_held() -> void:
	_attack_was_held = true
	_dash_was_pressed = true


## One attack per press: holding the key or the button does not repeat it.
func attack_pressed(held: bool, tapped: bool) -> bool:
	var pressed := tapped or (held and not _attack_was_held)
	_attack_was_held = held
	return pressed


## One simulation tick, independent of the Input singleton.
func step(delta: float, direction: Vector2, attacking: bool, dashing: bool = false) -> void:
	_animate(delta)
	_shake()
	if is_over():
		if not _won:
			death_age += delta
		if _won and drops_core:
			_walk_after_victory(delta, direction, dashing)
		queue_redraw()
		return

	elapsed += delta
	attack_cooldown = maxf(attack_cooldown - delta, 0.0)
	_recharge_dash(delta)
	_roll_age += delta
	weak_left = maxf(weak_left - delta, 0.0)
	combo_left = maxf(combo_left - delta, 0.0)
	if combo_left == 0.0:
		combo = 0
	safe_time = maxf(safe_time - delta, 0.0)
	wound_left = maxf(wound_left - delta, 0.0)
	grudge_left = maxf(grudge_left - delta, 0.0)
	tailwind_left = maxf(tailwind_left - delta, 0.0)
	patience += delta
	_recharge_shield(delta)
	_update_burn(delta)

	_move_player(delta, direction, dashing)
	_carry_knock(delta)
	_separate()
	if attacking and not is_over():
		_attack()
	_update_touch()
	if not is_over():
		if is_transforming():
			transform_left = maxf(transform_left - delta, 0.0)
			_update_transformation(delta)
		else:
			_update_boss(delta)
	# A boss that lands on the player shoulders them out from under it.
	_separate()
	if not is_over():
		_update_impact(delta)
	if elapsed >= rage_limit and not is_over():
		_drain_rage(delta)
	_beat(delta)

	queue_redraw()


func _recharge_shield(delta: float) -> void:
	if shields >= stats.shields:
		return
	shield_wait -= delta
	if shield_wait <= 0.0:
		shields += 1
		shield_wait = stats.shield_recharge


## A heartbeat through the last ten seconds, quickening until time is up.
func _beat(delta: float) -> void:
	if is_over() or rage_left() > HEARTBEAT_FROM:
		return
	_beat_wait -= delta
	if _beat_wait <= 0.0:
		_beat_wait = lerpf(0.45, 1.0, rage_left() / HEARTBEAT_FROM)
		Sound.play("heartbeat")


## What is heard without end here: the place itself, and what is going on in it.
func sound_loops() -> Array[String]:
	var list: Array[String] = [ambience()]
	if not is_over():
		if stacks > 0:
			list.append("burn_loop")
		if is_raging():
			list.append("instant_death")
	return list


func ambience() -> String:
	return "amb_jungle"


## Adds burn stacks, and keeps them all alight for at least this long.
func add_stacks(count: int, time: float) -> void:
	stacks += count
	stack_time = maxf(stack_time, time)


func _update_burn(delta: float) -> void:
	if is_over():
		return
	if stacks > 0:
		stack_time -= delta
		var fury: float = 1.0 + stats.wildfire if ember_stacks >= stats.max_stacks else 1.0
		_burn += stacks * stats.burn_dps * fury * delta
		if stack_time <= 0.0:
			stacks = 0
			ember_stacks = 0
	if _burn <= 0.0:
		return
	_burning_for += delta
	# The last tick comes early rather than never, once the flames are out.
	if _burning_for < BURN_TICK - 0.001 and stacks > 0:
		return
	_burning_for = 0.0
	var whole := floori(_burn + 0.001)
	_burn = maxf(_burn - whole, 0.0)
	if whole > 0 and not is_vanished():
		_damage_boss(whole)


## Only the forest and beyond have bosses that slip out of reach.
func is_vanished() -> bool:
	return false


## Throws the player that way for a moment, on top of their own steps.
func knock_back(velocity: Vector2, time: float) -> void:
	knock = velocity * (1.0 - stats.footing)
	knock_left = time


func _carry_knock(delta: float) -> void:
	if knock_left <= 0.0:
		return
	var push := minf(delta, knock_left)
	knock_left -= push
	player_position = _clamp_to_arena(player_position + knock * push, PLAYER_RADIUS)


## Slow at first, then faster and faster. It ignores armor, dashes and revives.
func _drain_rage(delta: float) -> void:
	var raging := elapsed - rage_limit
	_rage_bite += player_health.max_points * (RAGE_DRAIN + RAGE_DRAIN_GROWTH * raging) * delta
	var whole := floori(_rage_bite)
	_rage_bite -= whole
	if whole > 0:
		player_health.damage(whole)


func rage_left() -> float:
	return maxf(rage_limit - elapsed, 0.0)


## The time left before the rage, as minutes and seconds.
func timer_text() -> String:
	var seconds := ceili(rage_left())
	return "%d:%02d" % [seconds / 60, seconds % 60]


## The time is up: the screen flashes red from here on.
func is_raging() -> bool:
	return rage_left() <= 0.0


## Swings from 0 to 1 and back twice a second.
func _pulse() -> float:
	return 0.5 + 0.5 * sin(anim_time * TAU * 2.0)


## Darkens as the rage nears, then pulses red once it starts. A death lifts it.
func vignette_color() -> Color:
	if is_over():
		return Color(0, 0, 0, 0)
	if is_raging():
		var pulse := _pulse()
		return Color(0.5 * pulse, 0.0, 0.0, 0.45 + 0.15 * pulse)
	return Color(0, 0, 0, 0.9 * clampf(elapsed / rage_limit, 0.0, 1.0))


func hurt_player(amount: int) -> void:
	if is_over() or dash_time > 0.0 or safe_time > 0.0:
		return
	var taken: float = amount * (1.0 - stats.armor)
	if in_last_stand():
		taken *= 1.0 - stats.stand_resist
	if rng.randf() < stats.ward_chance:
		taken *= 1.0 - stats.ward_block
		_add_effect("strike", player_position, player_position)
		Sound.play("shield")
	if roundi(taken) == 0:
		return
	# A stone shield takes the whole blow.
	if shields > 0:
		if shields == stats.shields:
			shield_wait = stats.shield_recharge
		shields -= 1
		safe_time = maxf(stats.grace, SHIELD_SAFE_TIME)
		_add_effect("strike", player_position, player_position)
		Sound.play("shield")
		return
	_add_effect("hurt", player_position, player_position)
	Sound.play("hurt")
	if stats.grudge_bonus > 0.0:
		grudge_left = GRUDGE_TIME
	# A revive steps in before the blow lands, so no death is announced.
	if roundi(taken) >= player_health.points and revives_left > 0:
		revives_left -= 1
		player_health.points = player_health.max_points / 2
		safe_time = REVIVE_SAFE_TIME
		Sound.play("revive")
		return
	player_health.damage(roundi(taken))
	# Second Wind: a moment in which nothing else can land.
	safe_time = stats.grace


## A small harm that keeps coming, such as standing in something foul. It passes
## stone shields by and grants no moment of safety afterwards.
func hurt_over_time(amount: int) -> void:
	if is_over() or dash_time > 0.0 or safe_time > 0.0:
		return
	var taken := maxi(roundi(amount * (1.0 - stats.armor)), 1)
	if taken >= player_health.points and revives_left > 0:
		revives_left -= 1
		player_health.points = player_health.max_points / 2
		safe_time = REVIVE_SAFE_TIME
		Sound.play("revive")
		return
	player_health.damage(taken)


## With the guardian gone, walk over its core, then through the door.
func _walk_after_victory(delta: float, direction: Vector2, dashing: bool) -> void:
	_recharge_dash(delta)
	_move_player(delta, direction, dashing)
	_update_touch()
	core_age += delta
	if not core_taken:
		core_taken = core_age >= CORE_DROP_TIME \
			and player_position.distance_to(core_position) <= CORE_REACH
		if core_taken:
			Sound.play("core_pickup")
			Sound.play("door_open")
	elif not _left and DOORWAY.has_point(player_position):
		_left = true
		exited.emit()


## Tells the on-screen buttons how recharged they are.
func _update_touch() -> void:
	touch.ready_fraction = 1.0 - clampf(attack_cooldown / stats.cooldown, 0.0, 1.0)
	touch.in_range = not reach_target().is_empty()
	touch.dash_ready = dash_charges > 0
	touch.dash_count = dash_charges
	# The fill follows the next charge, even while others are still in hand.
	touch.dash_fraction = 1.0 if dash_charges >= stats.dash_charges \
		else 1.0 - clampf(dash_recharge / stats.dash_cooldown, 0.0, 1.0)
	touch.queue_redraw()


## Nothing the boss made outlives it: warnings, summons and curses.
func _clear_boss_things() -> void:
	boss_brain = BossBrain.new()
	boss_brain.bounds = BOUNDS
	effects = effects.filter(func(e: Dictionary) -> bool: return e.kind != "charge")


## Charges come back one at a time.
func _recharge_dash(delta: float) -> void:
	if dash_charges >= stats.dash_charges:
		return
	dash_recharge -= delta
	if dash_recharge <= 0.0:
		dash_charges += 1
		dash_recharge = stats.dash_cooldown


func _move_player(delta: float, direction: Vector2, dashing: bool) -> void:
	# A held key rolls once, so that it does not empty every charge.
	var pressed := dashing and not _dash_was_pressed
	_dash_was_pressed = dashing
	if pressed and stats.dash and dash_charges > 0 and dash_time == 0.0 \
			and direction != Vector2.ZERO:
		if dash_charges == stats.dash_charges:
			dash_recharge = stats.dash_cooldown
		dash_charges -= 1
		dash_time = DASH_TIME
		_dash_has_hit = false
		_roll_from = player_position
		_roll_age = 0.0
		_roll_rewarded = false
		_dash_direction = direction.normalized()
		Sound.play("dash")

	var velocity: Vector2 = direction.limit_length(1.0) * stats.speed * _speed_scale()
	if tailwind_left > 0.0:
		velocity *= 1.0 + stats.tailwind
	var rolling := dash_time > 0.0
	var start := player_position
	if rolling:
		velocity = _dash_direction * stats.speed * DASH_SPEED_FACTOR
		dash_time = maxf(dash_time - delta, 0.0)
		if dash_time == 0.0 and stats.tailwind > 0.0:
			tailwind_left = TAILWIND_TIME
	player_position = _clamp_to_arena(player_position + velocity * delta, PLAYER_RADIUS)
	if rolling:
		_roll_into_boss(start)
	if velocity.x != 0.0:
		facing = signf(velocity.x)
	var steps := floori(stride / TAU)
	stride = stride + delta * 16.0 if velocity != Vector2.ZERO else 0.0
	if not rolling and floori(stride / TAU) > steps:
		Sound.play(footing_sound)


## What a swing made now would hit, as {pos, radius}, or empty when nothing is in
## reach. It does not wait for the cooldown.
func reach_target() -> Dictionary:
	var gap := player_position.distance_to(boss_position) - BOSS_RADIUS - PLAYER_RADIUS
	if is_over() or gap > stats.range:
		return {}
	return {"pos": boss_position, "radius": BOSS_RADIUS}


func _attack() -> void:
	if attack_cooldown > 0.0 or reach_target().is_empty():
		return
	Sound.play("whip")
	_hit_boss(stats.damage)
	attack_cooldown = stats.cooldown
	facing = 1.0 if boss_position.x >= player_position.x else -1.0
	var contact := boss_position + boss_position.direction_to(player_position) * BOSS_RADIUS * 0.6
	_add_effect("whip", player_position, contact)


func in_last_stand() -> bool:
	return stats.stand_health > 0.0 and player_health.ratio() <= stats.stand_health + 0.001


## A whip hit, with everything that raises it and everything it triggers.
func _hit_boss(base: float) -> void:
	var damage: float = base * (1.0 + stats.combo_step * combo)
	if in_last_stand():
		damage *= stats.stand_damage
	if grudge_left > 0.0:
		damage *= 1.0 + stats.grudge_bonus
	if stats.finisher_bonus > 0.0 and boss_health.ratio() <= stats.finisher_under:
		damage *= 1.0 + stats.finisher_bonus
	if patience >= PATIENCE:
		damage *= 1.0 + stats.patient_bonus
	patience = 0.0
	bonus_relics += stats.hit_relics
	var critical := false
	if rng.randf() < stats.crit_chance:
		critical = true
		damage *= stats.crit_multiplier
		bonus_relics += stats.crit_relics
		crits += 1
		_critical = true
		var struck := boss_position + boss_position.direction_to(player_position) * boss_radius * 0.6
		_add_effect("crit", struck, struck)
	Sound.play("crit" if critical else "whip_hit")
	combo = mini(combo + 1, stats.combo_max)
	combo_left = stats.combo_window
	# One relic at combo 1, two at combo 2 and so on, per level.
	bonus_relics += stats.combo_relics * combo
	var struck_form := boss_health
	_damage_boss(roundi(damage))
	# A double lash, unless the blow just changed what is being fought.
	if stats.double_chance > 0.0 and rng.randf() < stats.double_chance:
		for i in stats.extra_strikes:
			if boss_health != struck_form:
				break
			_damage_boss(roundi(damage))
			_add_effect("strike", boss_position, boss_position)
	if critical:
		if stats.crit_burn > 0:
			add_stacks(stats.crit_burn, stats.burn_time)
		if stats.crit_stacks > 0:
			wound_left = WOUND_TIME
		if stats.crit_heal > 0 and not player_health.is_dead():
			if player_health.points < player_health.max_points:
				Sound.play("heal")
			player_health.points = mini(
				player_health.points + stats.crit_heal, player_health.max_points)
	if stats.bandage_every > 0:
		bandage_count += 1
		if bandage_count >= stats.bandage_every:
			bandage_count = 0
			if player_health.points < player_health.max_points:
				Sound.play("heal")
			player_health.points = mini(
				player_health.points + stats.bandage_heal, player_health.max_points)


## The boss is exposed for a moment after each of its attacks.
func _open_weak_point() -> void:
	if stats.weak_stacks > 0:
		weak_left = stats.weak_time


## Seconds until the next blow that would strike where the player stands.
func time_to_strike() -> float:
	if boss_brain.state != BossBrain.State.WINDUP \
			or not boss_brain.hits(player_position, PLAYER_RADIUS):
		return INF
	return boss_brain.time_left / (BossBrain.ENRAGED_HASTE if is_furious() else 1.0)


## Whether a dash begun now would be a perfect one: what the flashing ring shows.
func is_dodge_window() -> bool:
	return stats.perfect_damage > 0 and dash_charges > 0 and dash_time == 0.0 \
		and not is_over() and time_to_strike() <= stats.perfect_window


## Call when an attack lands. covered_start: it would have hit where the roll began.
func _check_perfect_roll(covered_start: bool, covered_now: bool) -> void:
	var was_hit := covered_now and dash_time == 0.0 and safe_time == 0.0
	if stats.perfect_damage == 0 or _roll_rewarded or not covered_start or was_hit \
			or _roll_age > stats.perfect_window:
		return
	_roll_rewarded = true
	dash_charges = mini(dash_charges + 1, stats.dash_charges)
	impact = {"pos": _roll_from, "left": IMPACT_DELAY}
	Sound.play("perfect_dash")


func _update_impact(delta: float) -> void:
	if impact.is_empty():
		return
	impact.left -= delta
	if impact.left > 0.0:
		return
	_add_effect("slam", impact.pos, impact.pos)
	Sound.play("perfect_blast")
	if boss_position.distance_to(impact.pos) <= IMPACT_RADIUS + boss_radius:
		_damage_boss(stats.perfect_damage)
	impact = {}


func _damage_boss(amount: int) -> void:
	amount = roundi(amount * (1.0 + VULNERABLE_STACK * vulnerable_stacks()))
	if is_over() or is_transforming():
		_critical = false
		return
	# Never so much that a blow does nothing.
	if resistance > 0.0 and amount > 0:
		amount = maxi(roundi(amount * (1.0 - resistance)), 1)
	# Counted first: the killing blow is paid for as soon as it lands.
	var dealt := mini(amount, boss_health.points)
	damage_dealt += dealt
	if dealt > 0:
		numbers.append({"amount": dealt, "age": 0.0, "crit": _critical,
			"pos": boss_position + Vector2(0, -boss_radius - 30.0)})
	_critical = false
	boss_health.damage(amount)
	if not is_over() and form() > _form:
		_form = form()
		begin_transformation()


## Which form the boss is in; each new one counts higher.
func form() -> int:
	return 1 if is_furious() else 0


func is_transforming() -> bool:
	return transform_left > 0.0


## Its attacks stop where they are while it changes, so that the change is seen.
func begin_transformation() -> void:
	transform_left = TRANSFORM_TIME
	Sound.play("transform")
	_interrupt_boss()


func _interrupt_boss() -> void:
	boss_brain.interrupt()


## Whatever goes on around a boss while it changes.
func _update_transformation(_delta: float) -> void:
	pass


## Where the change is drawn.
func _transformation_points() -> Array[Vector2]:
	return [boss_visual_position()]


## How far through the change it is, from 0 to 1.
func transformation_progress() -> float:
	return 1.0 - transform_left / TRANSFORM_TIME


## The old and the new form show by turns until the change settles.
func _flickering() -> bool:
	return is_transforming() and transformation_progress() < 0.7 and int(anim_time * 14.0) % 2 == 0


## Each roll hurts the boss at most once, anywhere along the way.
func _roll_into_boss(start: Vector2) -> void:
	if is_over() or _dash_has_hit or stats.dash_damage == 0:
		return
	var closest := Geometry2D.get_closest_point_to_segment(boss_position, start, player_position)
	if closest.distance_to(boss_position) <= boss_radius + PLAYER_RADIUS:
		_dash_has_hit = true
		_damage_boss(stats.dash_damage)
		_add_effect("strike", closest, closest)


func _update_boss(delta: float) -> void:
	var enraged := is_furious()
	var haste := BossBrain.ENRAGED_HASTE if enraged else 1.0
	if boss_brain.state == BossBrain.State.CHASE:
		_walk(delta, haste)

	var before := boss_brain.state
	var landed := boss_brain.step(delta, boss_position, target(), enraged)
	# Each attack is heard coming, chained ones too.
	if boss_brain.state == BossBrain.State.WINDUP and before != BossBrain.State.WINDUP:
		Sound.play(WARNINGS[boss_brain.attack])
	if landed == BossBrain.Attack.NONE:
		return
	Sound.play(STRIKES[landed])
	match landed:
		BossBrain.Attack.SLAM:
			_add_effect("slam", boss_brain.origin, boss_brain.origin)
		BossBrain.Attack.CHARGE:
			_add_effect("charge", boss_position, _clamp_to_arena(boss_brain.target, BOSS_RADIUS))
		BossBrain.Attack.METEOR:
			for at in boss_brain.meteors:
				_add_effect("boulder", at, at)
	_check_perfect_roll(boss_brain.hits(_roll_from, PLAYER_RADIUS),
		boss_brain.hits(player_position, PLAYER_RADIUS))
	if boss_brain.hits(player_position, PLAYER_RADIUS):
		var before := player_health.points
		hurt_player(_strength(BossBrain.DAMAGE[landed]))
		if landed == BossBrain.Attack.CHARGE and player_health.points < before:
			knock_back(boss_brain.origin.direction_to(boss_brain.target) * CHARGE_KNOCK_SPEED,
				CHARGE_KNOCK_TIME)
	_after_strike()
	if boss_brain.repeats_left == 0:
		_open_weak_point()
	if landed == BossBrain.Attack.CHARGE:
		boss_position = _clamp_to_arena(boss_brain.target, BOSS_RADIUS)


## The guardian's steps between attacks.
func _walk(delta: float, haste: float) -> void:
	boss_position = _clamp_to_arena(
		_approach(boss_position, target(), BOSS_SPEED * haste * delta), BOSS_RADIUS)


## What one of the boss's blows really deals.
func _strength(amount: int) -> int:
	return amount


## Every body the player cannot stand inside, as {pos, radius}.
func solid_bodies() -> Array[Dictionary]:
	return [{"pos": boss_position, "radius": boss_radius}]


## Puts the player back outside any boss they overlap. A dash passes through, and
## is put outside when it ends.
func _separate() -> void:
	if is_over() or dash_time > 0.0:
		return
	for body in solid_bodies():
		var apart: float = body.radius + PLAYER_RADIUS
		var at: Vector2 = body.pos
		if player_position.distance_to(at) >= apart:
			continue
		var away := at.direction_to(player_position)
		if away == Vector2.ZERO:
			away = Vector2(-facing, 0.0)
		var out := _clamp_to_arena(at + away * apart, PLAYER_RADIUS)
		if out.distance_to(at) < apart - 0.5:
			# Pinned against a wall: out on the open side instead.
			out = _clamp_to_arena(at + at.direction_to(BOUNDS.get_center()) * apart, PLAYER_RADIUS)
		player_position = out


## A step of a boss's walk towards its prey, stopping where the two would touch.
func _approach(from: Vector2, to: Vector2, step_length: float) -> Vector2:
	var room := maxf(from.distance_to(to) - boss_radius - PLAYER_RADIUS, 0.0)
	return from.move_toward(to, minf(step_length, room))


## Whether a bow is in hand rather than the whip.
func holds_bow() -> bool:
	return false


## What the boss aims at.
func target() -> Vector2:
	return player_position


## What else one of the guardian's blows does once it has landed.
func _after_strike() -> void:
	pass


## The floor itself can slow the player's steps.
func _speed_scale() -> float:
	return 1.0


## What lies on the floor, under the fighters.
func _draw_under() -> void:
	pass


## Whoever fights beside the player.
func _draw_allies() -> void:
	pass


func _read_direction() -> Vector2:
	var direction := Vector2.ZERO
	if KeyBindings.is_pressed("left"):
		direction.x -= 1
	if KeyBindings.is_pressed("right"):
		direction.x += 1
	if KeyBindings.is_pressed("up"):
		direction.y -= 1
	if KeyBindings.is_pressed("down"):
		direction.y += 1
	return direction + KeyBindings.stick()


func _clamp_to_arena(point: Vector2, radius: float) -> Vector2:
	var inner := BOUNDS.grow(-radius)
	return point.clamp(inner.position, inner.end)


func _add_effect(kind: String, from: Vector2, to: Vector2) -> void:
	effects.append({"kind": kind, "age": 0.0, "from": from, "to": to})


func _animate(delta: float) -> void:
	anim_time += delta
	for effect in effects:
		effect.age += delta
	effects = effects.filter(
		func(effect: Dictionary) -> bool: return effect.age < EFFECT_TIME[effect.kind])
	for number in numbers:
		number.age += delta
	numbers = numbers.filter(func(n: Dictionary) -> bool: return n.age < NUMBER_TIME)


## Animation progress from 0 to 1, or -1 when none of this kind is running.
func effect_progress(kind: String) -> float:
	for i in range(effects.size() - 1, -1, -1):
		if effects[i].kind == kind:
			return effects[i].age / EFFECT_TIME[kind]
	return -1.0


## Jolts the view while the "hurt" effect plays, dying away with it. The slight
## zoom keeps the screen's edges covered; the touch buttons stay put.
func _shake() -> void:
	var progress := effect_progress("hurt")
	var strength := SHAKE * (1.0 - progress) if progress >= 0.0 and progress < 1.0 else 0.0
	var zoom := 1.0 + strength / 240.0
	scale = Vector2(zoom, zoom)
	position = Vector2(480, 270) * (1.0 - zoom) \
		+ Vector2(sin(anim_time * 90.0), cos(anim_time * 73.0)) * strength
	touch.transform = transform.affine_inverse()


## Where the boss is drawn: during a charge it rushes to where the rules put it.
func boss_visual_position() -> Vector2:
	for effect in effects:
		if effect.kind == "charge":
			var from: Vector2 = effect.from
			return from.lerp(effect.to, effect.age / EFFECT_TIME.charge)
	return boss_position


func _draw() -> void:
	Art.temple(self, anim_time)
	_draw_under()
	if boss_brain.state == BossBrain.State.WINDUP:
		_draw_telegraph()
	_draw_ground_effects()

	if _won and drops_core:
		_draw_aftermath()
		return

	var winding := 0.0
	if boss_brain.state == BossBrain.State.WINDUP:
		winding = clampf(1.0 - boss_brain.time_left / BossBrain.WINDUP_TIME, 0.0, 1.0)
	var whipped := effect_progress("whip")
	if whipped < 0.0:
		whipped = effect_progress("strike")
	var flash := 0.5 * (1.0 - whipped) if whipped >= 0.0 else 0.0
	var swell := 1.0
	var raging := boss_health.ratio() <= 0.5
	if is_transforming():
		swell += 0.25 * sin(transformation_progress() * PI)
		raging = not _flickering()
	Art.guardian(self, boss_visual_position(), BOSS_RADIUS * swell, winding,
		raging, flash, anim_time)

	_draw_player()
	_draw_allies()

	# A boulder drops during the windup and lands exactly when the attack does.
	if winding > 0.0 and boss_brain.attack == BossBrain.Attack.METEOR:
		var height := 420.0 * (1.0 - winding * winding)
		for at in boss_brain.meteors:
			Art.boulder(self, at - Vector2(0, height), anim_time)

	_draw_hud()


func _draw_aftermath() -> void:
	if core_taken:
		Art.door(self, DOOR_AT)
	else:
		Art.core(self, core_position + Vector2(0, sin(anim_time * 4.0) * 6.0))
	_draw_player()
	_draw_numbers()
	_draw_bar(Vector2(20, 24), player_health.ratio(), Color(0.45, 0.75, 0.3))


func _draw_player() -> void:
	if is_dodge_window():
		# Dash now: a ring that flickers round the explorer.
		var flicker := 0.5 + 0.5 * sin(anim_time * 30.0)
		draw_circle(player_position, 30.0, Color(0.4, 0.95, 1.0, 0.18 + 0.14 * flicker))
		draw_arc(player_position, 30.0 + 3.0 * flicker, 0.0, TAU, 32,
			Color(0.6, 1.0, 1.0), 3.0)
	var tint := Color.WHITE
	var hurt := effect_progress("hurt")
	if hurt >= 0.0:
		tint = Color(1.0, 0.25 + 0.75 * hurt, 0.25 + 0.75 * hurt)
	if dash_time > 0.0 or safe_time > 0.0:
		tint.a = 0.45
	if fall_progress() >= 0.0:
		Art.fallen(self, player_position, facing, fall_progress())
	else:
		Art.explorer(self, player_position, facing, stride, tint)
		if holds_bow():
			Art.bow(self, player_position + Vector2(14 * facing, -4), facing)
	for effect in effects:
		if effect.kind == "whip" and effect.get("bow", false):
			Art.arrow(self, player_position + Vector2(14 * facing, -4), effect.to,
				effect.age / EFFECT_TIME.whip)
		elif effect.kind == "whip":
			Art.whip(self, player_position + Vector2(9 * facing, -4), effect.to,
				effect.age / EFFECT_TIME.whip)
		elif effect.kind == "strike":
			Art.strike(self, effect.from, effect.age / EFFECT_TIME.strike)
		elif effect.kind == "crit":
			Art.crit(self, effect.from, effect.age / EFFECT_TIME.crit)
		elif effect.kind == "bolt":
			Art.bolt(self, effect.from, effect.to, effect.age / EFFECT_TIME.bolt)
		elif effect.kind in POWER_EFFECTS:
			Art.power(self, effect.kind, effect.from, effect.age / EFFECT_TIME[effect.kind])


## What is working on the boss: {icon, fraction of its time left, count}.
func boss_effects() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if resistance > 0.0:
		list.append({"icon": "resist", "fraction": 1.0, "count": 0})
	if vulnerable_stacks() > 0:
		list.append({"icon": "weak", "fraction": vulnerable_fraction(),
			"count": vulnerable_stacks()})
	if is_furious():
		list.append({"icon": "fury", "fraction": 1.0, "count": 0})
	if stacks > 0:
		list.append({"icon": "burn", "fraction": clampf(stack_time / stats.burn_time, 0.0, 1.0),
			"count": stacks})
	return list


## Stacks from every source add up.
func vulnerable_stacks() -> int:
	return (stats.weak_stacks if weak_left > 0.0 else 0) \
		+ (stats.crit_stacks if wound_left > 0.0 else 0)


## The time left on whatever keeps the boss vulnerable longest.
func vulnerable_fraction() -> float:
	var weak: float = weak_left / stats.weak_time if weak_left > 0.0 else 0.0
	return maxf(weak, wound_left / WOUND_TIME if stats.crit_stacks > 0 else 0.0)


## Below half health the boss is faster.
func is_furious() -> bool:
	return boss_health.ratio() <= 0.5


## What is working on the player, listed like boss_effects().
func player_effects() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if safe_time > 0.0:
		list.append({"icon": "safe", "fraction": clampf(safe_time / maxf(stats.grace, REVIVE_SAFE_TIME),
			0.0, 1.0), "count": 0})
	if stats.combo_step > 0.0 and combo > 0:
		list.append({"icon": "combo", "fraction": combo_left / stats.combo_window, "count": combo})
	if in_last_stand():
		list.append({"icon": "stand", "fraction": 1.0, "count": 0})
	if shields > 0:
		list.append({"icon": "shield", "fraction": 1.0, "count": shields})
	if grudge_left > 0.0:
		list.append({"icon": "grudge", "fraction": grudge_left / GRUDGE_TIME, "count": 0})
	if stats.patient_bonus > 0.0 and patience >= PATIENCE:
		list.append({"icon": "patient", "fraction": 1.0, "count": 0})
	if tailwind_left > 0.0:
		list.append({"icon": "tailwind", "fraction": tailwind_left / TAILWIND_TIME, "count": 0})
	return list


func _draw_hud() -> void:
	if is_transforming() and not is_over():
		for at in _transformation_points():
			Art.transformation(self, at, boss_radius, transformation_progress())
	# Under the bars and text, over everything else.
	Art.vignette(self, vignette_color())
	var reached := reach_target()
	if not reached.is_empty():
		Art.reach_marker(self, reached.pos, reached.radius, attack_cooldown == 0.0, anim_time)
	_draw_numbers()
	_draw_bar(Vector2(20, 24), player_health.ratio(), Color(0.45, 0.75, 0.3))
	_draw_boss_bar()
	Art.abilities(self, touch.abilities(), ABILITIES_AT)
	var counter := timer_text()
	if is_raging() and not is_over():
		var pulse := _pulse()
		_draw_text(counter, 40, 22 + roundi(10 * pulse),
			Color(1.0, 0.2, 0.15).lerp(Color(1.0, 0.85, 0.8), pulse))
	else:
		_draw_text(counter, 40, 20)
	var worn := boss_effects()
	Art.effects(self, worn, EFFECTS_END - Vector2(worn.size() * (Art.ICON_SIZE + 6) - 6, 0))
	Art.effects(self, player_effects(), player_effects_at())
	# A death has a screen of its own.
	if _won:
		_draw_text("YOU WIN!", 270, 40)


## Each rises from where its blow landed; criticals are bigger and golden.
func _draw_numbers() -> void:
	for number in numbers:
		var rise: float = 40.0 * number.age / NUMBER_TIME
		var at: Vector2 = number.pos + Vector2(-60.0, -rise)
		at.y = maxf(at.y, 110.0)
		var size := 28 if number.crit else 20
		var color := Color(1.0, 0.85, 0.3) if number.crit else Color.WHITE
		var text := str(number.amount)
		if number.get("heal", false):
			color = Color(0.45, 1.0, 0.45)
			text = "+" + text
		draw_string_outline(ThemeDB.fallback_font, at, text,
			HORIZONTAL_ALIGNMENT_CENTER, 120, size, 6, Color.BLACK)
		draw_string(ThemeDB.fallback_font, at, text,
			HORIZONTAL_ALIGNMENT_CENTER, 120, size, color)


## Just right of the last cooldown icon.
func player_effects_at() -> Vector2:
	return ABILITIES_AT + Vector2(touch.abilities().size() * (Art.ICON_SIZE + 6) + EFFECTS_GAP, 0)


func _draw_boss_bar() -> void:
	_draw_bar(BOSS_BAR, boss_health.ratio(), Color(0.85, 0.35, 0.2))


func _draw_ground_effects() -> void:
	for effect in effects:
		var progress: float = effect.age / EFFECT_TIME[effect.kind]
		match effect.kind:
			"slam":
				Art.slam_burst(self, effect.from, progress)
			"sweep":
				Art.sweep(self, effect.from, effect.to, progress)
			"boulder":
				Art.debris(self, effect.from, progress)
			"charge":
				var from: Vector2 = effect.from
				for i in 6:
					var t := i / 6.0
					if t <= progress:
						Art.dust(self, from.lerp(effect.to, t), progress - t * 0.5)


func _draw_telegraph() -> void:
	var color: Color = ATTACK_COLORS[boss_brain.attack]
	match boss_brain.attack:
		BossBrain.Attack.SLAM:
			draw_circle(boss_brain.origin, BossBrain.SLAM_RADIUS, color)
		BossBrain.Attack.METEOR:
			for at in boss_brain.meteors:
				draw_circle(at, BossBrain.METEOR_RADIUS, color)
		BossBrain.Attack.CHARGE:
			draw_line(boss_brain.origin, boss_brain.target, color, BossBrain.CHARGE_WIDTH)


func _draw_text(text: String, y: float, size: int, color := Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, 960,
		size, color)


func _draw_bar(at: Vector2, ratio: float, color: Color) -> void:
	draw_rect(Rect2(at, Vector2(300, 18)), Color(0.3, 0.3, 0.3))
	draw_rect(Rect2(at, Vector2(300 * ratio, 18)), color)
