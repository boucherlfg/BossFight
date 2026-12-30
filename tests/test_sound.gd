extends "res://tests/test_case.gd"

const Sound := preload("res://scripts/sound.gd")
const Arena := preload("res://scripts/arena.gd")
const GolemArena := preload("res://scripts/golem_arena.gd")
const SlimeArena := preload("res://scripts/slime_arena.gd")
const ForestArena := preload("res://scripts/forest_arena.gd")
const ForestBrain := preload("res://scripts/forest_brain.gd")
const SerpentArena := preload("res://scripts/serpent_arena.gd")
const DemonArena := preload("res://scripts/demon_arena.gd")
const SerpentHead := preload("res://scripts/serpent_head.gd")
const BossBrain := preload("res://scripts/boss_brain.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const Game := preload("res://scripts/game.gd")

const SAVE := "user://test_sound.json"
const SETTINGS := "user://test_sound.cfg"


func _fight(arena: Arena) -> Arena:
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	Sound.heard.clear()
	return arena


func _times(sound: String) -> int:
	return Sound.heard.count(sound)


## Every sound the scripts can ask for, however they name it.
func _asked_for() -> Array:
	var names: Array = Sound.LOOPS.duplicate()
	names.append_array(Arena.WARNINGS.values() + Arena.STRIKES.values())
	names.append_array(ForestArena.CAST_SOUNDS.values() + ForestArena.STRIKE_SOUNDS.values())
	names.append_array(SerpentHead.WARNINGS.values() + SerpentHead.STRIKES.values())
	names.append_array(DemonArena.ACT_WARNINGS.values() + DemonArena.ACT_STRIKES.values())
	for moves: Array in SlimeArena.MOVES:
		for kind: String in moves:
			names.append("warn_" + kind)
	# And every one written out: on a line that plays, or that names steps.
	var quoted := RegEx.create_from_string("\"([a-z]+(?:_[a-z0-9]+)*)\"")
	var named := RegEx.create_from_string("\"((?:step)_[a-z]+)\"")
	var compared := RegEx.create_from_string("== \"[a-z_]+\"")
	for file in DirAccess.get_files_at("res://scripts"):
		if not file.ends_with(".gd"):
			continue
		for line in FileAccess.get_file_as_string("res://scripts/" + file).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			var found := named.search_all(line)
			if "Sound.play" in line:
				found = quoted.search_all(compared.sub(line, "", true))
			for match_ in found:
				names.append(match_.get_string(1))
	return names


func test_every_sound_asked_for_exists() -> void:
	var names := _asked_for()
	check(names.size() > 60, "found them")
	for sound: String in names:
		check(ResourceLoader.exists(Sound.FOLDER + sound + ".wav"), sound)


func test_every_boss_attack_has_a_warning_of_its_own() -> void:
	var names: Array = Arena.WARNINGS.values() + SerpentHead.WARNINGS.values() \
		+ ForestArena.CAST_SOUNDS.values() + ["warn_dash", "warn_flop", "warn_spit",
		"warn_roll", "warn_lunge", "ghost_darkness", "warn_imp"] + DemonArena.ACT_WARNINGS.values()
	var seen := {}
	for sound: String in names:
		var data := Sound.stream(sound).data
		check(not seen.has(data.hex_encode().sha256_text()), "%s sounds like no other" % sound)
		seen[data.hex_encode().sha256_text()] = sound


func test_the_guardian_is_heard_winding_up_each_strike() -> void:
	var arena := _fight(GolemArena.new())
	arena.player_health.max_points = 100000
	arena.player_health.points = 100000
	var warned := 0
	var struck := 0
	for i in 600:
		var before := Sound.heard.size()
		arena.step(0.05, Vector2.ZERO, false)
		for sound: String in Sound.heard.slice(before):
			if sound.begins_with("warn_"):
				warned += 1
				check_eq(sound, Arena.WARNINGS[arena.boss_brain.attack], "its own cue")
				check_eq(arena.boss_brain.state, BossBrain.State.WINDUP, "before it lands")
			elif sound.begins_with("golem_"):
				struck += 1
				check_eq(warned, struck, "each strike was warned of")
	check(struck >= 5, "it went round its pattern")
	arena.free()


func test_each_slime_move_warns() -> void:
	var arena: SlimeArena = _fight(SlimeArena.new())
	for kind: String in ["flop", "spit", "roll", "lunge"]:
		arena.start_attack(arena.slimes[0], kind)
		check_eq(Sound.heard.back(), "warn_" + kind, kind)
	arena.free()


func test_the_mother_warns_of_each_attack() -> void:
	var arena: ForestArena = _fight(ForestArena.new())
	for attack: ForestBrain.Attack in ForestArena.CAST_SOUNDS:
		arena.cast(attack)
		check(ForestArena.CAST_SOUNDS[attack] in Sound.heard, ForestArena.CAST_SOUNDS[attack])
	arena.hazards.clear()
	# Enough to live through the first pass, so that the second comes.
	arena.player_health.max_points = 10000
	arena.player_health.points = 10000
	Sound.heard.clear()
	arena.cast(ForestBrain.Attack.DASH)
	check_eq(_times("warn_dash"), 1, "the first pass")
	for i in 100:
		arena._update_hazards(0.05)
	check_eq(_times("warn_dash"), ForestArena.DASHES, "and each one after")
	Sound.heard.clear()
	arena.cast(ForestBrain.Attack.LANTERN)
	check("ghost_darkness" in Sound.heard, "the lights go out")
	arena.free()


func test_each_serpent_head_warns_as_it_takes_aim() -> void:
	var arena: SerpentArena = _fight(SerpentArena.new())
	for attack: SerpentHead.Strike in SerpentHead.WARNINGS:
		var head := arena.heads[0]
		head.start(attack, arena)
		Sound.heard.clear()
		head._wind_up(arena)
		check_eq(Sound.heard, [SerpentHead.WARNINGS[attack]] as Array[String], "its own cue")
	check("serpent_maelstrom" not in arena.sound_loops(), "not pulling yet")
	arena.heads[0]._land(arena)
	check("serpent_maelstrom" in arena.sound_loops(), "heard while it pulls")
	arena.free()


func test_the_explorer_is_heard() -> void:
	var arena := _fight(GolemArena.new())
	arena.boss_position = arena.player_position + Vector2(60, 0)
	arena._attack()
	check("whip" in Sound.heard, "the whip")
	check("whip_hit" in Sound.heard or "crit" in Sound.heard, "and its landing")
	arena.hurt_player(5)
	check("hurt" in Sound.heard, "hurt")
	arena.player_position = Vector2(200, 400)
	for i in 30:
		arena._move_player(0.05, Vector2.RIGHT, false)
	check(_times("step_stone") >= 2, "footsteps")
	arena.stats.dash = true
	arena._move_player(0.05, Vector2.RIGHT, true)
	check("dash" in Sound.heard, "dash")
	arena.end_fight(false)
	check("death" in Sound.heard, "death")
	arena.free()


func test_a_heartbeat_quickens_until_time_is_up() -> void:
	var arena := _fight(GolemArena.new())
	arena.elapsed = arena.rage_limit - Arena.HEARTBEAT_FROM - 1.0
	arena._beat(0.05)
	check_eq(_times("heartbeat"), 0, "not yet")
	arena.elapsed = arena.rage_limit - Arena.HEARTBEAT_FROM
	for i in 40:
		arena._beat(0.05)
	var slow := _times("heartbeat")
	arena.elapsed = arena.rage_limit - 1.0
	arena._beat_wait = 0.0
	for i in 40:
		arena._beat(0.05)
	check(_times("heartbeat") - slow > slow, "faster near the end")
	check("instant_death" not in arena.sound_loops(), "no alarm yet")
	arena.elapsed = arena.rage_limit
	check("instant_death" in arena.sound_loops(), "the alarm")
	arena.stacks = 2
	check("burn_loop" in arena.sound_loops(), "fire on the boss")
	arena.end_fight(true)
	check(arena.sound_loops().is_empty(), "nothing goes on after")
	arena.free()


func test_loops_start_and_stop_and_the_menu_silences_them() -> void:
	DirAccess.remove_absolute(SAVE)
	var game := Game.new()
	game.save_path = SAVE
	game.settings_path = SETTINGS
	tree.root.add_child(game)
	game.set_process(false)
	game._process(0.05)
	check(game.sound.loops.is_empty(), "no birds, wind or waves at camp")
	game.start_fight()
	game._process(0.05)
	check(game.sound.loops.is_empty(), "nor in a fight")
	game.arena.stacks = 1
	game._process(0.05)
	check_eq(game.sound.loops.keys(), ["burn_loop"], "only what happens in it")
	game.menu.open()
	game._process(0.05)
	check(game.sound.loops.is_empty(), "quiet under the menu")
	game.free()
	DirAccess.remove_absolute(SAVE)


func test_the_menu_sets_the_volume_and_it_is_remembered() -> void:
	DirAccess.remove_absolute(SETTINGS)
	var game := Game.new()
	game.save_path = SAVE
	game.settings_path = SETTINGS
	tree.root.add_child(game)
	game.set_process(false)
	game.menu.open()
	check_eq(game.menu.sound_button.text, "Sound: 100%", "full at first")
	check(game.menu.sound_button in game.menu.page_buttons(), "a controller reaches it")
	game.menu.sound_button.pressed.emit()
	check_eq(game.menu.sound_button.text, "Sound: 75%", "a step down")
	for i in 3:
		game.menu.sound_button.pressed.emit()
	check_eq(game.menu.sound_button.text, "Sound: off", "down to nothing")
	check(AudioServer.is_bus_mute(0), "muted")
	Sound.volume = 1.0
	game.sound.load_volume()
	check_eq(Sound.volume, 0.0, "remembered")
	game.menu.sound_button.pressed.emit()
	check_eq(game.menu.sound_button.text, "Sound: 100%", "and round again")
	check(not AudioServer.is_bus_mute(0), "heard again")
	game.free()
	DirAccess.remove_absolute(SETTINGS)
	DirAccess.remove_absolute(SAVE)


func test_the_skill_tree_says_whether_a_purchase_went_through() -> void:
	DirAccess.remove_absolute(SAVE)
	var game := Game.new()
	game.save_path = SAVE
	game.settings_path = SETTINGS
	tree.root.add_child(game)
	game.set_process(false)
	game.show_tree()
	var id: String = game.screen.buttons.keys()[0]
	Sound.heard.clear()
	game.screen._buy(id)
	check_eq(Sound.heard, ["cant_buy"] as Array[String], "no relics")
	game.skill_tree.essence = 100000
	Sound.heard.clear()
	game.screen._buy(id)
	check_eq(Sound.heard, ["upgrade"] as Array[String], "bought")
	game.free()
	DirAccess.remove_absolute(SAVE)
