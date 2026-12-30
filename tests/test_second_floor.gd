extends "res://tests/test_case.gd"

const Health := preload("res://scripts/health.gd")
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
	referee(arena)
	arena.set_process(false)
	arena.resistance = 0.0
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
	check_eq(brain.next(true, true), Attack.POSSESS, "sends the wisp in the dark")
	check_eq(brain.next(true, false), Attack.DASH, "then carries on")


func test_the_ghost_rises_when_the_tree_falls() -> void:
	var arena := _arena("ember")
	arena.step(0.05, Vector2.ZERO, false)
	check(not arena.ghost_phase, "rooted")
	arena.boss_health.damage(ForestArena.TREE_HEALTH)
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
	arena.boss_health.damage(ForestArena.TREE_HEALTH)
	arena.step(0.05, Vector2.ZERO, false)
	arena.player_position = Vector2(200, 200)
	arena.cast(Attack.GRAB)
	check(arena.is_vanished(), "gone")
	arena.player_position = Vector2(700, 400)
	_wait(arena, 1.0)
	check(not arena.is_vanished() and arena.hazards.is_empty(), "once, then back for good")
	check(arena.boss_position.distance_to(Vector2(200, 200)) < 60, "where the warning was")
	arena.free()


func test_the_ghost_dashes_through_the_player_twice() -> void:
	var arena := _arena("ember")
	arena.boss_health.damage(ForestArena.TREE_HEALTH)
	arena.step(0.05, Vector2.ZERO, false)
	arena.player_health = Health.new(1000)
	arena.boss_position = Vector2(200, 270)
	arena.player_position = Vector2(450, 270)
	arena.cast(Attack.DASH)
	check(not arena.is_vanished(), "in plain sight")
	_wait(arena, 0.5)
	check_eq(arena.boss_position, Vector2(200, 270), "holds still to aim")
	_wait(arena, 0.4)
	check_eq(arena.player_health.points, 1000 - ForestArena.DASH_DAMAGE, "passed through")
	check(arena.boss_position.x > 500.0, "and beyond")
	_wait(arena, 1.0)
	check_eq(arena.player_health.points, 1000 - 2 * ForestArena.DASH_DAMAGE, "and back")
	check(arena.boss_position.x < 450.0, "to the other side")
	check(arena.hazards.is_empty(), "twice, no more")
	arena.free()


func test_a_ghost_dash_can_be_stepped_out_of() -> void:
	var arena := _arena("ember")
	arena.boss_health.damage(ForestArena.TREE_HEALTH)
	arena.step(0.05, Vector2.ZERO, false)
	arena.boss_position = Vector2(200, 270)
	arena.player_position = Vector2(450, 270)
	arena.cast(Attack.DASH)
	arena.player_position = Vector2(450, 420)
	_wait(arena, 0.9)
	check_eq(arena.player_health.points, arena.player_health.max_points, "missed")
	arena.free()


func test_the_ghost_rests_for_three_seconds() -> void:
	var arena := _arena("ember")
	arena.boss_health.damage(ForestArena.TREE_HEALTH)
	arena.step(0.05, Vector2.ZERO, false)
	arena.pause_time = 0.0
	arena.player_position = Vector2(100, 100)
	arena.cast(Attack.REST)
	var at := arena.boss_position
	_wait(arena, 2.9)
	check_eq(arena.boss_position, at, "still")
	check(arena.hazards.is_empty() and arena.wisp.is_empty(), "and harmless")
	_wait(arena, 0.3)
	check(arena.boss_position != at, "on the move again")
	check(Attack.REST in ForestArena.ForestBrain.GHOST_PATTERN, "part of her cycle")
	arena.free()


func test_possession_reverses_controls() -> void:
	var arena := _arena("ember")
	arena.cast(Attack.POSSESS)
	# The wisp finds the player.
	arena.wisp.pos = arena.player_position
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
	_break_lantern(arena)
	check(not arena.is_dark(), "one lantern is all it takes")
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


