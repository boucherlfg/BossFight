extends "res://tests/test_case.gd"

const SkillTree := preload("res://scripts/skill_tree.gd")
const SkillTreeScreen := preload("res://scripts/skill_tree_screen.gd")


## Enough bought for the tree to be bigger than the screen.
const WIDE := {"vitality": 1, "armor": 1, "grace": 1, "revive": 1, "stand_health": 1, "bandage_hits": 1,
	"ward_block": 1, "speed": 1, "dash": 1, "reach": 1, "perfect_damage": 1, "dash_cooldown": 1}


func _screen(levels: Dictionary = WIDE, core := "ember") -> SkillTreeScreen:
	var screen := SkillTreeScreen.new()
	screen.skill_tree = SkillTree.new()
	screen.skill_tree.levels = levels.duplicate()
	screen.skill_tree.choose_core(core)
	screen.skill_tree.essence = 1000
	tree.root.add_child(screen)
	return screen


func _mouse(screen: SkillTreeScreen, at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = pressed
	screen._input(event)


func _move(screen: SkillTreeScreen, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	screen._input(event)


func test_dragging_moves_both_ways_and_does_not_buy() -> void:
	var screen := _screen()
	var start: Vector2 = screen.canvas.position
	_mouse(screen, Vector2(600, 300), true)
	_move(screen, Vector2(540, 250))
	check(screen.canvas.position.is_equal_approx(start + Vector2(-60, -50)), "moved in 2d")
	screen.buttons["blade"].pressed.emit()
	check_eq(screen.skill_tree.level("blade"), 0, "not bought")
	_mouse(screen, Vector2(540, 250), false)
	_mouse(screen, Vector2(100, 100), true)
	_mouse(screen, Vector2(100, 100), false)
	screen.buttons["blade"].pressed.emit()
	check_eq(screen.skill_tree.level("blade"), 1, "a tap buys")
	screen.free()


func test_the_tree_cannot_be_lost_off_screen() -> void:
	var screen := _screen()
	for way: Vector2 in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
		screen.pan(way * 100000.0)
		var middle := (SkillTreeScreen.VIEW.size / 2 - screen.canvas.position) / screen.zoom()
		check(screen.content_rect().grow(1).has_point(middle), "still in sight")
	screen.free()


func test_zooming_holds_the_point_under_the_pointer_and_has_limits() -> void:
	var screen := _screen(_everything())
	var root: Vector2 = screen.root_button.position + SkillTreeScreen.BUTTON_SIZE / 2
	var at := screen.screen_point(root)
	var before := screen.zoom()
	screen.zoom_at(at, 1.5)
	check(absf(screen.zoom() - before * 1.5) < 0.001, "closer")
	check(screen.screen_point(root).distance_to(at) < 0.5, "held in place")
	screen.zoom_at(at, 100.0)
	check(is_equal_approx(screen.zoom(), SkillTreeScreen.MAX_ZOOM), "no closer")
	screen.zoom_at(at, 0.001)
	check(is_equal_approx(screen.zoom(), SkillTreeScreen.MIN_ZOOM), "no further")
	screen.free()


func test_the_wheel_and_the_buttons_zoom() -> void:
	var screen := _screen()
	var before := screen.zoom()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.position = Vector2(480, 270)
	wheel.pressed = true
	screen._input(wheel)
	check(screen.zoom() < before, "wheel out")
	screen.zoom_in_button.pressed.emit()
	check(is_equal_approx(screen.zoom(), before), "button in")
	screen.zoom_out_button.pressed.emit()
	check(screen.zoom() < before, "button out")
	screen.free()


func test_a_pinch_zooms_and_does_not_buy() -> void:
	var screen := _screen()
	var before := screen.zoom()
	for finger in 2:
		var touch := InputEventScreenTouch.new()
		touch.index = finger
		touch.position = Vector2(400 + 100 * finger, 270)
		touch.pressed = true
		screen._input(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = Vector2(600, 270)
	screen._input(drag)
	check(is_equal_approx(screen.zoom(), before * 2.0), "apart is closer")
	screen.buttons["blade"].pressed.emit()
	check_eq(screen.skill_tree.level("blade"), 0, "not bought")
	screen.free()


func test_skills_stay_hidden_until_the_one_before_is_bought() -> void:
	var screen := _screen({})
	check(screen.buttons.vitality.visible, "roots show")
	check(not screen.buttons.armor.visible, "child hidden")
	screen.buttons.vitality.pressed.emit()
	check(screen.buttons.armor.visible, "revealed")
	check(screen.buttons.bandage_hits.visible, "every branch of it")
	check(not screen.buttons.revive.visible, "only one step")
	screen.free()


func test_buying_moves_nothing() -> void:
	var screen := _screen({})
	var view: Vector2 = screen.canvas.position
	var speed: Vector2 = screen.buttons.speed.position
	screen.buttons.vitality.pressed.emit()
	check_eq(screen.canvas.position, view, "view")
	check_eq(screen.buttons.speed.position, speed, "nodes")
	screen.free()


func _key(screen: SkillTreeScreen, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	screen._unhandled_key_input(event)


func test_keys_walk_the_tree_and_space_buys() -> void:
	var screen := _screen({}, "")
	check(not screen.cursor.visible, "no frame for a pointer")
	_key(screen, KEY_S)
	check_eq(screen.picked, "vitality", "down from the explorer")
	check(screen.cursor.visible, "framed")
	_key(screen, KEY_SPACE)
	check_eq(screen.skill_tree.level("vitality"), 1, "bought")
	_key(screen, KEY_UP)
	check_eq(screen.picked, "", "arrows too, back up")
	_key(screen, KEY_SPACE)
	check_eq(screen.skill_tree.essence, 1000 - 50, "the explorer is not for sale")
	_mouse(screen, Vector2(100, 100), true)
	check(not screen.cursor.visible, "the pointer takes over")
	screen.free()


func test_every_skill_can_be_reached_with_the_keys_and_stays_in_view() -> void:
	for levels: Dictionary in [{}, WIDE, _everything()]:
		var screen := _screen(levels)
		var seen := {"": true}
		var waiting: Array = [""]
		var view := Rect2(SkillTreeScreen.VIEW)
		while not waiting.is_empty():
			var from: String = waiting.pop_back()
			for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				screen.picked = from
				screen.steer(way)
				screen._process(1.0)
				var button: Button = screen.root_button if screen.picked == "" \
					else screen.buttons[screen.picked]
				check(view.encloses(Rect2(screen.screen_point(button.position),
					button.size * screen.zoom())), "in view: " + screen.picked)
				if not seen.has(screen.picked):
					seen[screen.picked] = true
					waiting.append(screen.picked)
		for id: String in screen.buttons:
			if screen.buttons[id].visible:
				check(seen.has(id), id + " reached")
		screen.free()


func test_the_frame_glides_from_one_skill_to_the_next() -> void:
	var screen := _screen({}, "")
	screen.steer(Vector2.DOWN)
	var from := screen.cursor.position
	check_eq(from, screen.buttons.vitality.position - Vector2(6, 6), "first appears in place")
	screen.steer(Vector2.UP)
	var to := screen.root_button.position - Vector2(6, 6)
	check_eq(screen.cursor.position, from, "not a jump")
	screen._process(0.03)
	var on_the_way := screen.cursor.position
	check(on_the_way != from and on_the_way != to, "on its way")
	check(on_the_way.distance_to(to) < from.distance_to(to), "getting closer")
	screen._process(1.0)
	check_eq(screen.cursor.position, to, "there")
	screen.free()


func test_the_view_glides_to_a_pick_out_of_sight() -> void:
	var screen := _screen(_everything())
	screen.pan(Vector2(100000, 0))
	var start := screen.canvas.position
	screen.picked = ""
	screen.steer(Vector2.RIGHT)
	check_eq(screen.canvas.position, start, "not a jump")
	screen._process(0.03)
	screen._process(2.0)
	var button: Button = screen.root_button if screen.picked == "" else screen.buttons[screen.picked]
	check(Rect2(SkillTreeScreen.VIEW).encloses(Rect2(screen.screen_point(button.position),
		button.size * screen.zoom())), "brought into view")
	screen.free()


func test_steering_puts_direction_before_distance() -> void:
	# Where Sure Footing and Trail Boots lie from Dodge Dash.
	var near_but_above := Vector2(-49, -222)
	var far_but_level := Vector2(-785, -13)
	check(SkillTreeScreen.steer_score(far_but_level, Vector2.LEFT)
		< SkillTreeScreen.steer_score(near_but_above, Vector2.LEFT), "the one in line wins")
	check(SkillTreeScreen.steer_score(Vector2(-100, 0), Vector2.LEFT)
		< SkillTreeScreen.steer_score(Vector2(-300, 0), Vector2.LEFT), "in line, the nearer")
	check_eq(SkillTreeScreen.steer_score(Vector2(100, 0), Vector2.LEFT), INF, "not behind")
	var screen := _screen({"speed": 1}, "")
	screen.picked = "dash"
	screen.steer(Vector2.LEFT)
	check_eq(screen.picked, "speed", "Trail Boots from Dodge Dash")
	screen.free()


func _everything() -> Dictionary:
	var levels := {}
	for id: String in SkillTree.SKILLS:
		levels[id] = 1
	return levels


func test_the_tree_is_a_star_around_the_explorer() -> void:
	var sides := {}
	for at: Vector2 in SkillTreeScreen.layout.values():
		sides[Vector2(signf(at.x), signf(at.y))] = true
	for quarter: Vector2 in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
		check(sides.has(quarter), "skills on every side")
	var screen := _screen({}, "")
	var middle: Vector2 = SkillTreeScreen.VIEW.get_center()
	var root: Vector2 = screen.root_button.position + SkillTreeScreen.BUTTON_SIZE / 2
	check(screen.screen_point(root).distance_to(middle) < 150.0, "opens on the explorer")
	screen.free()


func test_straight_links_join_every_skill_to_its_parent() -> void:
	var screen := _screen(_everything())
	for id: String in SkillTree.SKILLS:
		var parent: String = SkillTree.SKILLS[id].requires
		var above: Button = screen.root_button if parent == "" else screen.buttons[parent]
		var points := screen.link_points(id)
		check_eq(points.size(), 2, "straight")
		check_eq(points[0], above.position + SkillTreeScreen.BUTTON_SIZE / 2, id)
	screen.free()


## Checked over the whole layout, whichever powers are taken.
func test_no_skill_overlaps_and_no_link_crosses() -> void:
	var places := {"": Vector2.ZERO}
	places.merge(SkillTreeScreen.layout)
	var ids: Array = places.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var apart: Vector2 = (places[ids[i]] - places[ids[j]]).abs()
			check(apart.x >= SkillTreeScreen.BUTTON_SIZE.x + 6.0
				or apart.y >= SkillTreeScreen.BUTTON_SIZE.y + 6.0, "%s on %s" % [ids[i], ids[j]])
	for id: String in SkillTree.SKILLS:
		var parent: String = SkillTree.SKILLS[id].requires
		var from: Vector2 = places[parent]
		var to: Vector2 = places[id]
		for other: String in places:
			if other != id and other != parent:
				var box := Rect2(places[other] - SkillTreeScreen.BUTTON_SIZE / 2,
					SkillTreeScreen.BUTTON_SIZE)
				var behind := range(101).any(func(t: int) -> bool:
					return box.has_point(from.lerp(to, t / 100.0)))
				check(not behind, "%s's link behind %s" % [id, other])
		for other: String in SkillTree.SKILLS:
			var above: String = SkillTree.SKILLS[other].requires
			if other == id or above == id or other == parent or above == parent:
				continue
			check(Geometry2D.segment_intersects_segment(from, to, places[above],
				places[other]) == null, "%s crosses %s" % [id, other])


func test_links_stay_drawn_and_nodes_stay_opaque() -> void:
	var screen := _screen(_everything())
	check(Rect2(Vector2.ZERO, screen.canvas.size).encloses(screen.content_rect()), "canvas covers")
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box: StyleBoxFlat = screen.buttons.blade.get_theme_stylebox(state)
		check_eq(box.bg_color.a, 1.0, state)
	screen.free()


func test_relics_and_cores_are_shown_as_icons() -> void:
	var screen := _screen({}, "")
	screen.skill_tree.guardian_beaten = true
	screen.refresh()
	check(screen.labels.ember.text.contains("core_icon.png"), "a power costs a core")
	check(screen.labels.greed.text.contains("relic.png"), "relics")
	for id: String in screen.labels:
		var shown: String = screen.labels[id].get_parsed_text()
		check(not shown.to_lower().contains("relic") and not shown.contains("{"), id)
	screen.free()


func test_a_new_skill_is_placed_without_being_told_where() -> void:
	var skills := SkillTree.SKILLS.duplicate()
	skills["new_skill"] = {"requires": "razor"}
	var places := SkillTreeScreen.TreeLayout.positions(skills)
	check(places.has("new_skill"), "placed")
	for id: String in places:
		if id != "new_skill":
			var apart: Vector2 = (places[id] - places["new_skill"]).abs()
			check(apart.x >= SkillTreeScreen.BUTTON_SIZE.x + 6.0
				or apart.y >= SkillTreeScreen.BUTTON_SIZE.y + 6.0, "clear of " + id)


func test_zoomed_text_is_smoothed_so_a_plus_keeps_its_upright() -> void:
	var screen := _screen({"finisher_damage": 1})
	check_eq(screen.canvas.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR, "smoothed")
	check(screen.skill_tree.description("finisher_damage").begins_with("+20% damage"),
		"the finisher adds damage")
	screen.free()
