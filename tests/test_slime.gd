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
	arena.merge_wait = 1000.0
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
	check_eq(SlimeArena.worth(0), 3995, "the whole swarm")
	check_eq(arena.swarm_left(), 1.0, "full")
	_kill(arena.slimes[0])
	check(is_equal_approx(arena.swarm_left(), 3495.0 / 3995.0), "the king's share is gone")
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
	check(is_equal_approx(slowed, arena.stats.speed * SlimeArena.OOZE_SLOW * 0.05), "slowed")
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


func test_three_of_a_kind_fuse_back_together() -> void:
	var arena := _arena()
	_kill(arena.slimes[0])
	_hold(arena)
	arena.merge_wait = 0.0
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.merging.size(), 3, "drawing together")
	_wait(arena, SlimeArena.MERGE_TIME + 0.1)
	check_eq([arena.slimes.size(), arena.slimes[0].size], [1, 0], "a king again")
	check_eq(arena.slimes[0].health.points, SlimeArena.HEALTH[0], "whole, but no more than that")
	arena.free()


func test_killing_one_breaks_a_merge() -> void:
	var arena := _arena()
	_kill(arena.slimes[0])
	_hold(arena)
	arena.merge_wait = 0.0
	arena.step(0.05, Vector2.ZERO, false)
	_kill(arena.slimes[0])
	check(arena.merging.is_empty(), "broken up")
	check(arena.slimes.all(func(s: Dictionary) -> bool: return not s.merging), "all let go")
	check_eq(arena.slimes.size(), 5, "two large and three from the third")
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
	game.arena.boss_health.damage(GolemArena.BOSS_HEALTH)
	check(game.skill_tree.guardian_beaten, "beaten")
	check_eq(game.skill_tree.cores(), 2, "a second core")
	game.free()
	DirAccess.remove_absolute(PATH)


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
	check_eq([skills.stage(), skills.cores()], [2, 2], "at the forest with both cores")
	DirAccess.remove_absolute(PATH)