func test_gale_reaches_far_only_after_a_gust_and_its_shots_stun() -> void:
	var arena := _arena("gale")
	arena.player_position = Vector2(60, 290)
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.damage_dealt, 0, "a plain whip is short")
	arena.cast(Attack.SWEEP)
	arena.use_power()
	check_eq(arena.stun_time, 0.0, "the gust alone does not stun")
	arena.step(0.001, Vector2.ZERO, true)
	check(arena.stun_time > 0.0, "the shot does")
	check_eq(arena.damage_dealt, 6, "as strong from afar")
	check_eq(arena.player_effects()[-1].icon, "wind", "shown on the player")
	var left: float = arena.hazards[0].left
	_wait(arena, 0.5)
	check_eq(arena.hazards[0].left, left, "frozen")
	_wait(arena, 0.5)
	check(arena.hazards[0].left < left, "resumes")
	# The shots wait for the player, however long.
	_wait(arena, 10.0)
	arena.hazards.clear()
	check_eq(arena.wind_shots, 3, "one of four spent")
	for i in 3:
		arena.attack_cooldown = 0.0
		arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.wind_shots, 0, "all spent")
	var dealt := arena.damage_dealt
	arena.attack_cooldown = 0.0
	arena.hazards.clear()
	arena.step(0.01, Vector2.ZERO, true)
	check_eq(arena.damage_dealt, dealt, "short again")
	arena.free()


func test_the_quiver_adds_wind_shots() -> void:
	var arena := _arena("gale", {"gale_quiver": 2})
	arena.use_power()
	check_eq(arena.wind_shots, 6, "four and two more")
	check_eq(arena.player_effects()[-1].count, 6, "counted on screen")
	arena.free()


func test_spirit_draws_attacks_hurts_and_dies() -> void:
	var arena := _arena("spirit", {"spirit_hp": 1})
	arena.player_position = Vector2(200, 200)
	arena.use_power()
	arena.player_position = Vector2(800, 450)
	check_eq(arena.target(), Vector2(200, 200), "boss aims at the spirit")
	_wait(arena, 1.1)
	check(arena.damage_dealt > 0, "it dealt damage")
	# Two grabs, both on the decoy's turn.
	for i in 2:
		arena._decoy_next = true
		arena.cast(Attack.GRAB)
		_wait(arena, 1.0)
	check(arena.spirit.is_empty(), "two hits end it")
	check_eq(arena.spirit_uses, 0, "the only summon, unless upgraded")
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
	game.skill_tree.choose_core("ember")
	game.start_fight()
	var fight := game.arena
	fight.boss_health.damage(fight.boss_health.points)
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
	check_eq(SaveGame.load_tree(PATH).second_core, "spirit", "choice saved")
	var other: Button = game.screen.buttons["gale"]
	check(other.visible and other.disabled, "the others stay, out of reach")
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
	skills.slime_beaten = true
	check_eq(skills.cores(), 1, "one core")
	check(not skills.buy("ember_burn"), "power first")
	check(skills.buy("ember"), "unlocked without relics")
	check_eq(skills.core, "ember", "power")
	check_eq(skills.cores(), 0, "spent")
	check(not skills.buy("gale"), "only one")


func test_powers_show_before_any_core_is_won() -> void:
	var skills := SkillTree.new()
	for id in SkillTree.CORES:
		check(skills.is_available(id) and skills.is_unlocked(id), id + " shown")
		check(not skills.can_buy(id), id + " not yet for sale")
	check(not skills.is_available("spirit_uses"), "its upgrades wait for the power")


func test_an_older_save_keeps_its_power() -> void:
	FileAccess.open(PATH, FileAccess.WRITE).store_string('{"core": "gale", "levels": {}}')
	var skills := SaveGame.load_tree(PATH)
	check_eq(skills.level("gale"), 1, "node owned")
	check_eq(skills.cores(), 0, "no spare core")
	DirAccess.remove_absolute(PATH)


func test_core_must_be_walked_over_before_the_door_opens() -> void:
	var arena := Game.Arena.new()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	var exits: Array = []
	arena.exited.connect(func() -> void: exits.append(true))
	arena.player_position = Vector2(100, 400)
	arena.boss_health.damage(Game.Arena.BOSS_HEALTH)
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


func test_the_mother_drops_a_core_too() -> void:
	var arena := _arena("ember")
	arena.boss_health.damage(ForestArena.TREE_HEALTH)
	arena.boss_health.damage(ForestArena.GHOST_HEALTH)
	check(arena.drops_core and not arena.core_taken, "a core to pick up")
	arena.free()


