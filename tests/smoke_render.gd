extends SceneTree
## Plays real frames so that every drawing routine runs; unit tests never draw.

const Arena := preload("res://scripts/arena.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const Camp := preload("res://scripts/camp.gd")
const SkillTreeScreen := preload("res://scripts/skill_tree_screen.gd")

const FIGHT_FRAMES := 900

var _arena: Arena
var _frame := 0
var _draws := 0
var _camp_draws := 0
var _seen := {}


func _process(_delta: float) -> bool:
	if _arena == null:
		_arena = Arena.new()
		var skills := SkillTree.new()
		for id: String in SkillTree.SKILLS:
			skills.levels[id] = 1
		_arena.stats = skills.stats()
		_arena.stats.damage = 6
		root.add_child(_arena)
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
		for effect in _arena.effects:
			_seen[effect.kind] = true
	elif _frame == FIGHT_FRAMES:
		_arena.give_up()
		var screen := SkillTreeScreen.new()
		screen.skill_tree = SkillTree.new()
		root.add_child(screen)
		var camp := Camp.new()
		root.add_child(camp)
		camp.draw.connect(func() -> void: _camp_draws += 1)
		camp.summary = "summary"
		camp.player_position = Camp.OLD_MAN + Vector2(40, 0)
		camp.talking = true
		camp.touch.visible = true
	elif _frame > FIGHT_FRAMES + 10:
		var passed := _draws > FIGHT_FRAMES / 2 and _camp_draws > 0 \
			and _seen.size() == Arena.EFFECT_TIME.size()
		print("drew %d frames, animations: %s" % [_draws, _seen.keys()])
		quit(0 if passed else 1)
		return true
	return false
