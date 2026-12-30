extends RefCounted
## Stores progression as JSON. On the web, user:// persists in the browser.

const SkillTree := preload("res://scripts/skill_tree.gd")

## What an exported save code starts with.
const CODE_PREFIX := "BF1:"


static func save_tree(tree: SkillTree, path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Cannot write save: %s" % path)
		return
	file.store_string(_to_json(tree))


static func _to_json(tree: SkillTree) -> String:
	return JSON.stringify({"essence": tree.essence, "levels": tree.levels,
		"slime_beaten": tree.slime_beaten, "guardian_beaten": tree.guardian_beaten,
		"core": tree.core,
		"demon_beaten": tree.demon_beaten,
		"mother_beaten": tree.mother_beaten, "second_core": tree.second_core,
		"third_core": tree.third_core, "bonus_cores": tree.bonus_cores})


## The whole save as one line of text, to carry to another device.
static func export_code(tree: SkillTree) -> String:
	return CODE_PREFIX + Marshalls.utf8_to_base64(_to_json(tree))


## The tree a save code holds, or null when it is not one.
static func import_code(code: String) -> SkillTree:
	# Codes pasted from a chat or a note may have picked up spaces and breaks.
	var text := code.replace(" ", "").replace("\n", "").replace("\r", "").replace("\t", "")
	if not text.begins_with(CODE_PREFIX):
		return null
	var body := text.substr(CODE_PREFIX.length())
	var shape := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	if body.length() % 4 != 0 or shape.search(body) == null:
		return null
	var json := JSON.new()
	if json.parse(Marshalls.base64_to_utf8(body)) != OK or not json.data is Dictionary \
			or not json.data.get("essence") is float:
		return null
	return _from_data(json.data)


## A missing or damaged save gives a fresh tree.
static func load_tree(path: String) -> SkillTree:
	if not FileAccess.file_exists(path):
		return SkillTree.new()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return SkillTree.new()
	return _from_data(json.data)


static func _from_data(data: Dictionary) -> SkillTree:
	var tree := SkillTree.new()
	var essence: Variant = data.get("essence")
	if essence is float:
		tree.essence = maxi(int(essence), 0)
	var beaten: Variant = data.get("guardian_beaten")
	tree.guardian_beaten = beaten is bool and beaten
	# Saves from before the king stay where they had got to.
	var slime: Variant = data.get("slime_beaten")
	tree.slime_beaten = (slime is bool and slime) or tree.guardian_beaten
	var core: Variant = data.get("core")
	var mother: Variant = data.get("mother_beaten")
	tree.mother_beaten = mother is bool and mother
	var bonus: Variant = data.get("bonus_cores")
	if bonus is float:
		tree.bonus_cores = clampi(int(bonus), 0, SkillTree.CORES.size())
	var chosen: bool = core is String and SkillTree.CORES.has(core)
	if chosen:
		tree.core = core
		tree.slime_beaten = tree.slime_beaten or tree.bonus_cores == 0
	var second: Variant = data.get("second_core")
	if chosen and second is String and SkillTree.CORES.has(second) and second != core:
		tree.second_core = second
		tree.guardian_beaten = tree.guardian_beaten or tree.bonus_cores == 0
	var third: Variant = data.get("third_core")
	if tree.second_core != "" and third is String and SkillTree.CORES.has(third) \
			and not tree.chosen().has(third):
		tree.third_core = third
	# The volcano came later, between the temple and the forest: a save from
	# before it that was past the temple stays past it.
	var demon: Variant = data.get("demon_beaten")
	tree.demon_beaten = tree.mother_beaten \
		or (demon is bool and demon if data.has("demon_beaten") else tree.guardian_beaten)
	if tree.third_core != "" and tree.bonus_cores == 0:
		tree.demon_beaten = true
	var levels: Variant = data.get("levels")
	if levels is Dictionary:
		for id: String in SkillTree.SKILLS:
			var value: Variant = levels.get(id)
			if value is float:
				tree.levels[id] = clampi(int(value), 0, SkillTree.SKILLS[id].max)
	# A power's node is owned if and only if it is one of those chosen.
	for id in SkillTree.CORES:
		tree.levels.erase(id)
	for id in tree.chosen():
		tree.levels[id] = 1
	# A save from before the tree was rearranged may own a skill without one now
	# standing above it: that one comes free.
	for id: String in SkillTree.SKILLS:
		if tree.level(id) == 0:
			continue
		var parent: String = SkillTree.SKILLS[id].requires
		while parent != "" and not SkillTree.CORES.has(parent):
			tree.levels[parent] = maxi(tree.level(parent), 1)
			parent = SkillTree.SKILLS[parent].requires
	return tree