func test_each_power_opens_three_upgrades_then_four_more() -> void:
	for core: String in SkillTree.CORES:
		var skills := SkillTree.new()
		skills.essence = 1000000
		skills.choose_core(core)
		var first: Array = []
		var second: Array = []
		for id: String in SkillTree.SKILLS:
			var skill: Dictionary = SkillTree.SKILLS[id]
			if skill.get("core") != core:
				continue
			(first if skill.requires == core else second).append(id)
		# Gale's quicker cooldown is in the second row, its quiver in the first.
		check_eq([first.size(), second.size()], [4, 4], core)
		for id: String in second:
			check(not skills.can_buy(id), id + " waits")
		for id: String in first:
			check(skills.buy(id), id)
		for id: String in second:
			check_eq(skills.cost(id), 2200, id + " price")
			check(skills.can_buy(id), id)


func _strike(arena: ForestArena) -> void:
	_beside_boss(arena)
	arena.attack_cooldown = 0.0
	arena.step(0.001, Vector2.ZERO, true)


func test_deeper_burn_and_kindling() -> void:
	var arena := _arena("ember", {"ember_deep": 2, "ember_kindling": 2})
	for i in 9:
		_strike(arena)
	check_eq(arena.stacks, 7, "two more stacks")
	arena.use_power()
	check_eq(arena.stacks, 2, "two kept")
	arena.free()


func test_wildfire_doubles_the_burn_at_full_stacks() -> void:
	var arena := _arena("ember", {"ember_wildfire": 3})
	arena.ember_stacks = 4
	arena.stacks = 4
	arena.stack_time = 100.0
	_wait(arena, 1.01)
	var partial := arena.damage_dealt
	arena.ember_stacks = 5
	arena.stacks = 5
	_wait(arena, 1.0)
	check_eq(partial, 4, "one per stack")
	check(arena.damage_dealt - partial >= 9, "twice as fast")
	arena.free()


func test_cauterize_heals_per_stack_burst() -> void:
	var arena := _arena("ember", {"ember_cauterize": 2})
	arena.player_health.points = 10
	arena.ember_stacks = 5
	arena.stacks = 5
	arena.use_power()
	check_eq(arena.player_health.points, 30, "four per stack")
	arena.free()


func test_exposed_and_eye_of_the_storm_work_during_a_stun() -> void:
	var arena := _arena("gale", {"gale_exposed": 3, "gale_eye": 3, "gale_squall": 3})
	arena.player_health.points = 10
	arena._damage_boss(100)
	check_eq(arena.damage_dealt, 100, "not stunned")
	check_eq(arena.player_health.points, 10, "no healing")
	arena.use_power()
	check_eq(arena.power_cooldown, 11.0, "quick squall")
	arena.step(0.001, Vector2.ZERO, true)
	check(arena.power_cooldown > arena.stun_time, "never stunned for good")
	var dealt := arena.damage_dealt
	arena._damage_boss(100)
	check_eq(arena.damage_dealt - dealt, 160, "exposed")
	check_eq(arena.player_health.points, 24, "9% of 160")
	arena.free()


func test_sharpshooter_makes_long_shots_stronger() -> void:
	var far := _arena("gale", {"gale_sharp": 3})
	far.player_position = Vector2(40, 290)
	far.use_power()
	far.step(0.001, Vector2.ZERO, true)
	check(far.damage_dealt > 6, "more than up close")
	far.free()


func test_haunting_pace_and_soul_siphon() -> void:
	var arena := _arena("spirit", {"spirit_pace": 3, "spirit_siphon": 3, "spirit_damage": 1})
	arena.player_health.points = 10
	arena.use_power()
	_wait(arena, 1.8)
	check_eq(arena.damage_dealt, 15, "three strikes instead of one")
	check_eq(arena.player_health.points, 14, "30% healed")
	arena.free()


func test_a_decoys_healing_is_shown_on_the_player() -> void:
	var arena := _arena("spirit", {"spirit_siphon": 3, "spirit_damage": 3})
	arena.player_health.points = 10
	arena.use_power()
	_wait(arena, 1.2)
	var heals := arena.numbers.filter(func(n: Dictionary) -> bool: return n.get("heal", false))
	check_eq(heals.size(), 1, "shown once")
	check_eq(heals[0].amount, arena.player_health.points - 10, "what was healed")
	check(SkillTree.SKILLS.spirit_siphon.text.contains("heal you"), "says who heals")
	arena.free()


