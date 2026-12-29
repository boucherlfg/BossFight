extends "res://tests/test_case.gd"

const ForestArena := preload("res://scripts/forest_arena.gd")
const ForestBrain := preload("res://scripts/forest_brain.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Game := preload("res://scripts/game.gd")

const Attack := ForestBrain.Attack
const PATH := "user://test_second_floor.json"


func _arena(core: String, levels: Dictionary = {}) -> ForestArena:
	var skills := SkillTree.new()
	skills.levels = levels
	skills.choose_core(core)
	var arena := ForestArena.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	arena.set_process(false)
	# Attacks are only cast by the test unless it says otherwise.
	arena.pause_time = 1000.0
	return arena


func _beside_boss(arena: ForestArena) -> void:
	arena.player_position = arena.boss_position + Vector2(-arena.boss_radius - 30, 0)


func _wait(arena: ForestArena, seconds: float) -> void:
	for i in roundi(seconds / 0.05):
		arena.step(0.05, Vector2.ZERO, false)


func test_patterns_are_fixed_and_the_dark_holds_them() -> void:
	var brain := ForestBrain.new()
	for attack in ForestBrain.TREE_PATTERN:
		check_eq(brain.next(false, false), attack, "tree order")
	check_eq(brain.next(true, false), Attack.GRAB, "ghost starts over")
	check_eq(brain.next(true, true), Attack.GRAB, "grabs in the dark")
	check_eq(brain.next(true, false), Attack.POSSESS, "then carries on")


func test_she_tears_free_at_half_health() -> void:
	var arena := _arena("ember")
	arena.step(0.05, Vector2.ZERO, false)
	check(not arena.ghost_phase, "rooted")
	arena.boss_health.damage(ForestArena.MOTHER_HEALTH / 2)
	arena.step(0.05, Vector2.ZERO, false)
	check(arena.ghost_phase, "ghost")
	arena.free()


func test_roots_and_sweep_hit_only_their_zones() -> void:
	var arena := _arena("ember")
	arena.player_position = Vector2(400, 290)
	arena.cast(Attack.SWEEP)
	arena.player_position = arena.boss_position + Vector2(100, 0)
	_wait(arena, 1.0)
	check_eq(arena.player_health.points, 70, "safe behind the trunk")
	arena.cast(Attack.ROOTS)
	_wait(arena, 1.6)
	check(arena.player_health.points < 70, "stood in the roots")
	arena.free()


func test_seeds_leave_thorns() -> void:
	var arena := _arena("ember")
	arena.cast(Attack.SEEDS)
	arena.player_position = Vector2(100, 100)
	_wait(arena, 1.2)
	check_eq(arena.thorns.size(), 5, "thorns")
	arena.free()


func test_grab_hides_her_then_she_lands_there() -> void:
	var arena := _arena("ember")
	arena.boss_health.damage(5000)
	arena.step(0.05, Vector2.ZERO, false)
	arena.player_position = Vector2(200, 200)
	arena.cast(Attack.GRAB)
	check(arena.is_vanished(), "gone")
	arena.player_position = Vector2(700, 400)
	_wait(arena, 1.0)
	check(not arena.is_vanished(), "back")
	check(arena.boss_position.distance_to(Vector2(200, 200)) < 20, "where the lantern was")
	arena.free()


func test_possession_reverses_controls() -> void:
	var arena := _arena("ember")
	arena.cast(Attack.POSSESS)
	arena.player_position = arena.boss_position
	arena.step(0.05, Vector2.ZERO, false)
	var x := arena.player_position.x
	arena.step(0.1, Vector2.RIGHT, false)
	check(arena.player_position.x < x, "walks the wrong way")
	arena.free()


func test_lantern_darkens_until_broken_and_burns_if_left() -> void:
	var arena := _arena("ember")
	arena.cast(Attack.LANTERN)
	check(arena.is_dark(), "dark")
	_wait(arena, ForestArena.LANTERN_GRACE - 0.5)
	check_eq(arena.player_health.points, 70, "grace")
	_wait(arena, 1.0)
	check(arena.player_health.points < 70, "then damage")
	arena.player_position = arena.lantern.pos
	for i in ForestArena.LANTERN_HITS:
		arena.attack_cooldown = 0.0
		arena.step(0.01, Vector2.ZERO, true)
	check(not arena.is_dark(), "broken")
	arena.free()


func test_ember_burns_and_bursts() -> void:
	var arena := _arena("ember")
	_beside_boss(arena)
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.stacks, 1, "one stack")
	_wait(arena, 2.0)
	check(arena.damage_dealt >= 7, "burning")
	var before := arena.damage_dealt
	arena.use_power()
	check_eq(arena.damage_dealt - before, 12, "burst")
	check_eq(arena.stacks, 0, "spent")
	arena.free()


func test_gale_shoots_from_afar_and_stuns() -> void:
	var arena := _arena("gale")
	arena.player_position = Vector2(60, 290)
	arena.step(0.01, Vector2.ZERO, true)
	check(arena.damage_dealt > 0 and arena.damage_dealt < 6, "weaker from afar")
	arena.cast(Attack.SWEEP)
	arena.use_power()
	var left: float = arena.hazards[0].left
	_wait(arena, 0.5)
	check_eq(arena.hazards[0].left, left, "frozen")
	_wait(arena, 0.5)
	check(arena.hazards[0].left < left, "resumes")
	arena.free()


