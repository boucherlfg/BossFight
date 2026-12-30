extends "res://tests/test_case.gd"

const Menu := preload("res://scripts/menu.gd")
const SerpentArena := preload("res://scripts/serpent_arena.gd")
const SerpentHead := preload("res://scripts/serpent_head.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Game := preload("res://scripts/game.gd")
const Camp := preload("res://scripts/camp.gd")
const Strike := SerpentHead.Strike

const PATH := "user://test_serpent.json"


func _two_powers(first: String = "ember", second: String = "gale") -> SkillTree:
	var skills := SkillTree.new()
	skills.guardian_beaten = true
	skills.choose_core(first)
	skills.mother_beaten = true
	skills.choose_core(second)
	return skills


## A fight where the heads wait, and the player has health to spare.
func _arena() -> SerpentArena:
	var arena := SerpentArena.new()
	arena.stats = _two_powers().stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.resistance = 0.0
	arena.turn_left = 1000.0
	arena.player_health.max_points = 1000
	arena.player_health.points = 1000
	arena.player_position = SerpentArena.FLOOR_AT
	return arena


func _wait(arena: SerpentArena, seconds: float) -> void:
	for i in ceili(seconds / 0.05):
		arena.step(0.05, Vector2.ZERO, false)


func _sever(arena: SerpentArena, index: int) -> void:
	arena._focus(index)
	# Past any change still playing from the head before.
	arena.transform_left = 0.0
	arena._damage_boss(SerpentHead.MAX_HEALTH)


func _inside_floor(arena: SerpentArena, point: Vector2) -> bool:
	return ((point - SerpentArena.FLOOR_AT) / (SerpentArena.FLOOR_RADII * arena.dry)).length() <= 1.001


func test_the_serpent_dies_only_with_its_third_head() -> void:
	var arena := _arena()
	var deaths: Array = []
	arena.boss_died.connect(func() -> void: deaths.append(true))
	check_eq(arena.heads.size(), 3, "three heads")
	for head in arena.heads:
		check_eq(head.health.points, 60000, "60k each")
	_sever(arena, 0)
	_sever(arena, 2)
	check(deaths.is_empty() and not arena.is_over(), "one head left")
	_sever(arena, 1)
	check_eq(deaths.size(), 1, "announced once")
	check(arena.is_over(), "over")
	check_eq(arena.damage_dealt, 180000, "all of it paid")
	arena.free()


func test_each_head_lost_brings_the_tide_in_and_angers_the_rest() -> void:
	var arena := _arena()
	arena.player_position = SerpentArena.FLOOR_AT + Vector2(0, 130)
	check_eq(arena.dry, SerpentArena.DRY[0], "full floor")
	_sever(arena, 0)
	_wait(arena, 1.5)
	check_eq(arena.dry, SerpentArena.DRY[1], "smaller")
	check(_inside_floor(arena, arena.player_position), "shoved onto dry ground")
	check_eq(arena.player_health.points, 1000 - SerpentArena.TIDE_DAMAGE, "bitten once")
	check_eq(arena._strength(100), 130, "harder")
	check(arena._haste() > 1.0, "faster")
	check_eq(arena.boss_effects()[-1].icon, "fury", "shown")
	_sever(arena, 1)
	_wait(arena, 1.5)
	check_eq(arena.dry, SerpentArena.DRY[2], "smaller still")
	check_eq(arena._strength(100), 160, "harder again")
	arena.free()


func test_water_is_solid_for_walking_and_rolling() -> void:
	var arena := _arena()
	for heading: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(1, 1)]:
		arena.player_position = SerpentArena.FLOOR_AT
		for i in 80:
			arena.step(0.05, heading, false, i % 20 == 0)
			if not _inside_floor(arena, arena.player_position):
				check(false, "walked into the water")
		check(arena.player_position != SerpentArena.FLOOR_AT, "but did walk")
	arena.free()


func test_every_head_can_be_reached_from_dry_ground_wherever_it_surfaces() -> void:
	var arena := _arena()
	for dry: float in SerpentArena.DRY:
		arena.dry = dry
		for spot in SerpentArena.SPOTS:
			var at := arena.rim(spot)
			var stand := arena._clamp_to_arena(at, SerpentArena.PLAYER_RADIUS)
			var gap := stand.distance_to(at) - SerpentHead.RADIUS - SerpentArena.PLAYER_RADIUS
			check(gap <= arena.stats.range, "in reach at %d" % spot)
	arena.free()