func test_a_decoys_blow_is_seen_to_cross_the_floor() -> void:
	var arena := _arena("spirit")
	arena.player_position = Vector2(200, 400)
	arena.use_power()
	_wait(arena, 1.05)
	var bolts := arena.effects.filter(func(e: Dictionary) -> bool: return e.kind == "bolt")
	check_eq(bolts.size(), 1, "one blow")
	check_eq(bolts[0].from, Vector2(200, 384), "from the decoy")
	check_eq(bolts[0].to, arena.boss_position, "to the boss")
	arena.free()


func test_kinship_adds_damage_for_every_spirit_out() -> void:
	var arena := _arena("spirit", {"spirit_kinship": 3, "spirit_uses": 1, "blade": 1})
	_strike(arena)
	check_eq(arena.damage_dealt, 16, "alone")
	arena.use_power()
	_strike(arena)
	check_eq(arena.damage_dealt, 16 + 18, "15% with one spirit")
	arena.use_power()
	_strike(arena)
	check_eq(arena.damage_dealt, 16 + 18 + 21, "30% with two")
	arena.free()


func test_a_bare_decoy_falls_to_one_hit() -> void:
	var arena := _arena("spirit")
	arena.use_power()
	check_eq(arena.spirit.hp, 1, "one hit")
	arena._hit_spirit()
	check(arena.spirit.is_empty(), "gone")
	arena.free()


func test_attacks_alternate_between_decoy_and_player() -> void:
	var arena := _arena("spirit")
	arena.player_position = Vector2(200, 200)
	arena.use_power()
	arena.player_position = Vector2(800, 450)
	var aims: Array = []
	for i in 4:
		arena.hazards.clear()
		arena.cast(Attack.GRAB)
		aims.append(arena.hazards[0].pos)
	var decoy := Vector2(200, 200)
	var player := Vector2(800, 450)
	check_eq(aims, [decoy, player, decoy, player], "by turns")
	arena.free()


func test_every_charge_can_stand_at_once() -> void:
	var arena := _arena("spirit", {"spirit_uses": 1})
	arena.player_position = Vector2(200, 200)
	arena.use_power()
	arena.power_cooldown = 0.0
	arena.player_position = Vector2(700, 400)
	arena.use_power()
	check_eq(arena.spirits.size(), 2, "both charges standing")
	check_eq(arena.target(), Vector2(700, 400), "the newest draws her")
	_wait(arena, 1.2)
	check_eq(arena.damage_dealt, 4, "each strikes")
	check_eq(arena.boss_effects()[-1].count, 2, "counted on screen")
	arena.spirit.hp = 1
	arena._hit_spirit()
	check_eq(arena.spirits.size(), 1, "one falls")
	check_eq(arena.target(), Vector2(200, 200), "the other takes over")
	arena.free()


func test_an_untouched_spirit_never_leaves() -> void:
	var arena := _arena("spirit")
	arena.player_position = Vector2(200, 200)
	arena.use_power()
	_wait(arena, 30.0)
	check(not arena.spirit.is_empty(), "still there")
	check_eq(arena.boss_effects()[-1].fraction, 1.0, "unharmed")
	arena.free()


func test_parting_gift_explodes_near_the_boss_only() -> void:
	var arena := _arena("spirit", {"spirit_gift": 2, "spirit_uses": 1})
	_beside_boss(arena)
	arena.use_power()
	arena.spirit.hp = 1
	arena._hit_spirit()
	check_eq(arena.damage_dealt, 80, "blast when destroyed")
	arena.player_position = Vector2(60, 100)
	arena.power_cooldown = 0.0
	arena.player_position = Vector2(60, 100)
	arena.use_power()
	arena.spirit.hp = 1
	arena._hit_spirit()
	check(arena.spirit.is_empty(), "destroyed")
	check_eq(arena.damage_dealt, 80, "too far to reach")
	arena.free()


