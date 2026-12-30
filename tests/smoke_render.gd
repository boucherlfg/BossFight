extends SceneTree
## Plays real frames so that every drawing routine runs; unit tests never draw.

const Arena := preload("res://scripts/arena.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const SlimeArena := preload("res://scripts/slime_arena.gd")
const Camp := preload("res://scripts/camp.gd")
const ForestArena := preload("res://scripts/forest_arena.gd")
const ForestBrain := preload("res://scripts/forest_brain.gd")
const SkillTreeScreen := preload("res://scripts/skill_tree_screen.gd")
const SerpentArena := preload("res://scripts/serpent_arena.gd")
const DemonArena := preload("res://scripts/demon_arena.gd")

const SLIME_FRAMES := 280
const SERPENT_FRAMES := 900
const DEMON_FRAMES := 900

const FIGHT_FRAMES := 900
## Frames for each core's fight against the second boss.
const FOREST_FRAMES := 400

var _arena: Arena
var _frame := 0
var _draws := 0
var _camp_draws := 0
var _victory: Arena
var _victory_draws := 0
var _forest: ForestArena
var _forest_draws := 0
var _seen := {}
var _slime: SlimeArena
var _slime_frame := 0
var _slime_draws := 0
var _serpent: SerpentArena
var _serpent_frame := 0
var _serpent_draws := 0
var _demon: DemonArena
var _demon_frame := 0
var _demon_draws := 0


func _process(_delta: float) -> bool:
	if _arena == null:
		_arena = Arena.new()
		var skills := SkillTree.new()
		for id: String in SkillTree.SKILLS:
			skills.levels[id] = 1
		_arena.stats = skills.stats()
		_arena.stats.damage = 6
		# Every effect has to show up.
		_arena.stats.crit_chance = 1.0
		root.add_child(_arena)
		_referee(_arena)
		_arena.set_process(false)
		_arena.draw.connect(func() -> void: _draws += 1)
		_arena.touch.visible = true
		_arena.touch.dash_unlocked = true

	_frame += 1
	if _frame < FIGHT_FRAMES:
		_arena.safe_time = 0.0
		_arena.player_health.points = _arena.player_health.max_points
		_arena.player_position = _arena.boss_position + Vector2(-60, 0)
		# Rolls now and then, next to the boss.
		var rolling := _frame % 90 < 10
		_arena.step(1.0 / 30.0, Vector2.RIGHT if rolling else Vector2.ZERO, true, rolling)
		if _frame == FIGHT_FRAMES / 2:
			_arena.boss_health.damage(_arena.boss_health.points - 1000)
			# The rest of the fight runs out the rage.
			_arena.elapsed = _arena.rage_limit - 11.0
		for effect in _arena.effects:
			_seen[effect.kind] = true
	elif _frame == FIGHT_FRAMES:
		_arena.give_up()
		# Long enough to be lying down.
		_arena.step(1.0, Vector2.ZERO, false)
		var screen := SkillTreeScreen.new()
		screen.skill_tree = SkillTree.new()
		root.add_child(screen)
		var camp := Camp.new()
		root.add_child(camp)
		camp.draw.connect(func() -> void: _camp_draws += 1)
		camp.returned = true
		camp.player_position = Camp.OLD_MAN + Vector2(40, 0)
		# A second camp, mid swing at the dummy.
		var yard := Camp.new()
		var fighter := SkillTree.new()
		fighter.choose_core("ember")
		yard.stats = fighter.stats()
		root.add_child(yard)
		yard.player_position = Vector2(712, 400)
		yard.step(0.01, Vector2.ZERO, false, true)
		camp.touch.visible = true
	elif _frame > FIGHT_FRAMES + 10 and _frame < FIGHT_FRAMES + 10 + FOREST_FRAMES * 3:
		_play_forest(_frame - FIGHT_FRAMES - 11)
	elif _frame == FIGHT_FRAMES + 10 + FOREST_FRAMES * 3:
		# The guardian falls: its core on the floor, then the open door.
		_victory = Arena.new()
		root.add_child(_victory)
		_referee(_victory)
		_victory.set_process(false)
		_victory.draw.connect(func() -> void: _victory_draws += 1)
		_victory.boss_health.damage(Arena.BOSS_HEALTH)
		_victory.step(0.01, Vector2.ZERO, false)
		var camp := Camp.new()
		camp.forest = true
		root.add_child(camp)
	elif _frame == FIGHT_FRAMES + 15 + FOREST_FRAMES * 3:
		_victory.core_taken = true
		_victory.queue_redraw()
	elif _frame > FIGHT_FRAMES + 20 + FOREST_FRAMES * 3 and _serpent_frame < SERPENT_FRAMES:
		_play_serpent(_serpent_frame)
		_serpent_frame += 1
	elif _serpent_frame >= SERPENT_FRAMES and _slime_frame < SLIME_FRAMES:
		_play_slime(_slime_frame)
		_slime_frame += 1
	elif _slime_frame >= SLIME_FRAMES and _demon_frame < DEMON_FRAMES:
		_play_demon(_demon_frame)
		_demon_frame += 1
	elif _demon_frame >= DEMON_FRAMES:
		var passed := _draws > FIGHT_FRAMES / 2 and _camp_draws > 0 and _forest_draws > 0 and _victory_draws > 1 \
			and _serpent_draws > 0 and _slime_draws > 0 and _demon_draws > 0 \
			and _seen.size() == Arena.EFFECT_TIME.size()
		print("drew %d frames, animations: %s" % [_draws, _seen.keys()])
		quit(0 if passed else 1)
		return true
	return false


## Every attack and both phases, once with each core.
func _play_forest(frame: int) -> void:
	var local := frame % FOREST_FRAMES
	if local == 0:
		if _forest != null:
			_forest.queue_free()
		var skills := SkillTree.new()
		for id: String in SkillTree.SKILLS:
			skills.levels[id] = 1
		skills.choose_core(SkillTree.CORES[frame / FOREST_FRAMES])
		_forest = ForestArena.new()
		_forest.stats = skills.stats()
		root.add_child(_forest)
		_referee(_forest)
		_forest.set_process(false)
		_forest.draw.connect(func() -> void: _forest_draws += 1)
		_forest.touch.visible = true
	if local == FOREST_FRAMES / 2:
		# The tree falls, and the ghost rises.
		_forest.boss_health.damage(_forest.boss_health.points)
	if local % 60 == 30:
		var attacks: Array = ForestBrain.GHOST_PATTERN if _forest.ghost_phase \
			else ForestBrain.TREE_PATTERN
		_forest.cast(attacks[(local / 60) % attacks.size()])
	_forest.player_health.points = _forest.player_health.max_points
	_forest.player_position = _forest.boss_position + Vector2(-60, 0)
	_forest.use_power()
	for effect in _forest.effects:
		_seen[effect.kind] = true
	var rolling := local % 90 < 10
	_forest.step(1.0 / 30.0, Vector2.RIGHT if rolling else Vector2.ZERO, true, rolling)


## The third boss with two powers, losing its heads one by one, and its dock.
func _play_serpent(frame: int) -> void:
	if frame == 0:
		var skills := SkillTree.new()
		for id: String in SkillTree.SKILLS:
			skills.levels[id] = 1
		skills.guardian_beaten = true
		skills.choose_core("spirit")
		skills.mother_beaten = true
		skills.choose_core("gale")
		_serpent = SerpentArena.new()
		_serpent.stats = skills.stats()
		root.add_child(_serpent)
		_referee(_serpent)
		_serpent.set_process(false)
		_serpent.draw.connect(func() -> void: _serpent_draws += 1)
		_serpent.touch.visible = true
		var camp := Camp.new()
		camp.drowned = true
		camp.stats = skills.stats()
		root.add_child(camp)
		camp.player_position = Camp.DOCK_OLD_MAN + Vector2(40, 0)
		var screen := SkillTreeScreen.new()
		screen.skill_tree = skills
		root.add_child(screen)
	if frame % 300 == 299:
		for head in _serpent.heads:
			if head.state != "dead":
				head.health.damage(head.health.points)
				break
	_serpent.elapsed = 0.0
	_serpent.player_health.points = _serpent.player_health.max_points
	_serpent.use_power(0)
	_serpent.use_power(1)
	_serpent.step(1.0 / 30.0, Vector2.RIGHT, frame % 20 == 0, frame % 90 == 0)


## Every act of the tyrant in both forms, its imps, a falling floor and its camp.
func _play_demon(frame: int) -> void:
	if frame == 0:
		_demon = DemonArena.new()
		root.add_child(_demon)
		_referee(_demon)
		_demon.set_process(false)
		_demon.draw.connect(func() -> void: _demon_draws += 1)
		var camp := Camp.new()
		camp.volcano = true
		root.add_child(camp)
	# Beaten near the end, so that its core and door are drawn too.
	if frame == DEMON_FRAMES - 40:
		_demon.boss_health.damage(_demon.boss_health.points)
	if frame == DEMON_FRAMES - 20:
		_demon.core_taken = true
	if frame == DEMON_FRAMES / 2:
		_demon.boss_health.damage(_demon.boss_health.points / 2 + 1)
		_demon.begin_transformation()
	if frame % 95 == 0 and not _demon.is_transforming() and not _demon.is_over():
		var acts := [DemonArena.Act.IMPS, DemonArena.Act.CHAIN, DemonArena.Act.DIVE,
			DemonArena.Act.ERUPTION, DemonArena.Act.GATHER]
		_demon.collapses = frame / 250
		_demon.begin(acts[(frame / 95) % acts.size()])
	_demon.elapsed = 0.0
	_demon.player_health.points = _demon.player_health.max_points
	_demon.step(1.0 / 30.0, Vector2.ZERO, frame % 15 == 0)


func _referee(arena: Arena) -> void:
	arena.boss_died.connect(arena.end_fight.bind(true))
	arena.player_died.connect(arena.end_fight.bind(false))


## Every attack of every size, the splits and the way out.
func _play_slime(frame: int) -> void:
	if _slime == null:
		_slime = SlimeArena.new()
		root.add_child(_slime)
		_referee(_slime)
		_slime.set_process(false)
		_slime.draw.connect(func() -> void: _slime_draws += 1)
		var camp := Camp.new()
		camp.cave = true
		root.add_child(camp)
	_slime.safe_time = 1.0
	_slime.player_position = Vector2(300, 290)
	# Now and then in a puddle, for the slime that clings.
	if frame % 40 == 0:
		_slime.puddles.append({"kind": "ooze", "pos": Vector2(300, 290), "radius": 30.0, "left": 0.5})
	# A generation dies every so often, and the last of them near the end.
	if frame % 60 == 59 and not _slime.is_over():
		for slime: Dictionary in _slime.slimes.duplicate():
			_slime.slimes[0].health.damage(100000)
	if frame == 250:
		while not _slime.is_over():
			_slime.slimes[0].health.damage(100000)
	if not _slime.is_over():
		for i in _slime.slimes.size():
			var slime: Dictionary = _slime.slimes[i]
			if i < 3 and slime.attack.is_empty():
				var moves: Array = SlimeArena.MOVES[slime.size]
				_slime.start_attack(slime, moves[(frame / 20) % moves.size()])
	_slime.step(1.0 / 30.0, Vector2.ZERO, true)
