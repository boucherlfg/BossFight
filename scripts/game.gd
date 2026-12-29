extends Node2D
## Switches between the camp, the skill tree and fights, and keeps progression saved.

const Arena := preload("res://scripts/arena.gd")
const ForestArena := preload("res://scripts/forest_arena.gd")
const CoreScreen := preload("res://scripts/core_screen.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const Camp := preload("res://scripts/camp.gd")
const SkillTreeScreen := preload("res://scripts/skill_tree_screen.gd")
const FullscreenButton := preload("res://scripts/fullscreen_button.gd")

const RESULT_TIME := 1.5

var save_path := "user://save.json"
var skill_tree: SkillTree
var camp: Camp
var arena: Arena
var screen: SkillTreeScreen
var core_screen: CoreScreen
var fullscreen_button: FullscreenButton
var _summary := ""
var _result_time := 0.0
## Set when the guardian has just fallen.
var _door_opening := false


func _ready() -> void:
	skill_tree = SaveGame.load_tree(save_path)
	# On its own layer, so it stays on top of every screen.
	var overlay := CanvasLayer.new()
	add_child(overlay)
	fullscreen_button = FullscreenButton.new()
	overlay.add_child(fullscreen_button)
	show_camp()


func _process(delta: float) -> void:
	if _result_time > 0.0:
		_result_time -= delta
		if _result_time <= 0.0:
			if _door_opening:
				_show_core()
			else:
				show_camp()


func show_camp() -> void:
	_result_time = 0.0
	_clear()
	camp = Camp.new()
	camp.forest = skill_tree.guardian_beaten
	camp.has_core = skill_tree.cores() > 0
	camp.summary = _summary
	camp.relics = skill_tree.essence
	camp.move_speed = skill_tree.stats().speed
	camp.shop_requested.connect(show_tree)
	camp.temple_entered.connect(start_fight)
	add_child(camp)


func start_fight() -> void:
	_clear()
	# There is no way back to the temple once the guardian has fallen.
	arena = ForestArena.new() if skill_tree.guardian_beaten else Arena.new()
	arena.stats = skill_tree.stats()
	arena.finished.connect(_on_fight_finished)
	add_child(arena)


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
	camp.relics = skill_tree.essence
	camp.has_core = skill_tree.cores() > 0
	camp.move_speed = skill_tree.stats().speed
	camp.visible = true
	camp.process_mode = Node.PROCESS_MODE_INHERIT
	camp.resume()


func _on_fight_finished(damage_dealt: int) -> void:
	var earned := skill_tree.reward(damage_dealt, arena.bonus_relics)
	_summary = "You dealt %d damage: +%d relics" % [damage_dealt, earned]
	if arena.boss_health.is_dead():
		if not skill_tree.guardian_beaten:
			skill_tree.guardian_beaten = true
			_door_opening = true
			_summary = ""
		else:
			_summary = "The Hollow Mother is at rest. +%d relics" % earned
	_save()
	_result_time = RESULT_TIME


func _show_core() -> void:
	_door_opening = false
	_clear()
	core_screen = CoreScreen.new()
	core_screen.entered.connect(show_camp)
	add_child(core_screen)


func _save() -> void:
	SaveGame.save_tree(skill_tree, save_path)


func _clear() -> void:
	for node: Node in [camp, arena, screen, core_screen]:
		if node != null:
			node.queue_free()
	camp = null
	arena = null
	screen = null
	core_screen = null