func test_power_button_fills_as_the_power_recharges() -> void:
	var gale := _arena("gale")
	gale.use_power()
	_wait(gale, 10.0)
	check(absf(gale.touch.power_fraction - 0.5) < 0.02, "half way through the gust cooldown")
	gale.free()

	var spirit := _arena("spirit", {"spirit_uses": 1})
	spirit.use_power()
	_wait(spirit, 12.0)
	check(absf(spirit.touch.power_fraction - 0.5) < 0.02, "the spent charge is half back")
	check(spirit.touch.power_ready, "one still in hand")
	spirit.free()


func test_summon_charges_come_back_one_at_a_time() -> void:
	for levels: Array in [[{}, 24.0], [{"spirit_quick": 3}, 12.0]]:
		var arena := _arena("spirit", levels[0])
		arena.use_power()
		check_eq(arena.spirit_uses, 0, "spent")
		arena.use_power()
		check_eq(arena.spirits.size(), 1, "nothing left to spend")
		_wait(arena, levels[1] + 0.1)
		check_eq(arena.spirit_uses, 1, "back")
		_wait(arena, levels[1] + 0.1)
		check_eq(arena.spirit_uses, 1, "never more than the most")
		arena.free()


func test_a_thorn_shoves_the_player_off_it() -> void:
	var arena := _arena("ember")
	arena.player_position = Vector2(300, 400)
	arena.thorns.append(Vector2(280, 400))
	for i in 8:
		arena.step(0.05, Vector2.ZERO, false)
	check(arena.player_position.x > 340.0, "knocked away")
	check(arena.player_health.points < arena.player_health.max_points, "and stung")
	arena.free()


func test_nothing_the_mother_made_outlives_her() -> void:
	var arena := _arena("ember")
	arena.cast(Attack.SEEDS)
	_wait(arena, 1.2)
	arena.cast(Attack.ROOTS)
	arena.cast(Attack.POSSESS)
	arena.cast(Attack.LANTERN)
	arena.possessed_time = 2.0
	arena.boss_health.damage(ForestArena.TREE_HEALTH)
	arena.boss_health.damage(ForestArena.GHOST_HEALTH)
	arena.step(0.05, Vector2.ZERO, false)
	check(arena.hazards.is_empty() and arena.thorns.is_empty(), "no warnings or thorns")
	check(arena.wisp.is_empty() and not arena.is_dark(), "no wisp or darkness")
	check_eq(arena.possessed_time, 0.0, "no curse")
	arena.free()


func test_a_killing_burst_ends_the_fight() -> void:
	var arena := _arena("ember")
	var endings: Array = []
	arena.boss_died.connect(func() -> void: endings.append(arena.damage_dealt))
	arena.cast(Attack.ROOTS)
	arena.boss_health.damage(ForestArena.TREE_HEALTH)
	arena.cast(Attack.ROOTS)
	arena.boss_health.damage(ForestArena.GHOST_HEALTH - 1)
	arena.ember_stacks = 5
	arena.stacks = 5
	arena.use_power()
	_wait(arena, 0.2)
	check_eq(endings, [1], "reported once")
	check(arena.hazards.is_empty(), "warnings gone")
	arena.free()


func _break_lantern(arena: ForestArena) -> void:
	arena.player_position = arena.lantern.pos
	for i in ForestArena.LANTERN_HITS:
		arena.attack_cooldown = 0.0
		arena.step(0.01, Vector2.ZERO, true)


func test_one_blow_on_one_lantern_lifts_the_dark() -> void:
	var arena := _arena("ember")
	arena.cast(Attack.LANTERN)
	arena.player_position = arena.lantern.pos
	arena.step(0.01, Vector2.ZERO, true)
	check(not arena.is_dark(), "light again")
	arena.free()


func test_each_form_has_its_own_health_and_only_the_last_ends_the_fight() -> void:
	var arena := _arena("ember")
	var deaths: Array = []
	arena.boss_died.connect(func() -> void: deaths.append(true))
	check_eq(arena.boss_health.max_points, 25000, "tree")
	arena._damage_boss(30000)
	check(arena.ghost_phase and not arena.is_over(), "the fight goes on")
	check_eq(arena.boss_health.points, 25000, "a full ghost, no overkill carried")
	check_eq(arena.damage_dealt, 25000, "paid for the tree alone")
	arena._damage_boss(25000)
	check_eq(deaths.size(), 1, "one death")
	check(arena.is_over(), "won")
	arena.free()


