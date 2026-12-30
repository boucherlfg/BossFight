extends "res://tests/test_case.gd"

const SkillTree := preload("res://scripts/skill_tree.gd")


func test_buying_costs_essence_and_raises_the_price() -> void:
	var skills := SkillTree.new()
	skills.essence = 175
	check(skills.buy("blade"), "first level")
	check(skills.buy("blade"), "second level")
	check_eq(skills.essence, 25, "paid 50 then 100")
	check(not skills.buy("blade"), "cannot afford the third")
	check_eq(skills.stats().damage, 26, "damage")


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
	check_eq(skills.reward(200, 40), 240, "with what was collected on the way")
	check_eq(skills.essence, 440, "total")


func test_every_requirement_exists() -> void:
	for id: String in SkillTree.SKILLS:
		var parent: String = SkillTree.SKILLS[id].requires
		check(parent == "" or SkillTree.SKILLS.has(parent), id)


func test_late_offense_nodes_add_damage_and_speed() -> void:
	var skills := SkillTree.new()
	skills.essence = 100000
	skills.levels = {"blade": 3, "haste": 3}
	check(not skills.buy("razor"), "needs greed")
	check(skills.buy("greed"), "greed")
	check(not skills.buy("frenzy"), "needs razor")
	for i in 3:
		check(skills.buy("razor"), "razor")
	for i in 3:
		check(skills.buy("frenzy"), "frenzy")
	check_eq(skills.stats().damage, 72, "damage")
	check(is_equal_approx(skills.stats().cooldown, 0.32 * pow(0.85, 3)), "cooldown")


func test_every_step_down_the_tree_costs_more() -> void:
	var skills := SkillTree.new()
	for id: String in SkillTree.SKILLS:
		var parent: String = SkillTree.SKILLS[id].requires
		if parent != "":
			check(skills.cost(id) > skills.cost(parent), id)
	check_eq(skills.cost("blade"), 50, "first step")
	check_eq(skills.cost("frenzy"), 7000, "fifth step")


func test_long_tracks_have_more_levels_and_get_steep() -> void:
	var skills := SkillTree.new()
	var prices: Array = []
	skills.essence = 100000
	while not skills.is_maxed("blade"):
		prices.append(skills.cost("blade"))
		skills.buy("blade")
	check_eq(prices, [50, 100, 200, 400, 800, 1600, 3200, 6400], "price of each level")
	check_eq(skills.stats().damage, 86, "damage")


func test_which_tracks_are_long() -> void:
	var expected := {"blade": 8, "vitality": 8, "combo_max": 6, "crit_power": 6,
		"combo_power": 5, "appraiser": 5, "crit_relics": 5, "combo_relics": 5,
		"haste": 3, "frenzy": 3, "armor": 3}
	for id: String in expected:
		check_eq(SkillTree.SKILLS[id].max, expected[id], id)


func test_the_two_relic_bonuses_sit_on_different_layers() -> void:
	var skills := SkillTree.new()
	check(skills.depth("appraiser") > skills.depth("greed"), "appraiser is further down")
	check_eq(skills.cost("greed"), 700, "treasure hunter")
	check_eq(skills.cost("appraiser"), 7000, "appraiser")


func test_last_stand_says_what_it_does() -> void:
	var skills := SkillTree.new()
	check_eq(skills.description("stand_health"),
		"Under 10% health:\n+25% damage, -10% taken", "before buying")
	skills.levels = {"stand_health": 2, "stand_damage": 1, "stand_resist": 1}
	check_eq(skills.description("stand_health"),
		"Under 20% health (next 30%):\n+50% damage, -25% taken", "with upgrades")
	skills.levels.stand_health = 5
	check(skills.description("stand_health").begins_with("Under 50% health:"), "maxed")
	check_eq(skills.description("blade"), "+10 damage", "others are unchanged")


func test_perfect_roll_says_what_it_does() -> void:
	var skills := SkillTree.new()
	check_eq(skills.description("perfect_damage"),
		"Late dodge: 60 blast,\ndash refunded", "before buying")
	skills.levels = {"perfect_damage": 3}
	check(skills.description("perfect_damage").contains("180 blast"), "upgraded")


func test_bandage_says_what_it_does() -> void:
	var skills := SkillTree.new()
	check_eq(skills.description("bandage_hits"),
		"Heal 3 health\nevery 12 whip hits", "before buying")
	skills.levels = {"bandage_hits": 2, "bandage_heal": 1}
	check_eq(skills.description("bandage_hits"),
		"Heal 6 health\nevery 10 whip hits (next 8)", "with upgrades")
	skills.levels.bandage_hits = 3
	check_eq(skills.description("bandage_hits"), "Heal 6 health\nevery 8 whip hits", "maxed")


func test_the_dash_is_never_called_a_roll() -> void:
	var skills := SkillTree.new()
	for id: String in SkillTree.SKILLS:
		var shown: String = SkillTree.SKILLS[id].name + " " + skills.description(id)
		check(not shown.to_lower().contains("roll"), id)


func test_damage_upgrades_all_grow_from_the_whip() -> void:
	for id: String in ["razor", "heavy", "momentum", "knots", "gilded", "grudge", "weak_damage"]:
		var at := id
		while SkillTree.SKILLS[at].requires != "":
			at = SkillTree.SKILLS[at].requires
		check_eq(at, "blade", id)


func test_a_skill_bought_before_it_moved_stays_in_sight() -> void:
	var skills := SkillTree.new()
	skills.levels = {"momentum": 2}
	check(skills.is_unlocked("momentum"), "still shown")


func test_the_end_of_the_timer_is_called_instant_death() -> void:
	var skills := SkillTree.new()
	for id: String in ["hourglass", "sandglass"]:
		var text := skills.description(id)
		check(text.contains("instant death") and not text.contains("rage"), id)


func test_sacred_ward_says_its_chance_and_share() -> void:
	var skills := SkillTree.new()
	check_eq(skills.description("ward_block"), "5% chance to block\n50% damage", "before buying")
	skills.levels = {"ward_block": 3, "ward_chance": 3}
	check_eq(skills.description("ward_block"), "20% chance to block\n100% damage", "upgraded")
	check(is_equal_approx(skills.stats().ward_chance, 0.2), "and does it")


func test_the_edited_numbers_are_in_effect() -> void:
	var skills := SkillTree.new()
	skills.levels = {"gale_stun": 3, "spirit_siphon": 3, "spirit_kinship": 2}
	check(is_equal_approx(skills.stats().stun_time, 1.7), "0.3 s a level")
	check(is_equal_approx(skills.stats().siphon, 0.3), "10% a level")
	check(is_equal_approx(skills.stats().kinship, 0.1), "5% a level")
