extends "res://tests/test_case.gd"

const SkillTree := preload("res://scripts/skill_tree.gd")


func test_buying_costs_essence_and_raises_the_price() -> void:
	var skills := SkillTree.new()
	skills.essence = 350
	check(skills.buy("blade"), "first level")
	check(skills.buy("blade"), "second level")
	check_eq(skills.essence, 50, "paid 100 then 200")
	check(not skills.buy("blade"), "cannot afford the third")
	check_eq(skills.stats().damage, 20, "damage")


func test_child_skills_are_locked_until_parent_is_bought() -> void:
	var skills := SkillTree.new()
	skills.essence = 10000
	check(not skills.buy("dash"), "locked")
	skills.buy("speed")
	check(skills.buy("dash"), "unlocked")
	check(not skills.buy("dash"), "maxed")


func test_reward_turns_damage_into_essence() -> void:
	var skills := SkillTree.new()
	check_eq(skills.reward(200), 200, "one to one")
	skills.levels["greed"] = 2
	check_eq(skills.reward(200), 300, "with greed")
	check_eq(skills.essence, 500, "total")


func test_every_requirement_exists() -> void:
	for id: String in SkillTree.SKILLS:
		var parent: String = SkillTree.SKILLS[id].requires
		check(parent == "" or SkillTree.SKILLS.has(parent), id)
