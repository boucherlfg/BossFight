extends "res://tests/test_case.gd"

const SaveGame := preload("res://scripts/save_game.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")

const PATH := "user://test_save_game.json"


func _write(text: String) -> void:
	FileAccess.open(PATH, FileAccess.WRITE).store_string(text)


func test_round_trip() -> void:
	var skills := SkillTree.new()
	skills.essence = 42
	skills.levels["blade"] = 2
	SaveGame.save_tree(skills, PATH)
	var loaded := SaveGame.load_tree(PATH)
	check_eq(loaded.essence, 42, "essence")
	check_eq(loaded.level("blade"), 2, "level")
	DirAccess.remove_absolute(PATH)


func test_missing_or_damaged_save_starts_fresh() -> void:
	check_eq(SaveGame.load_tree("user://nothing.json").essence, 0, "missing")
	_write("not json")
	check_eq(SaveGame.load_tree(PATH).essence, 0, "damaged")
	_write('{"essence": "a lot", "levels": {"blade": 99, "hack": 1}}')
	var loaded := SaveGame.load_tree(PATH)
	check_eq(loaded.essence, 0, "bad essence")
	check_eq(loaded.level("blade"), SkillTree.SKILLS.blade.max, "clamped")
	check(not loaded.levels.has("hack"), "unknown skill dropped")
	DirAccess.remove_absolute(PATH)