func test_below_half_health_both_forms_are_faster_and_hit_harder() -> void:
	var arena := _arena("ember")
	for ghost: bool in [false, true]:
		arena.hazards.clear()
		arena.cast(Attack.ROOTS)
		var calm: Dictionary = arena.hazards[0]
		arena.hazards.clear()
		arena.boss_health.points = arena.boss_health.max_points / 2
		arena.cast(Attack.ROOTS)
		var furious: Dictionary = arena.hazards[0]
		check(furious.windup < calm.windup, "faster")
		check(furious.damage > calm.damage, "harder")
		if not ghost:
			arena.boss_health.damage(arena.boss_health.points)
	arena.free()


func test_the_wisp_hunts_in_the_dark() -> void:
	var arena := _arena("ember")
	arena.boss_health.damage(ForestArena.TREE_HEALTH)
	arena.player_health.points = 100000
	arena.cast(Attack.LANTERN)
	arena.pause_time = 0.0
	var seen := false
	for i in 200:
		arena.step(0.05, Vector2.ZERO, false)
		seen = seen or (arena.is_dark() and not arena.wisp.is_empty())
	check(seen, "a wisp in the dark")
	arena.free()


func test_burn_and_stun_show_on_the_boss() -> void:
	var ember := _arena("ember")
	_strike(ember)
	_strike(ember)
	var burn: Dictionary = ember.boss_effects()[-1]
	check_eq([burn.icon, burn.count], ["burn", 2], "a flame with its stacks")
	ember.free()
	var gale := _arena("gale")
	gale.use_power()
	gale.step(0.001, Vector2.ZERO, true)
	check_eq(gale.boss_effects()[-1].icon, "stun", "stunned")
	gale.free()


func test_every_effect_has_an_icon() -> void:
	var ember := _arena("ember", {"ember_trail": 1})
	ember.fires.append({"pos": ember.boss_position, "left": 3.0})
	ember.possessed_time = 1.0
	ember.step(0.05, Vector2.ZERO, false)
	check_eq(ember.boss_effects()[-1].icon, "trail", "standing in fire")
	check_eq(ember.player_effects()[-1].icon, "possessed", "cursed")
	ember.free()
	var gale := _arena("gale", {"gale_exposed": 1})
	gale.use_power()
	gale.step(0.001, Vector2.ZERO, true)
	var open_to_harm: Array = gale.boss_effects().filter(
		func(e: Dictionary) -> bool: return e.icon == "weak")
	check_eq(open_to_harm.size(), 1, "open to harm")
	check_eq(open_to_harm[0].count, 4, "four stacks")
	gale.free()
	var spirit := _arena("spirit", {"spirit_uses": 1})
	spirit.use_power()
	spirit.step(0.05, Vector2.ZERO, false)
	check_eq(spirit.boss_effects()[-1].icon, "taunt", "drawn to the spirit")
	check_eq(spirit.touch.abilities()[-1].count, 1, "one summon left")
	spirit.free()


func test_each_power_has_its_own_burst_of_colour() -> void:
	var kinds := {"ember": "burst", "gale": "gust", "spirit": "summon"}
	for core: String in kinds:
		var arena := _arena(core)
		arena.ember_stacks = 1
		arena.stacks = 1
		arena.use_power()
		check(arena.effect_progress(kinds[core]) >= 0.0, kinds[core])
		arena.free()


func test_every_power_has_a_cooldown_that_can_be_shortened() -> void:
	var cases := {"ember": ["ember_quick", 12.0, 6.0], "gale": ["gale_squall", 20.0, 11.0]}
	for core: String in cases:
		var id: String = cases[core][0]
		for levels: Array in [[{}, cases[core][1]], [{id: 3}, cases[core][2]]]:
			var arena := _arena(core, levels[0])
			arena.ember_stacks = 1
			arena.stacks = 1
			arena.use_power()
			check_eq(arena.power_cooldown, levels[1], core)
			arena.free()


func test_summons_can_follow_one_another_at_once() -> void:
	var arena := _arena("spirit", {"spirit_uses": 2})
	for i in 3:
		arena.use_power()
	check_eq(arena.spirits.size(), 3, "no waiting between them")
	check_eq(arena.spirit_uses, 0, "all spent")
	arena.free()


