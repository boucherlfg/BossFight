extends "res://tests/test_case.gd"

const SlimeArena := preload("res://scripts/slime_arena.gd")
const GolemArena := preload("res://scripts/golem_arena.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Game := preload("res://scripts/game.gd")

const PATH := "user://test_slime.json"


func _arena(stats: Dictionary = {}) -> SlimeArena:
	var arena := SlimeArena.new()
	if not stats.is_empty():
		arena.stats = stats
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	# Far from the king, who attacks only when a test says so.
	arena.player_position = Vector2(100, 450)
	arena.slimes[0].cool = 1000.0
	return arena


func _kill(slime: Dictionary) -> void:
	slime.health.damage(slime.health.points)


func _of_size(arena: SlimeArena, size: int) -> Array:
	return arena.slimes.filter(func(s: Dictionary) -> bool: return s.size == size)


func _wait(arena: SlimeArena, seconds: float) -> void:
	for i in roundi(seconds / 0.05):
		arena.step(0.05, Vector2.ZERO, false)


func _hold(arena: SlimeArena) -> void:
	for slime in arena.slimes:
		slime.cool = 1000.0


func test_a_dead_slime_splits_into_three_three_times_over() -> void:
	var arena := _arena()
	for size in 3:
		for slime: Dictionary in _of_size(arena, size):
			_kill(slime)
		check_eq(arena.slimes.size(), roundi(pow(3, size + 1)), "three from each")
		check_eq(_of_size(arena, size + 1).size(), arena.slimes.size(), "one size down")
		check(not arena.is_over(), "still fighting")
	for slime: Dictionary in arena.slimes.slice(1):
		_kill(slime)
	check(not arena.is_over(), "one tiny slime is enough to go on")
	var last: Dictionary = arena.slimes[0]
	var at: Vector2 = last.pos
	_kill(last)
	check(arena.is_over() and arena.drops_core, "the last one ends it")
	check_eq(arena.core_position, at, "the core falls where it burst")
	arena.free()


func test_the_bar_empties_as_the_swarm_does() -> void:
	var arena := _arena()
	check_eq(SlimeArena.worth(0), 1140, "the whole swarm")
	check_eq(arena.swarm_left(), 1.0, "full")
	_kill(arena.slimes[0])
	check(is_equal_approx(arena.swarm_left(), 840.0 / 1140.0), "the king's share is gone")
	arena.free()


func test_the_whip_strikes_the_nearest_slime() -> void:
	var arena := _arena()
	_kill(arena.slimes[0])
	_hold(arena)
	var near: Dictionary = arena.slimes[1]
	arena.player_position = near.pos + Vector2(60, 0)
	for other in arena.slimes:
		if other.id != near.id:
			other.pos = Vector2(850, 100)
	arena.step(0.01, Vector2.ZERO, true)
	check(near.health.points < SlimeArena.HEALTH[1], "hit")
	check_eq(arena.damage_dealt, SlimeArena.HEALTH[1] - near.health.points, "and paid for")
	arena.free()


func test_a_flop_lands_where_it_was_aimed() -> void:
	var arena := _arena()
	var king: Dictionary = arena.slimes[0]
	arena.player_position = Vector2(400, 290)
	arena.start_attack(king, "flop")
	var health := arena.player_health.points
	_wait(arena, 1.1)
	check_eq(arena.player_health.points, health - SlimeArena.FLOP_DAMAGE[0], "flattened")
	check_eq(king.pos, Vector2(400, 290), "the king came down there")
	# Walking is enough to get out from under it.
	arena.player_position = Vector2(400, 290)
	arena.safe_time = 0.0
	arena.start_attack(king, "flop")
	health = arena.player_health.points
	for i in 22:
		arena.step(0.05, Vector2.LEFT, false)
	check_eq(arena.player_health.points, health, "walked clear")
	arena.free()


func test_the_king_only_leaps_and_leaves_slime_where_it_lands() -> void:
	var arena := _arena()
	var king: Dictionary = arena.slimes[0]
	check_eq(SlimeArena.MOVES[0], ["flop"], "no spit")
	arena.player_position = Vector2(100, 450)
	king.cool = 0.0
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(king.attack.get("kind"), "flop", "from clear across the cave")
	var at: Vector2 = king.attack.to
	arena.player_position = Vector2(850, 100)
	_wait(arena, 1.1)
	_hold(arena)
	check_eq(arena.puddles.size(), 1, "one pool")
	check_eq([arena.puddles[0].kind, arena.puddles[0].pos], ["ooze", at], "where it landed")
	arena.slimes[0].pos = Vector2(100, 100)
	arena.player_position = at + Vector2(SlimeArena.POOL_RADIUS - 10, 0)
	arena.step(0.05, Vector2.ZERO, false)
	check(arena.player_effects().any(func(e: Dictionary) -> bool: return e.icon == "slow"),
		"it slows")
	arena.free()


func test_spit_leaves_acid_that_burns() -> void:
	var arena := _arena()
	_kill(arena.slimes[0])
	_hold(arena)
	arena.player_position = Vector2(300, 290)
	arena.start_attack(arena.slimes[0], "spit")
	arena.player_position = Vector2(100, 450)
	_wait(arena, 1.0)
	_hold(arena)
	check_eq(arena.puddles.size(), 1, "one glob")
	var health := arena.player_health.points
	arena.player_position = arena.puddles[0].pos
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.player_health.points, health - SlimeArena.ACID_DAMAGE, "it burns")
	arena.player_position = Vector2(100, 450)
	_wait(arena, SlimeArena.ACID_TIME)
	check(arena.puddles.is_empty(), "and dries up")
	arena.free()


