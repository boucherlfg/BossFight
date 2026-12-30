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


func test_an_old_save_keeps_a_skill_that_moved_further_down() -> void:
	_write('{"essence": 0, "levels": {"vitality": 2, "armor": 1, "revive": 1}}')
	var loaded := SaveGame.load_tree(PATH)
	check_eq(loaded.level("revive"), 1, "idol kept")
	check_eq([loaded.level("grace"), loaded.level("bandage_hits")], [1, 1], "its path comes free")
	check_eq(loaded.level("vitality"), 2, "nothing lost")
	DirAccess.remove_absolute(PATH)


func test_the_removed_quick_calling_is_refunded() -> void:
	_write('{"essence": 10, "core": "spirit", "levels": {"spirit_quick": 2}}')
	var loaded := SaveGame.load_tree(PATH)
	check_eq(loaded.essence, 2110, "700 and 1400 back")
	check(not loaded.levels.has("spirit_quick"), "gone")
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
