extends "res://tests/test_case.gd"

const SkillTree := preload("res://scripts/skill_tree.gd")
const SkillTreeScreen := preload("res://scripts/skill_tree_screen.gd")


## Enough bought for the tree to be taller than the screen.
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


func test_dragging_scrolls_and_does_not_buy() -> void:
	var screen := _screen()
	_mouse(screen, Vector2(600, 300), true)
	_move(screen, Vector2(500, 200))
	check_eq(screen.canvas.position, Vector2(0, -100), "moved down the tree, not sideways")
	screen.buttons["blade"].pressed.emit()
	check_eq(screen.skill_tree.level("blade"), 0, "not bought")
	_mouse(screen, Vector2(500, 200), false)
	_mouse(screen, Vector2(100, 100), true)
	_mouse(screen, Vector2(100, 100), false)
	screen.buttons["blade"].pressed.emit()
	check_eq(screen.skill_tree.level("blade"), 1, "a tap buys")
	screen.free()


func test_scrolling_stops_at_the_ends_of_the_tree() -> void:
	var screen := _screen()
	screen.scroll(5000.0)
	check_eq(screen.canvas.position, Vector2.ZERO, "top")
	screen.scroll(-5000.0)
	var bottom := screen.content_rect().end.y + screen.canvas.position.y
	check_eq(bottom, SkillTreeScreen.VIEW.size.y - SkillTreeScreen.MARGIN, "bottom")
	screen.free()


func test_the_whole_tree_fits_the_width_and_scrolls_into_view() -> void:
	var screen := _screen(_everything())
	var view := Rect2(Vector2.ZERO, SkillTreeScreen.VIEW.size)
	for id: String in screen.buttons:
		var button: Button = screen.buttons[id]
		if not button.visible:
			continue
		screen.scroll(5000.0)
		screen.scroll(view.get_center().y - (button.position.y + button.size.y / 2))
		check(view.encloses(Rect2(button.position + screen.canvas.position, button.size)), id)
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


func test_hidden_rows_leave_no_gap() -> void:
	# A new game: no core, so the rows of the powers are closed up too.
	var screen := _screen({}, "")
	var gap: float = screen.buttons.speed.position.y - screen.buttons.vitality.position.y
	check_eq(gap, SkillTreeScreen.SPACING.y, "branches stacked closely")
	var rows := 3 * SkillTreeScreen.SPACING.y + SkillTreeScreen.BUTTON_SIZE.y
	check_eq(screen.content_rect().size.y, rows, "the explorer and three branches, no more")
	screen.free()


func _everything() -> Dictionary:
	var levels := {}
	for id: String in SkillTree.SKILLS:
		levels[id] = 1
	return levels


func test_every_branch_is_connected_to_the_explorer() -> void:
	var screen := _screen(_everything())
	for id: String in screen.buttons:
		if not screen.buttons[id].visible:
			continue
		var parent: String = SkillTree.SKILLS[id].requires
		var above: Button = screen.root_button if parent == "" else screen.buttons[parent]
		var start := screen.link_points(id)[0]
		check(Rect2(above.position, above.size).grow(1).has_point(start), id)
		if parent != "":
			check_eq(screen.buttons[id].position.y - above.position.y, SkillTreeScreen.SPACING.y, id)
	screen.free()


func test_links_never_pass_behind_a_skill() -> void:
	var screen := _screen(_everything())
	var nodes: Array = screen.buttons.values() + [screen.root_button]
	nodes = nodes.filter(func(node: Button) -> bool: return node.visible)
	for id: String in screen.buttons:
		if not screen.buttons[id].visible:
			continue
		var points := screen.link_points(id)
		for i in points.size() - 1:
			var segment := Rect2(points[i], Vector2.ZERO).expand(points[i + 1]).grow(1)
			for node: Button in nodes:
				var inside := Rect2(node.position, node.size).grow(-3)
				check(not inside.intersects(segment), id)
	screen.free()


func test_links_stay_drawn_and_nodes_stay_opaque() -> void:
	var screen := _screen(_everything())
	check(Rect2(Vector2.ZERO, screen.canvas.size).encloses(screen.content_rect()), "canvas covers")
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box: StyleBoxFlat = screen.buttons.blade.get_theme_stylebox(state)
		check_eq(box.bg_color.a, 1.0, state)
	screen.free()


func test_every_powers_subtree_is_tidy() -> void:
	for core: String in SkillTree.CORES:
		var screen := _screen(_everything(), core)
		var nodes: Array = screen.buttons.values().filter(func(b: Button) -> bool: return b.visible)
		for i in nodes.size():
			for j in range(i + 1, nodes.size()):
				check(nodes[i].position != nodes[j].position, "no two in one place")
		for id: String in screen.buttons:
			if not screen.buttons[id].visible:
				continue
			var points := screen.link_points(id)
			for i in points.size() - 1:
				var segment := Rect2(points[i], Vector2.ZERO).expand(points[i + 1]).grow(1)
				for node: Button in nodes:
					check(not Rect2(node.position, node.size).grow(-3).intersects(segment), id)
		screen.free()


func test_the_tree_is_centred() -> void:
	for levels: Dictionary in [{}, WIDE, _everything()]:
		var screen := _screen(levels)
		var content := screen.content_rect()
		var right := SkillTreeScreen.VIEW.size.x - content.end.x
		check(absf(content.position.x - right) <= 1.0, "same margin on both sides")
		check(screen.trunk_x > 0.0, "trunk on screen")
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
