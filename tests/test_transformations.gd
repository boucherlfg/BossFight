extends "res://tests/test_case.gd"
## A boss changing form shows it, and cannot be hurt while it does.

const Arena := preload("res://scripts/arena.gd")
const GolemArena := preload("res://scripts/golem_arena.gd")
const ForestArena := preload("res://scripts/forest_arena.gd")
const SerpentArena := preload("res://scripts/serpent_arena.gd")
const SerpentHead := preload("res://scripts/serpent_head.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const BossBrain := preload("res://scripts/boss_brain.gd")


func _arena(kind: GDScript, core := "") -> Arena:
	var skills := SkillTree.new()
	if core != "":
		skills.choose_core(core)
	var arena: Arena = kind.new()
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	arena.set_process(false)
	arena.resistance = 0.0
	return arena


func _wait(arena: Arena, seconds: float) -> void:
	for i in ceili(seconds / 0.05):
		arena.step(0.05, Vector2.ZERO, false)


func test_the_guardian_cannot_be_hurt_while_it_turns() -> void:
	var arena := _arena(GolemArena)
	arena.boss_brain.state = BossBrain.State.WINDUP
	arena._damage_boss(arena.boss_health.max_points / 2)
	check(arena.is_transforming(), "changing")
	check_eq(arena.boss_brain.state, BossBrain.State.CHASE, "its blow is dropped")
	var health: int = arena.boss_health.points
	var at := arena.boss_position
	arena._damage_boss(500)
	_wait(arena, 1.0)
	check_eq(arena.boss_health.points, health, "untouched")
	check_eq(arena.boss_position, at, "standing still")
	_wait(arena, 1.1)
	check(not arena.is_transforming(), "done")
	arena._damage_boss(500)
	check_eq(arena.boss_health.points, health - 500, "hurt again")
	check(not arena.is_transforming(), "only the once")
	arena.free()


func test_the_tree_the_ghost_and_its_fury_each_show() -> void:
	var arena := _arena(ForestArena)
	for blow: int in [ForestArena.TREE_HEALTH / 2, ForestArena.TREE_HEALTH,
			ForestArena.GHOST_HEALTH / 2]:
		arena._damage_boss(blow)
		check(arena.is_transforming(), "a change")
		var health: int = arena.boss_health.points
		arena._damage_boss(100)
		check_eq(arena.boss_health.points, health, "untouched")
		_wait(arena, 2.1)
		check(not arena.is_transforming(), "done")
	check(arena.ghost_phase, "the ghost")
	arena.free()


func test_the_serpent_rears_up_when_a_head_is_lost() -> void:
	var arena := _arena(SerpentArena)
	arena._focus(0)
	arena.heads[0].start(SerpentHead.Strike.LUNGE, arena)
	arena._damage_boss(SerpentHead.MAX_HEALTH)
	check(arena.is_transforming(), "changing")
	for i in [1, 2]:
		check(arena.heads[i].is_hittable(), "both others are up")
	arena._focus(1)
	arena._damage_boss(100)
	check_eq(arena.heads[1].health.points, SerpentHead.MAX_HEALTH, "untouched")
	var dry: float = arena.dry
	_wait(arena, 2.1)
	check(not arena.is_transforming() and arena.dry < dry, "done, the tide coming in")
	arena.free()


func test_an_arrow_is_not_wasted_on_a_changing_boss() -> void:
	var arena := _arena(GolemArena, "gale")
	arena._damage_boss(arena.boss_health.max_points / 2)
	arena.use_power()
	check_eq(arena.gale_uses, 5, "kept")
	arena.free()
