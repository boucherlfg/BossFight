extends RefCounted
## Stores progression as JSON. On the web, user:// persists in the browser.

const SkillTree := preload("res://scripts/skill_tree.gd")


static func save_tree(tree: SkillTree, path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Cannot write save: %s" % path)
		return
	file.store_string(JSON.stringify({"essence": tree.essence, "levels": tree.levels,
		"guardian_beaten": tree.guardian_beaten, "core": tree.core,
		"mother_beaten": tree.mother_beaten, "second_core": tree.second_core}))


## A missing or damaged save gives a fresh tree.
static func load_tree(path: String) -> SkillTree:
	var tree := SkillTree.new()
	if not FileAccess.file_exists(path):
		return tree
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return tree
	var essence: Variant = json.data.get("essence")
	if essence is float:
		tree.essence = maxi(int(essence), 0)
	var beaten: Variant = json.data.get("guardian_beaten")
	tree.guardian_beaten = beaten is bool and beaten
	var core: Variant = json.data.get("core")
	var mother: Variant = json.data.get("mother_beaten")
	tree.mother_beaten = mother is bool and mother
	var chosen: bool = core is String and SkillTree.CORES.has(core)
	if chosen:
		tree.core = core
		tree.guardian_beaten = true
	var second: Variant = json.data.get("second_core")
	if chosen and second is String and SkillTree.CORES.has(second) and second != core:
		tree.second_core = second
		tree.mother_beaten = true
	var levels: Variant = json.data.get("levels")
	if levels is Dictionary:
		for id: String in SkillTree.SKILLS:
			var value: Variant = levels.get(id)
			if value is float:
				tree.levels[id] = clampi(int(value), 0, SkillTree.SKILLS[id].max)
	# Quick Calling is gone: what was paid for it comes back.
	var quick: Variant = levels.get("spirit_quick") if levels is Dictionary else null
	if quick is float:
		tree.essence += 700 * ((1 << clampi(int(quick), 0, 3)) - 1)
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