func test_medium_slimes_leave_ooze_that_slows() -> void:
	var arena := _arena()
	_kill(arena.slimes[0])
	for large: Dictionary in _of_size(arena, 1):
		_kill(large)
	_hold(arena)
	arena.step(0.05, Vector2.ZERO, false)
	check(arena.puddles.any(func(p: Dictionary) -> bool: return p.kind == "ooze"), "a trail")
	arena.slimes.resize(1)
	arena.slimes[0].pos = Vector2(850, 100)
	arena.slimes[0].ooze = 1000.0
	arena.puddles.clear()
	arena.puddles.append({"kind": "ooze", "pos": Vector2(300, 300), "radius": 26.0, "left": 10.0})
	arena.player_position = Vector2(300, 300)
	arena.step(0.05, Vector2.RIGHT, false)
	var slowed: float = arena.player_position.x - 300.0
	check(is_equal_approx(slowed, arena.stats.speed * SlimeArena.PUDDLE_SLOW * 0.05), "slowed")
	check(arena.player_effects().any(func(e: Dictionary) -> bool: return e.icon == "slow"),
		"and told so")
	arena.free()


func test_only_a_few_attack_at_once() -> void:
	var arena := _arena()
	_kill(arena.slimes[0])
	for large: Dictionary in _of_size(arena, 1):
		_kill(large)
	for medium: Dictionary in _of_size(arena, 2):
		_kill(medium)
	for slime in arena.slimes:
		slime.cool = 0.0
		slime.pos = Vector2(400, 290)
	arena.player_position = Vector2(400, 290)
	arena.step(0.01, Vector2.ZERO, false)
	check_eq(arena.attackers(), SlimeArena.MAX_ATTACKERS, "the rest wait")
	arena.free()


## One large slime of each role, the player in the middle of the cave.
func _hunters(arena: SlimeArena) -> Dictionary:
	_kill(arena.slimes[0])
	for large: Dictionary in _of_size(arena, 1):
		_kill(large)
	_hold(arena)
	arena.player_position = Vector2(480, 290)
	arena.heading = Vector2.ZERO
	var found := {}
	for slime in arena.slimes:
		if not found.has(arena.role(slime)):
			found[arena.role(slime)] = slime
	return found


func test_the_slimes_hunt_in_different_ways() -> void:
	var arena := _arena()
	var hunters := _hunters(arena)
	check_eq(hunters.size(), 4, "all four roles")
	var chaser: Dictionary = hunters[SlimeArena.Role.CHASER]
	arena.slimes = [chaser, hunters[SlimeArena.Role.AMBUSHER], hunters[SlimeArena.Role.FLANKER],
		hunters[SlimeArena.Role.CIRCLER]] as Array[Dictionary]
	chaser.pos = Vector2(330, 290)
	var player := arena.player_position
	check_eq(arena.goal(chaser), player, "straight at you")
	arena.heading = Vector2.DOWN
	check_eq(arena.goal(hunters[SlimeArena.Role.AMBUSHER]),
		player + Vector2(0, SlimeArena.AHEAD), "cuts you off")
	check_eq(arena.goal(hunters[SlimeArena.Role.FLANKER]), Vector2(630, 290),
		"comes from the other side")
	var circler: Dictionary = hunters[SlimeArena.Role.CIRCLER]
	var first := arena.goal(circler)
	check(is_equal_approx(first.distance_to(player), SlimeArena.CIRCLE), "keeps its distance")
	arena.anim_time += 1.0
	check(arena.goal(circler).distance_to(first) > 50.0, "and keeps moving")
	arena.free()