func test_heads_stay_under_water_until_they_attack() -> void:
	var arena := _arena()
	check(arena.heads.all(func(h: SerpentHead) -> bool: return not h.is_hittable()), "all under")
	check(arena.is_vanished(), "nothing to hit")
	var points := arena.heads[0].health.points
	arena.impact = {"pos": arena.heads[0].pos, "left": 0.01}
	arena.step(0.05, Vector2.ZERO, true)
	check_eq(arena.heads[0].health.points, points, "nor from an impact")
	arena.turn_left = 0.0
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.heads.filter(func(h: SerpentHead) -> bool: return h.is_hittable()).size(), 1,
		"only the attacker is up")
	arena.free()


func test_a_lunge_strikes_comes_home_and_sinks() -> void:
	var arena := _arena()
	var head := arena.heads[0]
	head.start(Strike.LUNGE, arena)
	_wait(arena, SerpentHead.RISE_TIME + SerpentHead.LUNGE_WINDUP + 0.1)
	check_eq(arena.player_health.points, 1000 - SerpentHead.LUNGE_DAMAGE, "bitten")
	check(head.pos.distance_to(SerpentArena.FLOOR_AT) < 1.0, "on its mark")
	_wait(arena, SerpentHead.HOLD_TIME + SerpentHead.RETURN_TIME)
	check(head.pos.distance_to(head.base) < 1.0, "back home, not stuck")
	check(head.is_hittable(), "open for a moment")
	_wait(arena, SerpentHead.LINGER + SerpentHead.SINK_TIME)
	check_eq(head.state, "hidden", "gone under")
	check(arena.free_spot(head) != head.spot, "surfaces elsewhere next")
	arena.free()


func test_a_lunge_across_the_floor_keeps_the_head_facing_its_way() -> void:
	var arena := _arena()
	var head := arena.heads[0]
	arena.player_position = SerpentArena.FLOOR_AT + Vector2(250, 0)
	head.start(Strike.LUNGE, arena)
	for i in 60:
		arena.step(0.05, Vector2.ZERO, false)
		if head.is_hittable():
			check_eq(head.facing, 1.0, "never flips")
			var pose := arena.head_pose(0)
			check(not pose.front, "seen from the side")
	arena.free()


func test_a_tail_slam_covers_its_strip() -> void:
	var arena := _arena()
	var head := arena.heads[0]
	head.start(Strike.TAIL, arena)
	_wait(arena, SerpentHead.RISE_TIME + 0.05)
	check(head.covers(arena.player_position, 14.0), "aimed at the player")
	var aside := (head.to - head.at).normalized().orthogonal() * 70.0
	check(not head.covers(arena.player_position + aside, 14.0), "safe beside it")
	_wait(arena, SerpentHead.TAIL_WINDUP + 0.1)
	check_eq(arena.player_health.points, 1000 - SerpentHead.TAIL_DAMAGE, "crushed")
	arena.free()


func test_a_fallen_tail_stays_and_blocks_the_way() -> void:
	var arena := _arena()
	arena.kills = 2
	var head := arena.heads[0]
	head.attack = Strike.TAIL
	head.state = "linger"
	head.left = SerpentHead.TAIL_STAY / arena._haste()
	head.span = head.left
	head.at = Vector2(560, -100)
	head.to = Vector2(560, 800)
	check(head.left >= 2.0, "a couple of seconds, even at its fastest")
	for i in 30:
		arena.step(0.05, Vector2.RIGHT, false)
	check(absf(arena.player_position.x - (560.0 - SerpentHead.TAIL_SOLID)) < 0.1, "stopped by it")
	arena.stats.dash = true
	for i in 10:
		arena.step(0.05, Vector2.RIGHT, false, i == 0)
	check(arena.player_position.x < 560.0, "no rolling through either")
	_wait(arena, 2.0)
	for i in 20:
		arena.step(0.05, Vector2.RIGHT, false)
	check(arena.player_position.x > 560.0, "gone with its head")
	arena.free()