func test_spirit_draws_attacks_hurts_and_fades() -> void:
	var arena := _arena("spirit")
	arena.player_position = Vector2(200, 200)
	arena.use_power()
	arena.player_position = Vector2(800, 450)
	check_eq(arena.target(), Vector2(200, 200), "boss aims at the spirit")
	for i in 2:
		arena.cast(Attack.GRAB)
		_wait(arena, 1.0)
	check(arena.spirit.is_empty(), "two hits end it")
	check(arena.damage_dealt > 0, "it dealt damage")
	check_eq(arena.spirit_uses, 1, "one summon left")
	check_eq(arena.player_health.points, 70, "player untouched")
	arena.free()


func test_core_is_permanent_and_limits_the_tree() -> void:
	var skills := SkillTree.new()
	skills.essence = 1000
	check(not skills.buy("gale_stun"), "no core yet")
	check(skills.choose_core("gale"), "chosen")
	check(not skills.choose_core("ember"), "for good")
	check(skills.buy("gale_stun"), "own branch")
	check(not skills.buy("ember_burn"), "not the others")


func test_beating_the_guardian_leads_to_the_forest() -> void:
	DirAccess.remove_absolute(PATH)
	var game := Game.new()
	game.save_path = PATH
	tree.root.add_child(game)
	game.set_process(false)
	game.start_fight()
	var fight := game.arena
	fight.boss_health.damage(Game.Arena.BOSS_HEALTH)
	fight._report()
	check(SaveGame.load_tree(PATH).guardian_beaten, "saved at once")
	game._process(Game.RESULT_TIME + 0.1)
	check(game.arena == fight and game.camp == null, "still in the temple")
	fight.player_position = fight.core_position
	fight.step(1.0, Vector2.ZERO, false)
	fight.player_position = Game.Arena.DOORWAY.get_center()
	fight.step(0.01, Vector2.ZERO, false)
	check(game.camp.forest and game.camp.has_core, "haunted forest, core in hand")
	game.show_tree()
	game.screen.buttons["spirit"].pressed.emit()
	check_eq(SaveGame.load_tree(PATH).core, "spirit", "choice saved")
	check(not game.screen.buttons["gale"].visible, "the others are gone")
	check(game.screen.buttons["spirit_uses"].visible, "its upgrades appear")
	game.screen.back_button.pressed.emit()
	check(not game.camp.has_core, "core spent")
	game.start_fight()
	check(game.arena is ForestArena, "new boss")
	game.free()
	DirAccess.remove_absolute(PATH)


func test_the_core_unlocks_one_power_node() -> void:
	var skills := SkillTree.new()
	check(not skills.buy("ember"), "the guardian still stands")
	skills.guardian_beaten = true
	check_eq(skills.cores(), 1, "one core")
	check(not skills.buy("ember_burn"), "power first")
	check(skills.buy("ember"), "unlocked without relics")
	check_eq(skills.core, "ember", "power")
	check_eq(skills.cores(), 0, "spent")
	check(not skills.buy("gale"), "only one")


func test_an_older_save_keeps_its_power() -> void:
	FileAccess.open(PATH, FileAccess.WRITE).store_string('{"core": "gale", "levels": {}}')
	var skills := SaveGame.load_tree(PATH)
	check_eq(skills.level("gale"), 1, "node owned")
	check_eq(skills.cores(), 0, "no spare core")
	DirAccess.remove_absolute(PATH)


func test_core_must_be_walked_over_before_the_door_opens() -> void:
	var arena := Game.Arena.new()
	tree.root.add_child(arena)
	arena.set_process(false)
	var exits: Array = []
	arena.exited.connect(func() -> void: exits.append(true))
	arena.player_position = Vector2(100, 400)
	arena.boss_health.damage(Game.Arena.BOSS_HEALTH)
	arena._report()
	var core := arena.core_position
	arena.player_position = Game.Arena.DOORWAY.get_center()
	arena.step(1.0, Vector2.ZERO, false)
	check(not arena.core_taken and exits.is_empty(), "no door without the core")
	arena.player_position = core + Vector2(-100, 0)
	for i in 20:
		arena.step(0.05, Vector2.RIGHT, false)
	check(arena.core_taken, "picked up on the way past")
	arena.player_position = Game.Arena.DOORWAY.get_center() + Vector2(0, 80)
	for i in 20:
		arena.step(0.05, Vector2.UP, false)
	check_eq(exits.size(), 1, "walked out, once")
	arena.free()


func test_the_second_boss_drops_no_core() -> void:
	var arena := _arena("ember")
	check(not arena.drops_core, "no core")
	arena.free()


func test_a_powers_upgrades_are_all_open_at_once() -> void:
	for core: String in SkillTree.CORES:
		var skills := SkillTree.new()
		skills.essence = 100000
		skills.choose_core(core)
		var upgrades := 0
		for id: String in SkillTree.SKILLS:
			if SkillTree.SKILLS[id].get("core") == core:
				upgrades += 1
				check(skills.can_buy(id), id)
		check_eq(upgrades, 3, core)