func test_the_king_gives_chase_and_the_heading_follows_the_player() -> void:
	var arena := _arena()
	check_eq(arena.role(arena.slimes[0]), SlimeArena.Role.CHASER, "the king")
	var from: float = arena.slimes[0].pos.distance_to(arena.player_position)
	arena.step(0.05, Vector2.RIGHT, false)
	arena.step(0.05, Vector2.RIGHT, false)
	check(arena.heading.is_equal_approx(Vector2.RIGHT), "walking right")
	check(arena.slimes[0].pos.distance_to(arena.player_position) < from, "closing in")
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.heading, Vector2.ZERO, "standing")
	arena.free()


func test_the_king_and_the_guardian_each_give_a_core() -> void:
	DirAccess.remove_absolute(PATH)
	var game := Game.new()
	game.save_path = PATH
	tree.root.add_child(game)
	game.set_process(false)
	check(game.camp.cave, "outside the cave")
	game.start_fight()
	var fight := game.arena
	check(fight is SlimeArena, "the king is first")
	while not fight.is_over():
		_kill(fight.slimes[0])
	check(SaveGame.load_tree(PATH).slime_beaten, "saved at once")
	fight.player_position = fight.core_position
	fight.step(1.0, Vector2.ZERO, false)
	fight.player_position = SlimeArena.DOORWAY.get_center()
	fight.step(0.01, Vector2.ZERO, false)
	check(game.camp.has_core and not game.camp.cave and not game.camp.forest, "the temple")
	game.start_fight()
	check(game.arena is GolemArena, "the guardian is second")
	game.arena.boss_health.damage(GolemArena.HEALTH)
	check(game.skill_tree.guardian_beaten, "beaten")
	check_eq(game.skill_tree.cores(), 2, "a second core")
	game.free()
	DirAccess.remove_absolute(PATH)


func test_the_guardian_is_tougher_and_hits_harder() -> void:
	var arena := GolemArena.new()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	check_eq(arena.boss_health.points, 5000, "more health")
	check_eq(arena._strength(60), 84, "and harder blows")
	# The opening charge, taken standing still.
	arena.player_position = arena.boss_position + Vector2(-60, 0)
	var health := arena.player_health.points
	for i in 200:
		arena.step(0.05, Vector2.ZERO, false)
		if arena.player_health.points < health:
			break
	check_eq(health - arena.player_health.points, 63, "felt")
	arena.free()


func test_the_guardian_can_be_fought_with_a_power() -> void:
	var skills := SkillTree.new()
	skills.choose_core("spirit")
	var arena := GolemArena.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.use_power()
	check_eq(arena.spirits.size(), 1, "a decoy")
	check_eq(arena.target(), arena.spirit.pos, "that the guardian goes for")
	arena.free()


func test_a_save_from_before_the_king_stays_where_it_was() -> void:
	FileAccess.open(PATH, FileAccess.WRITE).store_string(
		'{"guardian_beaten": true, "levels": {}}')
	var skills := SaveGame.load_tree(PATH)
	check(skills.slime_beaten, "the king counts as beaten")
	check_eq([skills.stage(), skills.cores()], [3, 3], "at the forest with the cores on the way")
	DirAccess.remove_absolute(PATH)