func test_the_rim_is_no_way_through_a_fallen_tail() -> void:
	var arena := _arena()
	var head := arena.heads[0]
	head.attack = Strike.TAIL
	head.state = "linger"
	var tried := 0
	var crossed := 0
	for slant in range(0, 180, 10):
		var along := Vector2.from_angle(deg_to_rad(slant))
		var normal := along.orthogonal()
		for x in range(120, 860, 40):
			for y in range(230, 480, 40):
				head.at = Vector2(x, y)
				head.to = head.at + along * 100.0
				var start := arena._clamp_to_arena(
					head.at + normal * SerpentHead.TAIL_SOLID, arena.PLAYER_RADIUS)
				if (start - head.at).dot(normal) < 1.0:
					continue
				for heading in range(0, 360, 30):
					arena.player_position = start
					var walk := Vector2.from_angle(deg_to_rad(heading)) * 4.0
					tried += 1
					for i in 60:
						var before := arena.player_position
						arena.player_position = arena._clamp_to_arena(before + walk,
							arena.PLAYER_RADIUS)
						arena._block_by_tails(before)
						if (arena.player_position - head.at).dot(normal) < -0.01:
							crossed += 1
							break
	check(tried > 1000, "walked into walls all over the floor")
	check_eq(crossed, 0, "and never got through one")
	arena.free()


func test_a_wave_spares_only_those_in_its_gap() -> void:
	var arena := _arena()
	var head := arena.heads[0]
	head.start(Strike.WAVE, arena)
	_wait(arena, SerpentHead.RISE_TIME + 0.05)
	arena.player_position = Vector2(480, head.at.y)
	_wait(arena, 4.0)
	check_eq(arena.player_health.points, 1000, "through the gap")
	check(head.state != "active", "gone by")
	head.start(Strike.WAVE, arena)
	_wait(arena, SerpentHead.RISE_TIME + 0.05)
	arena.player_position = Vector2(480, head.at.y + (70.0 if head.at.y <= 354 else -70.0))
	_wait(arena, 4.0)
	check_eq(arena.player_health.points, 1000 - SerpentHead.WAVE_DAMAGE, "caught once")
	check((arena.player_position.x - 480.0) * head.wave_dir > 200.0, "and carried away")
	arena.free()


func test_a_maelstrom_drags_the_player_into_its_jaws() -> void:
	var arena := _arena()
	var head := arena.heads[0]
	head.start(Strike.MAELSTROM, arena)
	_wait(arena, SerpentHead.RISE_TIME + SerpentHead.PULL_WINDUP + 1.0)
	check(arena.player_position.x < 440, "dragged left")
	_wait(arena, 2.5)
	check(arena.player_health.points < 1000, "bitten")
	check(head.state != "active", "lets go")
	arena.free()


func test_the_maelstrom_pulls_hard_but_can_be_outrun() -> void:
	var arena := _arena()
	var head := arena.heads[0]
	head.start(Strike.MAELSTROM, arena)
	_wait(arena, SerpentHead.RISE_TIME + SerpentHead.PULL_WINDUP + 0.05)
	var from := arena.player_position.x
	for i in 20:
		arena.step(0.05, Vector2.RIGHT, false)
	check(arena.player_position.x > from, "still gains ground against it")
	check(arena.player_position.x - from < 60.0, "but only just")
	arena.free()


func test_the_serpent_goes_after_decoys_with_every_attack() -> void:
	var arena := _arena()
	var head := arena.heads[0]
	arena.spirits.append({"pos": Vector2(300, 354), "hp": 9, "tick": 100.0})
	for attempt in 20:
		arena._decoy_next = true
		head.start(Strike.WAVE, arena)
		_wait(arena, SerpentHead.RISE_TIME + 0.05)
		if absf(head.at.y - arena.spirit.pos.y) <= SerpentHead.WAVE_GAP / 2:
			check(false, "a wave left the decoy in its gap")
	check(true, "no gap for the decoy")
	head.calm()
	arena.player_position = Vector2(700, 354)
	head.start(Strike.MAELSTROM, arena)
	_wait(arena, SerpentHead.RISE_TIME + SerpentHead.PULL_WINDUP + SerpentHead.PULL_TIME)
	check(arena.spirit.pos.x < 250.0, "dragged in")
	check(arena.spirit.hp < 9, "and bitten")
	arena.free()


