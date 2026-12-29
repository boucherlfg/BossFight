extends Node2D
## Switches between fights and the skill tree, and keeps progression saved.

const Arena := preload("res://scripts/arena.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const SkillTreeScreen := preload("res://scripts/skill_tree_screen.gd")

const RESULT_TIME := 1.5

var save_path := "user://save.json"
var skill_tree: SkillTree
var arena: Arena
var screen: SkillTreeScreen
var _summary := ""
var _result_time := 0.0


func _ready() -> void:
	skill_tree = SaveGame.load_tree(save_path)
	start_fight()


func _process(delta: float) -> void:
	if _result_time > 0.0:
		_result_time -= delta
		if _result_time <= 0.0:
			show_tree()


func start_fight() -> void:
	_clear()
	arena = Arena.new()
	arena.stats = skill_tree.stats()
	arena.finished.connect(_on_fight_finished)
	add_child(arena)


func show_tree() -> void:
	_result_time = 0.0
	_clear()
	screen = SkillTreeScreen.new()
	screen.skill_tree = skill_tree
	screen.summary = _summary
	screen.fight_requested.connect(start_fight)
	screen.purchased.connect(_save)
	add_child(screen)


func _on_fight_finished(damage_dealt: int) -> void:
	var earned := skill_tree.reward(damage_dealt)
	_summary = "You dealt %d damage: +%d essence" % [damage_dealt, earned]
	_save()
	_result_time = RESULT_TIME


func _save() -> void:
	SaveGame.save_tree(skill_tree, save_path)


func _clear() -> void:
	for node: Node in [arena, screen]:
		if node != null:
			node.queue_free()
	arena = null
	screen = null