func test_no_slime_or_guardian_can_be_stood_inside() -> void:
	var arena := _arena()
	var king: Dictionary = arena.slimes[0]
	arena.player_position = king.pos + Vector2(-90, 0)
	for i in 20:
		arena.step(0.05, Vector2.RIGHT, false)
	var apart: float = SlimeArena.RADIUS[0] + SlimeArena.PLAYER_RADIUS
	check(arena.player_position.distance_to(king.pos) >= apart - 0.5, "stopped at the king")
	arena.free()
	var golem := GolemArena.new()
	tree.root.add_child(golem)
	referee(golem)
	golem.set_process(false)
	golem.player_position = golem.boss_position
	golem.step(0.01, Vector2.ZERO, false)
	check(golem.player_position.distance_to(golem.boss_position)
		>= golem.boss_radius + GolemArena.PLAYER_RADIUS - 0.5, "shouldered out")
	# Cornered against a wall, the way out is towards the middle.
	golem.boss_position = Vector2(GolemArena.BOUNDS.position.x + 40, 290)
	golem.player_position = golem.boss_position + Vector2(-20, 0)
	golem.step(0.01, Vector2.ZERO, false)
	check(golem.player_position.x > golem.boss_position.x, "not left inside")
	golem.free()


func test_a_puddle_slows_and_stings_without_spending_shields() -> void:
	var arena := _arena()
	arena.slimes[0].pos = Vector2(850, 100)
	arena.shields = 2
	arena.player_position = Vector2(300, 300)
	arena.puddles.append({"kind": "ooze", "pos": Vector2(300, 300), "radius": 26.0, "left": 10.0})
	var health := arena.player_health.points
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.player_health.points, health - SlimeArena.OOZE_DAMAGE, "stung")
	check_eq([arena.shields, arena.safe_time], [2, 0.0], "no shield spent, no grace")
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.player_health.points, health - SlimeArena.OOZE_DAMAGE, "not every frame")
	_wait(arena, SlimeArena.STING_EVERY)
	check_eq(arena.player_health.points, health - 2 * SlimeArena.OOZE_DAMAGE, "again")
	check(arena.is_mired(), "stuck")
	arena.puddles.clear()
	arena.puddles.append({"kind": "acid", "pos": Vector2(300, 300), "radius": 45.0, "left": 10.0})
	check(arena._speed_scale() < 0.5, "acid holds too")
	arena.free()


func test_a_roll_carries_the_slime_across_the_floor() -> void:
	var arena := _arena()
	_kill(arena.slimes[0])
	_hold(arena)
	var large: Dictionary = arena.slimes[0]
	arena.slimes = [large] as Array[Dictionary]
	large.pos = Vector2(200, 290)
	arena.player_position = Vector2(400, 290)
	arena.start_attack(large, "roll")
	var health := arena.player_health.points
	_wait(arena, SlimeArena.WINDUP.roll)
	check(arena.is_dashing(large), "let go")
	check(large.pos.x < 400.0, "not there all at once")
	check_eq(arena.player_health.points, health, "not hurt until it arrives")
	var from: float = large.pos.x
	arena.step(0.05, Vector2.ZERO, false)
	check(large.pos.x > from, "on the move")
	_wait(arena, 1.0)
	check(large.attack.is_empty(), "come to rest")
	check(large.pos.x > 500.0, "past where the player stood")
	check_eq(arena.player_health.points, health - SlimeArena.ROLL_DAMAGE, "run over, once")
	arena.free()


func test_the_guardian_circles_instead_of_walking_straight_at_the_player() -> void:
	var golem := GolemArena.new()
	tree.root.add_child(golem)
	referee(golem)
	golem.set_process(false)
	golem.boss_position = Vector2(480, 180)
	golem.player_position = Vector2(480, 180 + GolemArena.ORBIT_DISTANCE)
	var from := golem.boss_position
	golem._walk(0.2, 1.0)
	check(absf(golem.boss_position.x - from.x) > 30.0, "off to one side")
	check(absf(golem.boss_position.distance_to(golem.player_position)
		- GolemArena.ORBIT_DISTANCE) < 10.0, "still at arm's length")
	golem.boss_position = Vector2(480, 180)
	golem.player_position = Vector2(480, 470)
	golem._walk(0.2, 1.0)
	check(golem.boss_position.y > 200.0, "closes in from afar")
	# Pressed to a wall, it goes back the other way.
	golem.boss_position = Vector2(GolemArena.BOUNDS.position.x + GolemArena.BOSS_RADIUS, 290)
	golem.player_position = golem.boss_position + Vector2(GolemArena.ORBIT_DISTANCE, 0)
	golem.orbit = 1.0
	for i in 2:
		golem._walk(0.1, 1.0)
	check(golem.boss_position.distance_to(Vector2(
		GolemArena.BOUNDS.position.x + GolemArena.BOSS_RADIUS, 290)) > 0.0, "not stuck")
	golem.free()