func test_the_heads_take_turns() -> void:
	var arena := _arena()
	arena.turn_left = 0.0
	arena.safe_time = 1000.0
	var order: Array = []
	var before := ["hidden", "hidden", "hidden"]
	var most_starting := 0
	for i in 600:
		arena.step(0.05, Vector2.ZERO, false)
		var starting := 0
		for h in 3:
			if arena.heads[h].state == "windup" and before[h] != "windup":
				order.append(arena.heads[h].attack)
				starting += 1
			before[h] = arena.heads[h].state
		most_starting = maxi(most_starting, starting)
	check_eq(most_starting, 1, "one at a time")
	check(order.size() > 8, "they keep coming")
	check_eq(order.slice(0, 5), [Strike.LUNGE, Strike.TAIL, Strike.WAVE, Strike.MAELSTROM,
		Strike.LUNGE], "the four in turn")
	arena.free()


func test_a_wave_can_cross_a_maelstrom() -> void:
	var arena := _arena()
	arena.heads[0].start(Strike.MAELSTROM, arena)
	arena.heads[1].spot = 0
	arena.next_attack = 2
	arena.next_head = 1
	arena.turn_left = 0.0
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.heads[1].attack, Strike.WAVE, "not held back")
	check(arena.heads[0].is_hittable() and arena.heads[1].is_hittable(), "both at once")
	arena.free()


func test_the_later_bosses_resist_damage_the_serpent_more() -> void:
	var mother := Game.ForestArena.new()
	mother.stats = _two_powers().stats()
	tree.root.add_child(mother)
	var serpent := SerpentArena.new()
	serpent.stats = mother.stats
	tree.root.add_child(serpent)
	mother._damage_boss(1000)
	serpent.heads[0].start(Strike.TAIL, serpent)
	serpent._focus(0)
	serpent._damage_boss(1000)
	check_eq(mother.damage_dealt, 800, "a fifth turned")
	check_eq(serpent.damage_dealt, 650, "over a third turned")
	check_eq(mother.boss_effects()[0].icon, "resist", "shown")
	mother._damage_boss(1)
	check_eq(mother.damage_dealt, 801, "never nothing")
	mother.free()
	serpent.free()
	var camp := Camp.new()
	tree.root.add_child(camp)
	check_eq(camp.practice.resistance, 0.0, "the dummy has no hide")
	camp.free()


func test_two_powers_each_with_its_own_cooldown() -> void:
	var arena := _arena()
	arena.ember_stacks = 1
	arena.stacks = 1
	arena.use_power(0)
	check_eq(arena.cooldowns.get("ember", 0.0), 0.0, "no burst with every head under")
	arena.heads[0].start(Strike.TAIL, arena)
	arena.use_power(0)
	check_eq(arena.cooldowns.ember, 12.0, "burst")
	check_eq(arena.cooldowns.get("gale", 0.0), 0.0, "gust untouched")
	arena.use_power(1)
	check_eq(arena.cooldowns.gale, 20.0, "gust")
	arena.step(0.05, Vector2.ZERO, false)
	check_eq(arena.touch.abilities().slice(-2).map(func(a: Dictionary) -> String: return a.icon),
		["ember", "gale"], "both shown")
	var taps := InputEventScreenTouch.new()
	taps.pressed = true
	taps.position = arena.touch.POWER2_CENTER
	arena.touch.handle(taps)
	check(arena.touch.take_power2(), "a second button")
	arena.free()


func test_the_second_core_waits_for_the_guardian() -> void:
	var skills := SkillTree.new()
	skills.slime_beaten = true
	skills.choose_core("spirit")
	check(not skills.choose_core("ember"), "no second yet")
	skills.guardian_beaten = true
	check_eq(skills.cores(), 1, "another core")
	check(skills.is_available("spirit_uses"), "first kept")
	check(skills.can_buy("ember") and skills.can_buy("gale"), "either of the others")
	check(skills.buy("ember"), "taken")
	check(not skills.can_buy("gale"), "for good")
	skills.essence = 100000
	check(skills.buy("ember_burn") and skills.buy("spirit_uses"), "both branches")
	check_eq(skills.stats().cores, ["spirit", "ember"], "in order")
	SaveGame.save_tree(skills, PATH)
	var loaded := SaveGame.load_tree(PATH)
	check_eq(loaded.chosen(), ["spirit", "ember"], "saved")
	check(loaded.guardian_beaten and loaded.level("ember") == 1, "and owned")
	DirAccess.remove_absolute(PATH)


