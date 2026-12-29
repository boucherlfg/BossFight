extends "res://tests/test_case.gd"

const Camp := preload("res://scripts/camp.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")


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


func test_talk_button_appears_near_the_old_man_and_works() -> void:
	var camp := _camp()
	camp.step(0.01, Vector2.ZERO, false)
	check(not camp.touch.action_shown, "hidden when far")
	camp.player_position = Camp.OLD_MAN + Vector2(40, 0)
	camp.step(0.01, Vector2.ZERO, false)
	var requests := _shop_requests(camp)
	var tap := InputEventScreenTouch.new()
	tap.position = TouchControls.ATTACK_CENTER
	tap.pressed = true
	camp.touch.handle(tap)
	camp._process(0.01)
	check_eq(requests.size(), 1, "tapped")
	camp.free()
