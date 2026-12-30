extends Node2D
## Switches between the camp, the skill tree and fights, and keeps progression saved.

const Sound := preload("res://scripts/sound.gd")
const Arena := preload("res://scripts/arena.gd")
const ForestArena := preload("res://scripts/forest_arena.gd")
const SlimeArena := preload("res://scripts/slime_arena.gd")
const GolemArena := preload("res://scripts/golem_arena.gd")
const DemonArena := preload("res://scripts/demon_arena.gd")
const SerpentArena := preload("res://scripts/serpent_arena.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const Camp := preload("res://scripts/camp.gd")
const SkillTreeScreen := preload("res://scripts/skill_tree_screen.gd")
const DeathScreen := preload("res://scripts/death_screen.gd")
const Menu := preload("res://scripts/menu.gd")
const KeyBindings := preload("res://scripts/key_bindings.gd")
const FullscreenButton := preload("res://scripts/fullscreen_button.gd")

const RESULT_TIME := 1.5

var save_path := "user://save.json"
var skill_tree: SkillTree
var camp: Camp
var arena: Arena
var screen: SkillTreeScreen
var death_screen: DeathScreen
var fullscreen_button: FullscreenButton
var menu: Menu
var sound: Sound
var settings_path := Sound.SETTINGS_PATH
## What the menu froze, with how it was running before.
var _paused := {}
var _returned := false
var _result_time := 0.0


func _ready() -> void:
	skill_tree = SaveGame.load_tree(save_path)
	sound = Sound.new()
	sound.settings_path = settings_path
	add_child(sound)
	# On its own layer, so it stays on top of every screen.
	var overlay := CanvasLayer.new()
	add_child(overlay)
	menu = Menu.new()
	menu.current_tree = func() -> SkillTree: return skill_tree
	menu.can_give_up = func() -> bool: return arena != null and not arena.is_over()
	menu.go_back = func() -> bool:
		if screen == null:
			return false
		close_tree()
		return true
	menu.opened.connect(_pause)
	menu.closed.connect(_resume)
	menu.give_up_requested.connect(func() -> void: arena.give_up())
	menu.reset_requested.connect(reset_progression)
	menu.import_requested.connect(import_progression)
	menu.cheat_requested.connect(cheat)
	overlay.add_child(menu)
	fullscreen_button = FullscreenButton.new()
	overlay.add_child(fullscreen_button)
	show_camp()


func _process(delta: float) -> void:
	sound.set_loops(sound_loops())
	if _result_time > 0.0 and not menu.is_open():
		_result_time -= delta
		if _result_time <= 0.0:
			show_camp()


## What should be heard without end just now: nothing while the menu is open.
func sound_loops() -> Array[String]:
	var list: Array[String] = []
	if menu.is_open():
		return list
	if arena != null:
		list = arena.sound_loops()
	return list


func show_camp() -> void:
	_result_time = 0.0
	_clear()
	camp = Camp.new()
	camp.cave = skill_tree.stage() == 0
	camp.volcano = skill_tree.stage() == 2
	camp.forest = skill_tree.stage() == 3
	camp.drowned = skill_tree.stage() == 4
	camp.has_core = skill_tree.cores() > 0
	camp.returned = _returned
	camp.move_speed = skill_tree.stats().speed
	camp.stats = skill_tree.stats()
	camp.shop_requested.connect(func() -> void:
		Sound.play("old_man")
		show_tree())
	camp.temple_entered.connect(start_fight)
	add_child(camp)


func start_fight() -> void:
	_clear()
	# There is no way back once a guardian has fallen.
	match skill_tree.stage():
		0:
			arena = SlimeArena.new()
		1:
			arena = GolemArena.new()
		2:
			arena = DemonArena.new()
		3:
			arena = ForestArena.new()
		_:
			arena = SerpentArena.new()
	arena.stats = skill_tree.stats()
	arena.boss_died.connect(_end_fight.bind(true))
	arena.player_died.connect(_end_fight.bind(false))
	arena.exited.connect(show_camp)
	add_child(arena)


## The skill tree's shortcut: at camp it opens the tree, and closes it again.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or menu.is_open() \
			or not KeyBindings.matches("skills", event):
		return
	if screen != null:
		close_tree()
	elif camp != null:
		show_tree()


## The same shortcut from a controller.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_unhandled_key_input(event)


## The camp stays as it was behind the tree, frozen and hidden.
func show_tree() -> void:
	camp.visible = false
	camp.process_mode = Node.PROCESS_MODE_DISABLED
	screen = SkillTreeScreen.new()
	screen.skill_tree = skill_tree
	screen.close_requested.connect(close_tree)
	screen.purchased.connect(_save)
	add_child(screen)


func close_tree() -> void:
	screen.queue_free()
	screen = null
	camp.has_core = skill_tree.cores() > 0
	camp.move_speed = skill_tree.stats().speed
	camp.set_stats(skill_tree.stats())
	camp.visible = true
	camp.process_mode = Node.PROCESS_MODE_INHERIT
	camp.resume()


## The one place that decides a fight is over, and what comes of it.
func _end_fight(won: bool) -> void:
	if arena.is_over():
		return
	arena.end_fight(won)
	var damage_dealt := arena.damage_dealt
	var earned := skill_tree.reward(damage_dealt, arena.bonus_relics)
	_returned = true
	if won:
		# No countdown after a core: the player takes it and walks out.
		if arena.floor_number == 0 and not skill_tree.slime_beaten:
			skill_tree.slime_beaten = true
			_returned = false
		elif arena.floor_number == 1 and not skill_tree.guardian_beaten:
			skill_tree.guardian_beaten = true
			_returned = false
		elif arena.floor_number == 2 and not skill_tree.demon_beaten:
			skill_tree.demon_beaten = true
			_returned = false
		elif arena.floor_number == 3 and not skill_tree.mother_beaten:
			skill_tree.mother_beaten = true
			_returned = false
	_save()
	if not won:
		_show_death(damage_dealt, earned)
		return
	_result_time = 0.0 if arena.drops_core else RESULT_TIME


## A death waits for the player; a victory moves on by itself.
func _show_death(damage_dealt: int, earned: int) -> void:
	arena.touch.visible = false
	arena.touch.process_mode = Node.PROCESS_MODE_DISABLED
	death_screen = DeathScreen.new()
	death_screen.damage = damage_dealt
	death_screen.relics = earned
	death_screen.respawn_requested.connect(func() -> void:
		Sound.play("menu_confirm")
		show_camp())
	add_child(death_screen)


## Erases the save and starts again at the first camp.
func reset_progression() -> void:
	DirAccess.remove_absolute(save_path)
	skill_tree = SkillTree.new()
	_returned = false
	show_camp()


## Hands out relics or cores where the player is; a change of stage goes to that
## stage's camp.
func cheat(what: String) -> void:
	match what:
		"relics":
			skill_tree.essence += Menu.CHEAT_RELICS
		"core":
			skill_tree.bonus_cores = mini(skill_tree.bonus_cores + 1, SkillTree.CORES.size())
		"next", "previous":
			var before := skill_tree.stage()
			skill_tree.change_stage(1 if what == "next" else -1)
			if skill_tree.stage() != before:
				_save()
				menu.close()
				_returned = false
				show_camp()
			return
	_save()
	if screen != null:
		screen.refresh()
	elif camp != null:
		camp.has_core = skill_tree.cores() > 0


## Carries on from another save, back at its camp.
func import_progression(tree: SkillTree) -> void:
	skill_tree = tree
	_save()
	_returned = false
	show_camp()


func _pause() -> void:
	for node: Node in [camp, arena, screen, death_screen]:
		if node != null:
			_paused[node] = node.process_mode
			node.process_mode = Node.PROCESS_MODE_DISABLED


func _resume() -> void:
	for node: Node in _paused:
		if is_instance_valid(node):
			node.process_mode = _paused[node]
	_paused.clear()
	# Fingers lifted while the menu was open were not seen.
	for node: Node in [camp, arena]:
		if node != null:
			node.touch.reset()
	# The button that closed the menu is not also an attack, a dash or a greeting.
	if camp != null:
		camp.resume()
		camp.practice.swallow_held()
	if arena != null:
		arena.swallow_held()


func _save() -> void:
	SaveGame.save_tree(skill_tree, save_path)


func _clear() -> void:
	for node: Node in [camp, arena, screen, death_screen]:
		if node != null:
			node.queue_free()
	camp = null
	arena = null
	screen = null
	death_screen = null