func test_beating_the_mother_leads_to_the_serpent() -> void:
	DirAccess.remove_absolute(PATH)
	var game := Game.new()
	game.save_path = PATH
	tree.root.add_child(game)
	game.set_process(false)
	game.skill_tree.guardian_beaten = true
	game.skill_tree.demon_beaten = true
	game.skill_tree.choose_core("ember")
	game.start_fight()
	var fight := game.arena
	fight.boss_health.damage(fight.boss_health.points)
	fight.boss_health.damage(fight.boss_health.points)
	check(SaveGame.load_tree(PATH).mother_beaten, "saved at once")
	fight.step(1.0, Vector2.ZERO, false)
	fight.player_position = fight.core_position
	fight.step(1.0, Vector2.ZERO, false)
	fight.player_position = Game.Arena.DOORWAY.get_center()
	fight.step(0.01, Vector2.ZERO, false)
	check(game.camp != null and game.camp.drowned and game.camp.has_core, "on the dock, core in hand")
	game.show_tree()
	game.screen.buttons["gale"].pressed.emit()
	check_eq(game.skill_tree.second_core, "gale", "chosen")
	game.close_tree()
	game.start_fight()
	check(game.arena is SerpentArena, "the serpent")
	game.free()
	DirAccess.remove_absolute(PATH)


func test_the_dock_is_the_only_way_over_the_water() -> void:
	var camp := Camp.new()
	camp.drowned = true
	tree.root.add_child(camp)
	camp.set_process(false)
	var entries: Array = []
	camp.temple_entered.connect(func() -> void: entries.append(true))
	for i in 60:
		camp.step(0.05, Vector2.DOWN, false)
	check(camp.player_position.y <= Camp.DOCK_WALK.end.y, "no swimming")
	var met := false
	for i in 120:
		camp.step(0.05, Vector2.LEFT, false)
		met = met or camp.is_near_old_man()
	check(met, "the old man is at the left end")
	check(camp.player_position.x >= Camp.DOCK_WALK.position.x, "the dock ends")
	for i in 200:
		if camp.player_position.x < 865.0:
			camp.step(0.05, Vector2.RIGHT, false)
	for i in 30:
		camp.step(0.05, Vector2.UP, false)
	check_eq(entries.size(), 1, "the door is on the right")
	camp.free()


func test_the_number_pad_uses_the_powers_too() -> void:
	var keys := load("res://scripts/key_bindings.gd")
	check(keys.KEYS.power.has(KEY_1) and keys.KEYS.power.has(KEY_KP_1), "first")
	check(keys.KEYS.power2.has(KEY_2) and keys.KEYS.power2.has(KEY_KP_2), "second")


func test_the_mother_pays_for_a_third_power() -> void:
	var skills := _two_powers()
	check_eq(skills.cores(), 1, "her core")
	check(skills.choose_core("spirit"), "the last power")
	check_eq([skills.cores(), skills.chosen()], [0, ["ember", "gale", "spirit"]], "all three")
	SaveGame.save_tree(skills, PATH)
	check_eq(SaveGame.load_tree(PATH).third_core, "spirit", "saved")
	var arena := SerpentArena.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	check_eq(arena.touch.power3_label, "SPIRIT", "a third button")
	check_eq(arena.touch.abilities().size(), 4, "whip and three powers")
	arena.use_power(2)
	check_eq(arena.spirits.size(), 1, "cast")
	arena.free()
	var columns := Menu.stat_columns(skills)
	check_eq(columns.size(), 5, "a stats column each")
	skills.change_stage(-1)
	check_eq(skills.third_core, "spirit", "the tyrant's core still pays for it")
	skills.change_stage(-1)
	check_eq([skills.third_core, skills.second_core], ["", "gale"], "back past the tyrant takes it")
	DirAccess.remove_absolute(PATH)