func test_stacks_of_vulnerability_add_up() -> void:
	var arena := _arena("gale", {"gale_exposed": 1, "weak_damage": 2, "reach": 1})
	arena._open_weak_point()
	arena.use_power()
	arena.step(0.001, Vector2.ZERO, true)
	check_eq(arena.vulnerable_stacks(), 14, "ten and four")
	var dealt := arena.damage_dealt
	arena._damage_boss(100)
	check_eq(arena.damage_dealt - dealt, 170, "5% a stack")
	arena.free()


func test_the_forest_rages_as_soon_as_the_temple() -> void:
	var arena := _arena("ember")
	check_eq(arena.rage_limit, 60.0, "a minute")
	arena.free()


func test_gust_puts_a_bow_in_hand_until_its_shots_are_spent() -> void:
	var arena := _arena("gale")
	check(not arena.holds_bow(), "the whip to begin with")
	arena.use_power()
	check(arena.holds_bow(), "a bow")
	var shots := arena.wind_shots
	arena.player_position = arena.boss_position + Vector2(-300, 0)
	for i in shots:
		check(arena.holds_bow(), "still")
		arena.attack_cooldown = 0.0
		arena.step(0.01, Vector2.ZERO, true)
		check(arena.effects[-1].bow, "an arrow")
	check(not arena.holds_bow(), "the whip again")
	_beside_boss(arena)
	arena.attack_cooldown = 0.0
	arena.step(0.01, Vector2.ZERO, true)
	check(not arena.effects[-1].bow, "a lash")
	arena.free()


func test_the_sweep_lands_as_the_half_circle_it_warned_of() -> void:
	var arena := _arena("ember")
	arena.player_position = arena.boss_position + Vector2(-120, 0)
	# Enough health to live through it and see it land.
	arena.player_health.points = 1000
	arena.cast(Attack.SWEEP)
	var way: Vector2 = arena.hazards[0].dir
	_wait(arena, 1.0)
	var swings := arena.effects.filter(func(e: Dictionary) -> bool: return e.kind == "sweep")
	check_eq(swings.size(), 1, "a swing")
	check(swings[0].from.direction_to(swings[0].to).is_equal_approx(way), "the same side")
	check(not arena.effects.any(func(e: Dictionary) -> bool: return e.kind == "slam"),
		"no round burst")
	arena.free()


func test_the_furious_ghost_dashes_thrice_and_lights_three_lanterns() -> void:
	var arena := _arena("ember")
	arena.boss_health.damage(ForestArena.TREE_HEALTH)
	arena.player_health.points = 1000
	arena.cast(Attack.DASH)
	check_eq(arena.hazards[0].more, ForestArena.DASHES - 1, "twice while healthy")
	arena.hazards.clear()
	arena.cast(Attack.LANTERN)
	check_eq(arena.lanterns.size(), 1, "one lantern while healthy")
	arena.lanterns.clear()
	arena.boss_health.points = ForestArena.GHOST_HEALTH / 2
	arena.cast(Attack.DASH)
	check_eq(arena.hazards[0].more, 2, "three dashes")
	arena.hazards.clear()
	arena.cast(Attack.LANTERN)
	check_eq(arena.lanterns.size(), 3, "three lanterns")
	var places: Array = []
	for lit in arena.lanterns:
		check(lit.pos not in places, "each in its own corner")
		places.append(lit.pos)
	for i in 3:
		check(arena.is_dark(), "still dark")
		_break_lantern(arena)
	check(not arena.is_dark(), "all broken")
	arena.free()


func test_burn_lands_in_ticks_that_grow_with_the_upgrades() -> void:
	var ticks: Array = []
	for level in [0, 3]:
		var arena := _arena("ember", {"ember_burn": level})
		arena.ember_stacks = 4
		arena.stacks = 4
		arena.stack_time = 10.0
		for i in 29:
			arena._update_burn(1.0 / 60.0)
		check_eq(arena.damage_dealt, 0, "not in driblets")
		arena._update_burn(1.0 / 60.0)
		ticks.append(arena.damage_dealt)
		arena.free()
	check_eq(ticks, [2, 8], "half a second of four stacks")
