extends "res://tests/test_case.gd"

const Camp := preload("res://scripts/camp.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const Practice := preload("res://scripts/practice.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")


func _camp() -> Camp:
	var camp := Camp.new()
	tree.root.add_child(camp)
	camp.set_process(false)
	return camp


## Counts how often the camp asks for the shop.
func _shop_requests(camp: Camp) -> Array:
	var requests: Array = []
	camp.shop_requested.connect(func() -> void: requests.append(true))
	return requests


func _press(camp: Camp) -> void:
	camp.step(0.01, Vector2.ZERO, false)
	camp.step(0.01, Vector2.ZERO, true)


func test_one_press_near_him_opens_the_skill_tree() -> void:
	var camp := _camp()
	var requests := _shop_requests(camp)
	camp.player_position = Camp.OLD_MAN + Vector2(40, 0)
	_press(camp)
	check_eq(requests.size(), 1, "opened at once")
	camp.free()


func test_cannot_talk_from_afar_or_with_a_held_key() -> void:
	var camp := _camp()
	var requests := _shop_requests(camp)
	_press(camp)
	camp.player_position = Camp.OLD_MAN + Vector2(40, 0)
	camp.resume()
	camp.step(0.01, Vector2.ZERO, true)
	check_eq(requests.size(), 0, "neither")
	camp.free()


func test_clicking_him_or_his_bubble_opens_the_skill_tree() -> void:
	var camp := _camp()
	var requests := _shop_requests(camp)
	camp.click(Camp.CTA.get_center())
	check_eq(requests.size(), 0, "no bubble from afar")
	camp.click(Camp.OLD_MAN)
	check_eq(requests.size(), 1, "clicked him")
	camp.player_position = Camp.OLD_MAN + Vector2(40, 0)
	camp.click(Camp.CTA.get_center())
	check_eq(requests.size(), 2, "clicked the bubble")
	camp.free()


func test_walking_into_the_doorway_enters_once() -> void:
	var camp := _camp()
	var entries: Array = []
	camp.temple_entered.connect(func() -> void: entries.append(true))
	camp.player_position = Vector2(Camp.DOORWAY.get_center().x, 300)
	check_eq(entries.size(), 0, "outside")
	for i in 20:
		camp.step(0.1, Vector2.UP, false)
	check_eq(entries.size(), 1, "entered")
	camp.free()


func test_attack_button_becomes_talk_near_the_old_man() -> void:
	var camp := _camp()
	camp.step(0.01, Vector2.ZERO, false)
	check_eq(camp.touch.action_label, "ATTACK", "far from him")
	camp.player_position = Camp.OLD_MAN + Vector2(40, 0)
	camp.step(0.01, Vector2.ZERO, false)
	check_eq(camp.touch.action_label, "TALK", "beside him")
	var requests := _shop_requests(camp)
	var tap := InputEventScreenTouch.new()
	tap.position = TouchControls.ATTACK_CENTER
	tap.pressed = true
	camp.touch.handle(tap)
	camp._process(0.01)
	check_eq(requests.size(), 1, "tapped")
	camp.free()


func _beside_dummy(camp: Camp) -> void:
	camp.player_position = Practice.DUMMY_AT + Vector2(-48, 0)


func _swing(camp: Camp, seconds: float) -> void:
	for i in roundi(seconds / 0.05):
		camp.step(0.05, Vector2.ZERO, false, true)


func test_the_dummy_takes_hits_and_shows_them() -> void:
	var camp := _camp()
	camp.step(0.05, Vector2.ZERO, false, true)
	check_eq(camp.practice.damage_dealt, 0, "out of reach")
	_beside_dummy(camp)
	camp.step(0.05, Vector2.ZERO, false, true)
	check_eq(camp.practice.damage_dealt, 6, "one hit")
	check_eq(camp.numbers.size(), 1, "number shown")
	check_eq(camp.numbers[0].amount, 6, "its damage")
	_swing(camp, 120.0)
	check(camp.practice.damage_dealt > 600, "keeps taking them, past any rage")
	check(not camp.practice.is_over(), "never ends")
	camp.free()


func test_the_dummy_uses_the_bought_upgrades() -> void:
	var camp := _camp()
	var skills := SkillTree.new()
	skills.levels = {"blade": 2}
	camp.set_stats(skills.stats())
	_beside_dummy(camp)
	camp.step(0.05, Vector2.ZERO, false, true)
	check_eq(camp.practice.damage_dealt, 26, "with the upgrades")
	camp.free()


func test_powers_can_be_tried_over_and_over() -> void:
	var camp := _camp()
	var skills := SkillTree.new()
	skills.choose_core("spirit")
	camp.set_stats(skills.stats())
	check_eq(camp.touch.power_label, "SPIRIT", "button")
	for i in 5:
		camp.use_power()
		check(not camp.practice.spirit.is_empty(), "summoned")
		_swing(camp, 24.5)
	check(camp.practice.damage_dealt > 0, "the spirit fights it")
	camp.free()


func test_rolling_works_at_camp() -> void:
	var camp := _camp()
	var skills := SkillTree.new()
	skills.levels = {"dash": 1}
	camp.set_stats(skills.stats())
	var start := camp.player_position
	camp.step(0.1, Vector2.LEFT, false, false, true)
	check(start.x - camp.player_position.x > 50, "rolled")
	camp.free()


func test_the_cooldowns_sit_under_the_health_bar() -> void:
	var icons := Practice.ABILITIES_AT
	check(icons.x == 20 and icons.y >= 42 and icons.y < 60, "just below it")


func test_the_dummy_marks_critical_numbers() -> void:
	var camp := _camp()
	_beside_dummy(camp)
	camp.step(0.05, Vector2.ZERO, false, true)
	check(not camp.numbers[0].crit, "plain")
	camp.practice.stats.crit_chance = 1.0
	camp.practice.attack_cooldown = 0.0
	camp.step(0.05, Vector2.ZERO, false, true)
	check(camp.numbers[-1].crit, "critical")
	camp.free()


func test_summons_are_spent_at_camp_as_in_a_fight() -> void:
	var camp := Camp.new()
	var skills := SkillTree.new()
	skills.levels = {"spirit_uses": 1}
	skills.choose_core("spirit")
	camp.stats = skills.stats()
	tree.root.add_child(camp)
	camp.set_process(false)
	camp.player_position = Vector2(500, 400)
	for i in 5:
		camp.use_power()
		camp.step(0.05, Vector2.ZERO, false)
	check_eq(camp.practice.spirits.size(), 2, "two summons, two decoys")
	check_eq(camp.practice.spirit_uses, 0, "both spent")
	camp.free()


func test_the_cave_camp_draws_a_wall_where_the_walking_stops() -> void:
	var art: Image = preload("res://assets/cave_camp.png").get_image()
	# The art is drawn at 3x.
	var lip := int((Camp.BOUNDS.position.y + Camp.PLAYER_RADIUS) / 3.0)
	var above := 0.0
	var below := 0.0
	for x in range(20, 180):
		above += art.get_pixel(x, lip - 12).get_luminance()
		below += art.get_pixel(x, lip + 12).get_luminance()
	check(above < below * 0.85, "darker rock above than the floor below")
