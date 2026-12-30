extends "res://tests/test_case.gd"

const DemonArena := preload("res://scripts/demon_arena.gd")
const ForestArena := preload("res://scripts/forest_arena.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Game := preload("res://scripts/game.gd")
const Camp := preload("res://scripts/camp.gd")
const Sound := preload("res://scripts/sound.gd")
const Act := DemonArena.Act

const PATH := "user://test_demon.json"


## A fight where the demon waits to be told what to do.
func _arena(skills: SkillTree = SkillTree.new()) -> DemonArena:
	var arena := DemonArena.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.rest = 1000.0
	arena.player_health.max_points = 1000
	arena.player_health.points = 1000
	arena.boss_position = DemonArena.FLOOR_AT + Vector2(100, 0)
	arena.player_position = DemonArena.FLOOR_AT + Vector2(-100, 0)
	return arena


func _wait(arena: DemonArena, seconds: float) -> void:
	for i in ceili(seconds / 0.05):
		arena.step(0.05, Vector2.ZERO, false)


## Runs the act in hand to the moment it lands.
func _finish_act(arena: DemonArena) -> void:
	var act := arena.act
	for i in 400:
		if arena.act != act or arena.is_over():
			return
		arena.step(0.05, Vector2.ZERO, false)


func _lost(arena: DemonArena) -> int:
	return arena.player_health.max_points - arena.player_health.points


func test_the_volcano_stands_between_the_temple_and_the_forest() -> void:
	var skills := SkillTree.new()
	skills.guardian_beaten = true
	check_eq([skills.stage(), skills.cores()], [2, 2], "after the guardian")
	SaveGame.save_tree(skills, PATH)
	check_eq(SaveGame.load_tree(PATH).stage(), 2, "a new save waits at the volcano")
	skills.demon_beaten = true
	check_eq([skills.stage(), skills.cores()], [3, 3], "the forest, and a third core")
	SaveGame.save_tree(skills, PATH)
	check_eq(SaveGame.load_tree(PATH).stage(), 3, "kept")
	DirAccess.remove_absolute(PATH)


func test_saves_from_before_the_volcano_are_not_sent_back() -> void:
	for past: Array in [['{"guardian_beaten": true}', 3],
			['{"guardian_beaten": true, "mother_beaten": true}', 4],
			['{"slime_beaten": true}', 1]]:
		FileAccess.open(PATH, FileAccess.WRITE).store_string(past[0])
		check_eq(SaveGame.load_tree(PATH).stage(), past[1], past[0])
	DirAccess.remove_absolute(PATH)


func test_beating_the_tyrant_leads_to_the_forest() -> void:
	DirAccess.remove_absolute(PATH)
	var game := Game.new()
	game.save_path = PATH
	tree.root.add_child(game)
	game.set_process(false)
	game.skill_tree.guardian_beaten = true
	game.show_camp()
	check(game.camp.volcano and not game.camp.forest, "camped on the mountain")
	game.start_fight()
	check(game.arena is DemonArena, "the tyrant")
	var arena: DemonArena = game.arena
	# Beaten with most of the floor gone.
	arena.collapses = 4
	arena.boss_health.damage(DemonArena.HEALTH)
	check(SaveGame.load_tree(PATH).demon_beaten, "saved at once")
	check(arena.drops_core and not arena.core_taken, "a core to pick up")
	check(arena.solid_bodies().all(func(b: Dictionary) -> bool: return b.pos == arena.boss_position)
		and arena.pillars.is_empty(), "nothing left in the way")
	arena.core_age = DemonArena.CORE_DROP_TIME
	arena.player_position = arena.core_position
	arena.step(0.05, Vector2.ZERO, false)
	check(arena.core_taken, "picked up")
	# Walked, not placed, so that the floor's edge would stop it.
	for i in 400:
		if game.camp != null:
			break
		var way: Vector2 = DemonArena.DOORWAY.get_center() - arena.player_position
		arena.step(0.05, way.normalized(), false)
		game._process(0.05)
	check(game.camp != null and game.camp.forest, "on to the forest")
	game.start_fight()
	check(game.arena is ForestArena, "the Mother")
	game.free()
	DirAccess.remove_absolute(PATH)


func test_the_third_power_is_bought_with_its_core_and_saved() -> void:
	var skills := SkillTree.new()
	skills.demon_beaten = true
	skills.guardian_beaten = true
	for power: String in SkillTree.CORES:
		check(skills.buy(power), power)
	SaveGame.save_tree(skills, PATH)
	var loaded := SaveGame.load_tree(PATH)
	check_eq([loaded.third_core, loaded.stage()], ["spirit", 3], "kept, and no further on")
	DirAccess.remove_absolute(PATH)


func test_the_chain_drags_you_in_and_the_blast_leaves_fire() -> void:
	var arena := _arena()
	arena.begin(Act.CHAIN)
	_finish_act(arena)
	check_eq(_lost(arena), DemonArena.CHAIN_DAMAGE, "hooked")
	check_eq(arena.act, Act.BLAST, "and the blast is coming")
	_wait(arena, 0.3)
	check(arena.player_position.distance_to(arena.boss_position) < 80.0, "at its feet")
	_finish_act(arena)
	check_eq(_lost(arena), DemonArena.CHAIN_DAMAGE + DemonArena.BLAST_DAMAGE, "caught in it")
	check_eq(arena.zones.size(), 1, "the ground burns")
	# Held still again, or it goes on to its next chain and lights new fires.
	arena.rest = 1000.0
	var before := arena.player_health.points
	_wait(arena, 1.2)
	check(before - arena.player_health.points >= DemonArena.ZONE_DAMAGE * 2, "and hurts")
	arena.player_position = DemonArena.FLOOR_AT + Vector2(-200, 100)
	_wait(arena, DemonArena.ZONE_TIME)
	check(arena.zones.is_empty(), "until it goes out")
	arena.free()


func test_a_chain_that_misses_still_blows_up_where_it_fell() -> void:
	var arena := _arena()
	arena.begin(Act.CHAIN)
	var end := arena.aim
	arena.player_position = DemonArena.FLOOR_AT + Vector2(-100, 130)
	_finish_act(arena)
	check_eq(arena.act, Act.BLAST, "it goes off regardless")
	check_eq(arena.aim, end, "where the chain landed")
	_finish_act(arena)
	check_eq(_lost(arena), 0, "well clear")
	check_eq(arena.zones[0].pos, end, "burning there")
	arena.free()


func test_the_dive_follows_locks_crushes_and_cleaves() -> void:
	var arena := _arena()
	arena.begin(Act.DIVE)
	check(arena.is_vanished() and arena.reach_target().is_empty(), "out of reach")
	arena._damage_boss(500)
	check_eq(arena.boss_health.points, DemonArena.HEALTH, "nothing gets up there")
	var spot: Vector2 = arena.pillars[0].pos + Vector2(45, 0)
	arena.player_position = spot
	_wait(arena, 0.2)
	check_eq(arena.aim, spot, "the shadow follows")
	while arena.left > DemonArena.DIVE_LOCK:
		arena.step(0.05, Vector2.ZERO, false)
	arena.player_position = spot + Vector2(60, 0)
	_wait(arena, 0.2)
	check_eq(arena.aim, spot, "then holds still")
	_finish_act(arena)
	check_eq(_lost(arena), DemonArena.DIVE_DAMAGE, "came down on the player")
	check_eq(arena.pillars.size(), DemonArena.PILLARS - 1, "and on the pillar")
	check(arena.knock_left > 0.0, "thrown back")
	check_eq(arena.act, Act.CLEAVE, "the cleaver follows")
	arena.free()


func test_the_cleave_only_reaches_its_cone() -> void:
	for dodges: bool in [false, true]:
		var arena := _arena()
		arena.boss_position = DemonArena.FLOOR_AT
		arena.player_position = DemonArena.FLOOR_AT + Vector2(120, 0)
		arena.begin(Act.CLEAVE)
		if dodges:
			arena.player_position = DemonArena.FLOOR_AT + Vector2(-120, 0)
		_finish_act(arena)
		check_eq(_lost(arena), 0 if dodges else DemonArena.CLEAVE_DAMAGE, "dodged: %s" % dodges)
		arena.free()


func test_only_a_pillars_shadow_escapes_the_eruption() -> void:
	for hides: bool in [false, true]:
		var arena := _arena()
		arena.boss_position = DemonArena.FLOOR_AT
		var behind: Vector2 = arena.pillars[0].pos + Vector2(0, -50)
		arena.player_position = behind if hides else DemonArena.FLOOR_AT + Vector2(0, 100)
		arena.begin(Act.ERUPTION)
		_finish_act(arena)
		check_eq(_lost(arena), 0 if hides else DemonArena.ERUPTION_DAMAGE, "hid: %s" % hides)
		check_eq(arena.pillars.size(), DemonArena.PILLARS - int(hides), "the shelter is spent")
		arena.free()


func test_the_eruption_burns_its_own_imps() -> void:
	var arena := _arena()
	arena.boss_position = DemonArena.FLOOR_AT
	arena.summon_imps()
	for imp in arena.imps:
		imp.pos = DemonArena.FLOOR_AT + Vector2(0, 150)
	arena.begin(Act.ERUPTION)
	arena.left = 0.01
	arena.step(0.02, Vector2.ZERO, false)
	check(arena.imps.is_empty(), "burnt")
	check_eq(arena.bonus_relics, DemonArena.IMPS * DemonArena.IMP_RELICS, "and paid for")
	arena.free()


func test_never_more_than_three_imps() -> void:
	var arena := _arena()
	arena.begin(Act.IMPS)
	check_eq(arena.imps.size(), 3, "three")
	arena.summon_imps()
	check_eq(arena.imps.size(), 3, "no more")
	for i in DemonArena.IMP_HITS:
		arena._strike_imp(arena.imps[0])
	check_eq([arena.imps.size(), arena.bonus_relics], [2, DemonArena.IMP_RELICS], "one down")
	arena.summon_imps()
	check_eq(arena.imps.size(), 2, "not until all are dead")
	while not arena.imps.is_empty():
		arena._strike_imp(arena.imps[0])
	arena.summon_imps()
	check_eq(arena.imps.size(), 3, "a new three")
	arena.free()


func test_the_whip_reaches_an_imp() -> void:
	var arena := _arena()
	arena.boss_position = DemonArena.FLOOR_AT + Vector2(250, 0)
	arena.summon_imps()
	arena.imps[0].pos = arena.player_position + Vector2(40, 0)
	check_eq(arena.reach_target().get("kind"), "imp", "in reach")
	arena._attack()
	check_eq(arena.imps[0].hits, DemonArena.IMP_HITS - 1, "lashed")
	arena.free()


func test_the_imps_circle_and_dart_through() -> void:
	var arena := _arena()
	arena.summon_imps()
	Sound.heard.clear()
	_wait(arena, 2.0)
	for imp in arena.imps:
		check(imp.pos.distance_to(arena.player_position) < DemonArena.RING.x + 20.0, "ringed")
	_wait(arena, 6.0)
	check(Sound.heard.has("warn_imp"), "each dart is heard coming")
	check(_lost(arena) >= DemonArena.DART_DAMAGE, "and stings")
	arena.free()


func test_breaking_every_pillar_stops_the_gathering() -> void:
	var arena := _arena()
	arena.player_position = arena.pillars[0].pos + Vector2(0, 45)
	check(arena.reach_target().get("kind", "") != "pillar", "just rock, for now")
	arena.begin(Act.GATHER)
	check_eq(arena.reach_target().get("kind"), "pillar", "now it can be broken")
	while not arena.pillars.is_empty():
		arena._strike_pillar(arena.pillars[0])
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.collapses, 0, "the floor holds")
	check(arena.stagger_left > 0.0, "it reels")
	check(arena.vulnerable_stacks() >= DemonArena.STAGGER_STACKS, "and takes more")
	check_eq(arena.pillars.size(), DemonArena.PILLARS, "new pillars rise")
	arena.free()


