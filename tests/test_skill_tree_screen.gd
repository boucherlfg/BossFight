extends "res://tests/test_case.gd"

const SkillTree := preload("res://scripts/skill_tree.gd")
const SkillTreeScreen := preload("res://scripts/skill_tree_screen.gd")


## Enough bought for the tree to be wider than the screen.
const WIDE := {"vitality": 1, "armor": 1, "revive": 1, "stand_health": 1, "bandage_hits": 1,
	"ward_block": 1, "speed": 1, "dash": 1, "reach": 1, "perfect_damage": 1, "dash_cooldown": 1}


func _screen(levels: Dictionary = WIDE) -> SkillTreeScreen:
	var screen := SkillTreeScreen.new()
	screen.skill_tree = SkillTree.new()
	screen.skill_tree.levels = levels.duplicate()
	screen.skill_tree.choose_core("ember")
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


func test_dragging_pans_and_does_not_buy() -> void:
	var screen := _screen()
	var start := screen.canvas.position.x
	_mouse(screen, Vector2(600, 200), true)
	_move(screen, Vector2(500, 200))
	check_eq(screen.canvas.position.x, start - 100.0, "moved with the finger")
	screen.buttons["blade"].pressed.emit()
	check_eq(screen.skill_tree.level("blade"), 0, "not bought")
	_mouse(screen, Vector2(500, 200), false)
	_mouse(screen, Vector2(100, 100), true)
	_mouse(screen, Vector2(100, 100), false)
	screen.buttons["blade"].pressed.emit()
	check_eq(screen.skill_tree.level("blade"), 1, "a tap buys")
	screen.free()


func test_panning_stops_at_the_edges_of_the_tree() -> void:
	var screen := _screen()
	screen.pan(Vector2(5000, 5000))
	var start := screen.content_rect().position + screen.canvas.position
	check(start.x >= 0 and start.x <= 20 and start.y >= 0 and start.y <= 20, "start")
	screen.pan(Vector2(-5000, -5000))
	var content := screen.content_rect()
	var far := content.end + screen.canvas.position
	check(far.x <= SkillTreeScreen.VIEW.size.x and far.y <= SkillTreeScreen.VIEW.size.y, "end in view")
	check(far.x > SkillTreeScreen.VIEW.size.x - 40, "no further")
	screen.free()


func test_every_skill_can_be_panned_into_view() -> void:
	var everything := {}
	for id: String in SkillTree.SKILLS:
		everything[id] = 1
	var screen := _screen(everything)
	var view := Rect2(Vector2.ZERO, SkillTreeScreen.VIEW.size)
	for id: String in screen.buttons:
		var button: Button = screen.buttons[id]
		screen.pan(Vector2(-5000, -5000))
		screen.pan(view.get_center() - (button.position + button.size / 2) - screen.canvas.position)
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


func test_hidden_columns_leave_no_gap() -> void:
	var screen := _screen({})
	var gap: float = screen.buttons.vitality.position.x - screen.buttons.blade.position.x
	check_eq(gap, SkillTreeScreen.SPACING.x, "roots side by side")
	check(screen.content_rect().size.x < SkillTreeScreen.VIEW.size.x, "all on screen")
	screen.free()
