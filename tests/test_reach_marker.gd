extends "res://tests/test_case.gd"

const Arena := preload("res://scripts/arena.gd")
const ForestArena := preload("res://scripts/forest_arena.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")


func _arena(arena: Arena, skills := SkillTree.new()) -> Arena:
	arena.stats = skills.stats()
	tree.root.add_child(arena)
	referee(arena)
	return arena


func test_reach_is_shown_only_within_reach() -> void:
	var arena := _arena(Arena.new())
	arena.player_position = arena.boss_position + Vector2(-200, 0)
	arena.step(0.01, Vector2.ZERO, false)
	check(arena.reach_target().is_empty() and not arena.touch.in_range, "too far")
	arena.player_position = arena.boss_position + Vector2(-70, 0)
	arena.step(0.01, Vector2.ZERO, false)
	check_eq(arena.reach_target().pos, arena.boss_position, "the boss")
	check(arena.touch.in_range, "the button says so too")
	arena.attack_cooldown = 1.0
	check(not arena.reach_target().is_empty(), "still in reach while recharging")
	arena.free()


func test_reach_follows_the_lantern_and_the_wind() -> void:
	var skills := SkillTree.new()
	skills.choose_core("gale")
	var arena := _arena(ForestArena.new(), skills) as ForestArena
	arena.player_position = arena.boss_position + Vector2(-300, 0)
	check(arena.reach_target().is_empty(), "too far")
	arena.use_power()
	check(arena.damage_dealt > 0 and arena.reach_target().is_empty(), "only an arrow gets there")
	arena.cast(ForestArena.ForestBrain.Attack.LANTERN)
	arena.player_position = arena.lantern.pos
	check_eq(arena.reach_target().pos, arena.lantern.pos, "the lantern in the dark")
	arena.free()