func test_one_pillar_left_standing_loses_floor_and_the_fifth_time_all_of_it() -> void:
	var arena := _arena()
	for fall in range(1, DemonArena.FINAL_COLLAPSE):
		arena.begin(Act.GATHER)
		while arena.pillars.size() > 1:
			arena._break_pillar(arena.pillars[0])
		arena.player_position = DemonArena.FLOOR_AT + Vector2(-400, 0)
		arena.left = 0.01
		arena.step(0.02, Vector2.ZERO, false)
		check_eq([arena.collapses, arena.dry()], [fall, DemonArena.DRY[fall]], "smaller")
		var offset := (arena.player_position - DemonArena.FLOOR_AT) \
			/ (DemonArena.FLOOR_RADII * arena.dry())
		check(offset.length() <= 1.001, "still on the rock")
		check(not arena.is_over(), "still fighting")
	arena.begin(Act.GATHER)
	arena.left = 0.01
	arena.step(0.02, Vector2.ZERO, false)
	check(arena.is_over() and arena.player_health.is_dead(), "nothing left to stand on")
	arena.free()


func test_a_gale_arrow_breaks_pillars_while_it_gathers() -> void:
	var skills := SkillTree.new()
	skills.choose_core("gale")
	var arena := _arena(skills)
	arena.begin(Act.GATHER)
	arena.use_power()
	var hits := 0
	for pillar in arena.pillars:
		hits += pillar.hits
	check_eq(hits, DemonArena.PILLARS * DemonArena.PILLAR_HITS - 1, "one blow at a distance")
	arena.free()


func test_pillars_cannot_be_walked_through() -> void:
	var arena := _arena()
	var pillar: Vector2 = arena.pillars[0].pos
	arena.player_position = pillar + Vector2(2, 0)
	arena.step(0.01, Vector2.ZERO, false)
	check(arena.player_position.distance_to(pillar)
		>= DemonArena.PILLAR_RADIUS + DemonArena.PLAYER_RADIUS - 0.5, "put outside")
	arena.free()


func test_at_half_health_it_spreads_its_wings_and_dives() -> void:
	var arena := _arena()
	check(not arena.pattern().has(Act.DIVE), "grounded")
	arena._damage_boss(DemonArena.HEALTH / 2)
	check(arena.is_transforming(), "shown")
	check(arena.pattern().has(Act.DIVE), "airborne")
	check_eq(arena.act, Act.NONE, "starting afresh")
	arena.free()


func test_it_goes_round_its_pattern_on_its_own() -> void:
	var arena := DemonArena.new()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.player_health.max_points = 100000
	arena.player_health.points = 100000
	var seen := {}
	for i in 800:
		arena.step(0.05, Vector2.ZERO, false)
		seen[arena.act] = true
	for act: int in [Act.CHAIN, Act.BLAST, Act.ERUPTION, Act.GATHER]:
		check(seen.has(act), "did %s" % Act.keys()[act])
	check(not arena.imps.is_empty() and arena.collapses >= 1, "imps, and a fallen ring")
	arena.free()
