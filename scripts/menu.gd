extends Control
## The menu button and its panel: resume, give up, key bindings, the list of
## effects, the player's stats, save export and import, cheats, reset progression.

signal opened
signal closed
signal give_up_requested
signal reset_requested
signal import_requested(tree: SkillTree)
## "relics", "core", "next" or "previous".
signal cheat_requested(cheat: String)

const Sound := preload("res://scripts/sound.gd")
const Haptics := preload("res://scripts/haptics.gd")
const PadNav := preload("res://scripts/pad_nav.gd")
const KeyBindings := preload("res://scripts/key_bindings.gd")
const ICON := preload("res://assets/menu.png")
const Art := preload("res://scripts/art.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const Arena := preload("res://scripts/arena.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const CHEAT_RELICS := 100000
const CHEATS := {"relics": "+100000 relics", "core": "+1 core",
	"next": "Next stage", "previous": "Previous stage"}
const IMPORT_TEXT := "Import"
const CONFIRM_IMPORT_TEXT := "Replace your progress? Tap again"
## Every effect the fights show as an icon, and what it means. First those on the
## boss, then those on the player.
const BOSS_EFFECTS := {
	"resist": "Armored: reduces damage taken by boss.",
	"weak": "Vulnerable: increased damage received.",
	"fury": "Fury: faster hit and more damage dealt.",
	"burn": "Burn: each stack deals damage over time.",
	"stun": "Stun: prevents any action for some time.",
	"trail": "Fire trail: it burns in the flames your dash leaves.",
	"taunt": "Distracted: the boss's attack is diverted from you.",
}
const PLAYER_EFFECTS := {
	"safe": "Untouchable: for a moment, nothing can hurt you.",
	"combo": "Combo: hits in a row.",
	"stand": "Last Stand: at low health, you deal more and take less.",
	"possessed": "Possessed: your controls are reversed.",
	"shield": "Stone Skin: each shield blocks one hit.",
	"grudge": "Grudge: more damage after being hit.",
	"patient": "Patient: your next hit is much stronger.",
	"tailwind": "Tailwind: faster after a dash.",
	"slow": "Slowed: stuck in slime, which also stings.",
}
const KEYS_HEADINGS := ["Action", "Keyboard", "Controller"]
## Where each column of the key bindings table starts, and the last one ends.
const KEYS_COLUMNS := [170.0, 420.0, 580.0, 790.0]
const KEYS_ROW := 27.0
const HEADING_COLOR := Color(1.0, 0.95, 0.6)
const RESET_TEXT := "Reset progression"
const CONFIRM_TEXT := "Erase everything? Tap again"

## Closes whatever screen the menu button should leave first, and says whether
## there was one. Set by the game.
var go_back := func() -> bool: return false
## Says whether there is a fight to give up. Set by the game.
var can_give_up := func() -> bool: return false

var open_button: Button
var panel: Control
var main_page: Control
var keys_page: Control
var keys_button: Button
var back_button: Button
var effects_page: Control
var effects_button: Button
var effects_back_button: Button
## One line per effect, by icon.
var effect_labels := {}
var stats_page: Control
var stats_button: Button
var stats_back_button: Button
## One block of lines per column of the stats page.
var stat_labels: Array[Label] = []
## The tree whose stats are shown. Set by the game.
var current_tree := func() -> SkillTree: return SkillTree.new()
var save_page: Control
var save_button: Button
var save_back_button: Button
var export_button: Button
var import_button: Button
## Holds the exported code, or the one to import.
var code_field: LineEdit
var save_note: Label
var cheats_page: Control
var cheats_button: Button
var cheats_back_button: Button
var cheat_buttons := {}
var cheat_note: Label
## The cells of each action's row: what it does, its keys, its controller input.
var binding_labels := {}
var resume_button: Button
var give_up_button: Button
var reset_button: Button
var sound_button: Button
var vibration_button: Button
## Frames the button a controller has picked.
var cursor: Panel
var picked := 0
var _picked_page: Control
var _pad := PadNav.new()


func _init() -> void:
	size = Vector2(960, 540)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Stops clicks from reaching the game behind it.
	panel = ColorRect.new()
	panel.color = Color(0, 0, 0, 0.75)
	panel.size = size
	panel.visible = false
	add_child(panel)
	main_page = _add_page()
	resume_button = _add_button(main_page, "Resume", Rect2(330, 62, 300, 42))
	resume_button.pressed.connect(close)
	give_up_button = _add_button(main_page, "Give up", Rect2(330, 109, 300, 42))
	give_up_button.pressed.connect(func() -> void:
		close()
		give_up_requested.emit())
	keys_button = _add_button(main_page, "Key bindings", Rect2(330, 156, 300, 42))
	keys_button.pressed.connect(show_keys)
	effects_button = _add_button(main_page, "Effects", Rect2(330, 203, 300, 42))
	effects_button.pressed.connect(show_effects)
	stats_button = _add_button(main_page, "Stats", Rect2(330, 250, 300, 42))
	stats_button.pressed.connect(show_stats)
	save_button = _add_button(main_page, "Export / Import", Rect2(330, 297, 300, 42))
	save_button.pressed.connect(show_save)
	cheats_button = _add_button(main_page, "Cheats", Rect2(330, 344, 300, 42))
	cheats_button.pressed.connect(show_cheats)
	sound_button = _add_button(main_page, Sound.volume_text(), Rect2(330, 391, 147, 42))
	sound_button.pressed.connect(_on_sound_pressed)
	vibration_button = _add_button(main_page, Haptics.text(), Rect2(483, 391, 147, 42))
	vibration_button.pressed.connect(_on_vibration_pressed)
	reset_button = _add_button(main_page, RESET_TEXT, Rect2(330, 450, 300, 46))
	reset_button.pressed.connect(_on_reset_pressed)

	keys_page = _add_page()
	keys_page.visible = false
	_add_binding_row(KEYS_HEADINGS, 0).map(
		func(cell: Label) -> void: cell.add_theme_color_override("font_color", HEADING_COLOR))
	var actions: Array = KeyBindings.ACTIONS.keys()
	for i in actions.size():
		var action: String = actions[i]
		binding_labels[action] = _add_binding_row([KeyBindings.ACTIONS[action],
			KeyBindings.label(action), KeyBindings.PAD_LABELS.get(action, "-")], i + 1)
	back_button = _add_button(keys_page, "Back", Rect2(360, 455, 240, 54))
	back_button.pressed.connect(show_main)

	effects_page = _add_page()
	effects_page.visible = false
	_add_effects("On the boss", BOSS_EFFECTS, 30)
	_add_effects("On you", PLAYER_EFFECTS, 500)
	effects_back_button = _add_button(effects_page, "Back", Rect2(360, 478, 240, 50))
	effects_back_button.pressed.connect(show_main)

	stats_page = _add_page()
	stats_page.visible = false
	# Attack, survival and a column for each power.
	for i in 2 + SkillTree.CORES.size():
		var column := Label.new()
		column.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_theme_font_size_override("font_size", 13)
		column.add_theme_constant_override("line_spacing", 0)
		stats_page.add_child(column)
		stat_labels.append(column)
	stats_back_button = _add_button(stats_page, "Back", Rect2(360, 478, 240, 50))
	stats_back_button.pressed.connect(show_main)

	save_page = _add_page()
	save_page.visible = false
	export_button = _add_button(save_page, "Export: copy my save", Rect2(330, 110, 300, 54))
	export_button.pressed.connect(_on_export_pressed)
	code_field = LineEdit.new()
	code_field.placeholder_text = "Paste a save code here"
	code_field.position = Vector2(130, 196)
	code_field.size = Vector2(700, 40)
	code_field.text_changed.connect(func(_text: String) -> void: import_button.text = IMPORT_TEXT)
	save_page.add_child(code_field)
	import_button = _add_button(save_page, IMPORT_TEXT, Rect2(330, 262, 300, 54))
	import_button.pressed.connect(_on_import_pressed)
	save_note = Label.new()
	save_note.position = Vector2(0, 340)
	save_note.size = Vector2(960, 28)
	save_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	save_page.add_child(save_note)
	save_back_button = _add_button(save_page, "Back", Rect2(360, 455, 240, 54))
	save_back_button.pressed.connect(show_main)

	cheats_page = _add_page()
	cheats_page.visible = false
	var cheats: Array = CHEATS.keys()
	for i in cheats.size():
		var button := _add_button(cheats_page, CHEATS[cheats[i]], Rect2(330, 100 + 68 * i, 300, 54))
		button.pressed.connect(_on_cheat_pressed.bind(cheats[i]))
		cheat_buttons[cheats[i]] = button
	cheat_note = Label.new()
	cheat_note.position = Vector2(0, 390)
	cheat_note.size = Vector2(960, 28)
	cheat_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cheats_page.add_child(cheat_note)
	cheats_back_button = _add_button(cheats_page, "Back", Rect2(360, 455, 240, 54))
	cheats_back_button.pressed.connect(show_main)

	# Added last, so that it lies over every page.
	cursor = Panel.new()
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0, 0, 0, 0)
	frame.border_color = Color(1.0, 0.95, 0.6)
	frame.set_border_width_all(4)
	frame.set_corner_radius_all(6)
	cursor.add_theme_stylebox_override("panel", frame)
	cursor.visible = false
	panel.add_child(cursor)

	# Top right corner of the 960 wide screen.
	open_button = _add_button(self, "", Rect2(908, 8, 44, 44))
	open_button.icon = ICON
	open_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	open_button.tooltip_text = "Menu"
	open_button.pressed.connect(_on_button_pressed)


func is_open() -> bool:
	return panel.visible


func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	if is_open():
		return
	panel.visible = true
	show_main()
	give_up_button.visible = can_give_up.call()
	reset_button.text = RESET_TEXT
	sound_button.text = Sound.volume_text()
	vibration_button.text = Haptics.text()
	opened.emit()


func close() -> void:
	if not is_open():
		return
	panel.visible = false
	cursor.visible = false
	closed.emit()


func show_main() -> void:
	keys_page.visible = false
	effects_page.visible = false
	stats_page.visible = false
	save_page.visible = false
	cheats_page.visible = false
	main_page.visible = true


func show_keys() -> void:
	reset_button.text = RESET_TEXT
	main_page.visible = false
	keys_page.visible = true


func show_effects() -> void:
	reset_button.text = RESET_TEXT
	main_page.visible = false
	effects_page.visible = true


func show_stats() -> void:
	reset_button.text = RESET_TEXT
	main_page.visible = false
	stats_page.visible = true
	var columns := stat_columns(current_tree.call())
	# The columns share the width among them.
	var width := 944.0 / maxi(columns.size(), 4)
	for i in stat_labels.size():
		stat_labels[i].position = Vector2(20 + width * i, 66)
		stat_labels[i].size = Vector2(width - 12, 400)
		stat_labels[i].text = "\n".join(PackedStringArray(columns[i])) if i < columns.size() else ""


func show_save() -> void:
	reset_button.text = RESET_TEXT
	main_page.visible = false
	save_page.visible = true
	code_field.text = ""
	save_note.text = ""
	import_button.text = IMPORT_TEXT


func _on_export_pressed() -> void:
	var code := SaveGame.export_code(current_tree.call())
	code_field.text = code
	code_field.select_all()
	import_button.text = IMPORT_TEXT
	DisplayServer.clipboard_set(code)
	save_note.text = "Copied. Keep it somewhere safe."
	# Browsers may refuse the clipboard: a prompt lets the code be copied by hand.
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.prompt('Copy your save code:', %s)" % JSON.stringify(code))


## Takes two presses, like erasing, and only for a code that is a save.
func _on_import_pressed() -> void:
	# A browser's text box cannot always be pasted into: its own prompt can.
	if code_field.text.strip_edges() == "" and OS.has_feature("web"):
		var pasted: Variant = JavaScriptBridge.eval("window.prompt('Paste your save code:', '')")
		code_field.text = pasted if pasted is String else ""
	var tree := SaveGame.import_code(code_field.text)
	if tree == null:
		save_note.text = "That is not a save code."
		import_button.text = IMPORT_TEXT
	elif import_button.text == IMPORT_TEXT:
		save_note.text = "Your current progress will be lost."
		import_button.text = CONFIRM_IMPORT_TEXT
	else:
		close()
		import_requested.emit(tree)


func show_cheats() -> void:
	reset_button.text = RESET_TEXT
	main_page.visible = false
	cheats_page.visible = true
	_note_cheats()


func _on_cheat_pressed(cheat: String) -> void:
	cheat_requested.emit(cheat)
	_note_cheats()


func _note_cheats() -> void:
	var tree: SkillTree = current_tree.call()
	cheat_note.text = "Stage %d of 5    Relics: %d    Cores: %d" % [
		tree.stage() + 1, tree.essence, tree.cores()]


## The stats page, a list of lines per column, the first of each being its title:
## attack, then survival and movement, then each power in hand.
static func stat_columns(tree: SkillTree) -> Array:
	var stats := tree.stats()
	var attack: Array = ["ATTACK", "Damage: %d" % stats.damage,
		"Attack cooldown: %.2f s" % stats.cooldown, "Reach: %d" % stats.range,
		"Critical chance: %d%%" % roundi(stats.crit_chance * 100),
		"Critical damage: x%.1f" % stats.crit_multiplier,
		"Combo: " + ("+%d%% per hit, up to %d" % [roundi(stats.combo_step * 100), stats.combo_max]
			if stats.combo_step > 0.0 else "none"),
		"Combo lasts: %.1f s" % stats.combo_window,
		"Double lash: " + ("%d%% for %d more" % [roundi(stats.double_chance * 100),
			stats.extra_strikes] if stats.double_chance > 0.0 else "none"),
		"Critical burn: " + ("+%d stacks" % stats.crit_burn if stats.crit_burn > 0 else "none"),
		"Open wound: " + ("+%d%% taken" % roundi(
			stats.crit_stacks * Arena.VULNERABLE_STACK * 100) if stats.crit_stacks > 0 else "none"),
		"Finisher: " + ("+%d%% under %d%%" % [roundi(stats.finisher_bonus * 100),
			roundi(stats.finisher_under * 100)] if stats.finisher_bonus > 0.0 else "none"),
		"Patient strike: " + ("+%d%%" % roundi(stats.patient_bonus * 100)
			if stats.patient_bonus > 0.0 else "none"),
		"Grudge: " + ("+%d%%" % roundi(stats.grudge_bonus * 100)
			if stats.grudge_bonus > 0.0 else "none"),
		"Weak point: " + ("+%d%% for %.1f s" % [
			roundi(stats.weak_stacks * Arena.VULNERABLE_STACK * 100), stats.weak_time]
			if stats.weak_stacks > 0 else "none"),
		"Perfect dash blast: " + (str(stats.perfect_damage) if stats.perfect_damage > 0 else "none"),
		"Perfect dash window: %.2f s" % stats.perfect_window,
		"", "Relics per hit: +%d" % stats.hit_relics,
		"Relics per critical: +%d" % stats.crit_relics,
		"Relics per combo: +%d" % stats.combo_relics]
	var survival: Array = ["SURVIVAL", "Health: %d" % stats.health,
		"Damage blocked: %d%%" % roundi(stats.armor * 100),
		"Safe after a hit: %.1f s" % stats.grace, "Revives: %d" % stats.revives,
		"Bandage: " + ("%d health every %d hits" % [stats.bandage_heal, stats.bandage_every]
			if stats.bandage_every > 0 else "none"),
		"Idol: " + ("%d%% chance to block %d%%" % [roundi(stats.ward_chance * 100),
			roundi(stats.ward_block * 100)] if stats.ward_block > 0.0 else "none"),
		"Last stand: " + ("under %d%% health,\n  x%.2f damage, -%d%% taken" % [
			roundi(stats.stand_health * 100), stats.stand_damage, roundi(stats.stand_resist * 100)]
			if stats.stand_health > 0.0 else "none"),
		"Stone shields: " + ("%d, every %d s" % [stats.shields, stats.shield_recharge]
			if stats.shields > 0 else "none"),
		"Blood price: " + ("%d per critical" % stats.crit_heal if stats.crit_heal > 0 else "none"),
		"Extra time: %d s" % stats.extra_time,
		"", "MOVEMENT", "Speed: %d" % stats.speed,
		"Shoves resisted: %d%%" % roundi(stats.footing * 100),
		"Speed after a dash: +%d%%" % roundi(stats.tailwind * 100)]
	if stats.dash:
		survival.append_array(["Dash charges: %d" % stats.dash_charges,
			"Dash cooldown: %.1f s" % stats.dash_cooldown,
			"Dash damage: %d" % stats.dash_damage])
	else:
		survival.append("Dash: not learned")
	var columns: Array = [attack, survival]
	for core: String in stats.cores:
		columns.append(_power_lines(core, stats))
	if stats.cores.is_empty():
		columns.append(["POWERS", "none yet"])
	return columns


## A power's numbers. Upgrades not bought are left out.
static func _power_lines(core: String, stats: Dictionary) -> Array:
	var lines: Array = []
	var extras: Array = []
	match core:
		"ember":
			lines = ["EMBER", "Burn: %d per second a stack" % stats.burn_dps,
				"Most stacks: %d" % stats.max_stacks, "Burst: %d a stack" % stats.burst_damage,
				"Burst cooldown: %d s" % stats.burst_cooldown,
				"Fire trail: %d per second" % stats.trail_dps]
			extras = [[stats.wildfire, "Full stacks burn +%d%%" % roundi(stats.wildfire * 100)],
				[stats.cauterize, "Burst heals %d a stack" % stats.cauterize],
				[stats.kindling, "Burst leaves %d stacks" % stats.kindling]]
		"gale":
			lines = ["GALE", "Gust charges: %d" % stats.gale_uses,
				"Recharge: %d s" % stats.gust_cooldown, "Stun: %.1f s" % stats.stun_time]
			extras = [[stats.multi, "Arrows: +%d%% damage" % (25 * stats.multi)],
				[stats.sharp, "Long shots: up to +%d%% damage" % roundi(stats.sharp * 100)],
				[stats.focus, "Focus: +%d%% damage" % (50 * stats.focus)],
				[stats.exposed_stacks, "Stunned: +%d%% taken" % roundi(
					stats.exposed_stacks * Arena.VULNERABLE_STACK * 100)],
				[stats.storm_heal, "Stunned hits heal %d%%" % roundi(stats.storm_heal * 100)]]
		"spirit":
			lines = ["SPIRIT", "Summon charges: %d" % stats.spirit_uses,
				"Recharge: %d s" % stats.spirit_cooldown, "Hits a decoy takes: %d" % stats.spirit_hp,
				"Decoy damage: %d" % stats.spirit_damage,
				"Strikes every %.2f s" % stats.spirit_interval]
			extras = [[stats.kinship, "Your damage per spirit: +%d%%" % roundi(stats.kinship * 100)],
				[stats.siphon, "Heals %d%% of their damage" % roundi(stats.siphon * 100)],
				[stats.gift_damage, "Dying blast: %d" % stats.gift_damage]]
	for extra: Array in extras:
		if extra[0] > 0:
			lines.append(extra[1])
	return lines


## A row of the key bindings table, every other one shaded.
func _add_binding_row(texts: Array, row: int) -> Array:
	var top := 66.0 + KEYS_ROW * row
	if row % 2 == 0:
		var shade := ColorRect.new()
		shade.color = Color(1, 1, 1, 0.08)
		shade.position = Vector2(KEYS_COLUMNS[0], top)
		shade.size = Vector2(KEYS_COLUMNS[-1] - KEYS_COLUMNS[0], KEYS_ROW)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keys_page.add_child(shade)
	var cells: Array = []
	for i in texts.size():
		var cell := Label.new()
		cell.text = texts[i]
		cell.add_theme_font_size_override("font_size", 15)
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.position = Vector2(KEYS_COLUMNS[i] + 12, top)
		cell.size = Vector2(KEYS_COLUMNS[i + 1] - KEYS_COLUMNS[i] - 12, KEYS_ROW)
		keys_page.add_child(cell)
		cells.append(cell)
	return cells


## One column of the effects page: each icon beside its meaning.
func _add_effects(title: String, list: Dictionary, x: float) -> void:
	var heading := Label.new()
	heading.text = title
	heading.position = Vector2(x, 66)
	effects_page.add_child(heading)
	var names: Array = list.keys()
	for i in names.size():
		var row := 94.0 + 38.0 * i
		var icon := TextureRect.new()
		icon.texture = Art.ICONS[names[i]]
		icon.position = Vector2(x, row)
		effects_page.add_child(icon)
		var line := Label.new()
		line.text = list[names[i]]
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_size_override("font_size", 15)
		line.position = Vector2(x + 46, row - 4)
		line.size = Vector2(384, 38)
		effects_page.add_child(line)
		effect_labels[names[i]] = line


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and KeyBindings.matches("menu", event):
		toggle()


## A controller: Start opens and closes, stick or D-pad picks, A presses, B goes
## back a page.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		cursor.visible = false
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	var way := _pad.way(event)
	var pressed: bool = event is InputEventJoypadButton and event.pressed
	if pressed and KeyBindings.matches("menu", event):
		toggle()
		# Opened by a controller: show at once what A would press.
		if is_open():
			_picked_page = null
			_show_cursor()
		_handled()
	elif not is_open():
		return
	elif way != Vector2.ZERO:
		step_cursor(1 if way.x + way.y > 0.0 else -1)
		_handled()
	elif pressed and event.button_index == JOY_BUTTON_A:
		press_picked()
		_handled()
	elif pressed and event.button_index == JOY_BUTTON_B:
		if main_page.visible:
			close()
		else:
			show_main()
			_show_cursor()
		_handled()


func _handled() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()


## The page on show.
func _page() -> Control:
	for page: Control in [keys_page, effects_page, stats_page, save_page, cheats_page]:
		if page.visible:
			return page
	return main_page


## The buttons a controller can reach on this page, in order.
func page_buttons() -> Array[Button]:
	var list: Array[Button] = []
	for child in _page().get_children():
		if child is Button and child.visible:
			list.append(child)
	return list


func picked_button() -> Button:
	var list := page_buttons()
	if _picked_page != _page():
		_picked_page = _page()
		picked = 0
	picked = clampi(picked, 0, list.size() - 1)
	return list[picked]


## The first push only shows where the cursor is.
func step_cursor(by: int) -> void:
	var shown := cursor.visible and _picked_page == _page()
	picked_button()
	if shown:
		picked = posmod(picked + by, page_buttons().size())
		Sound.play("menu_move")
	_show_cursor()


func press_picked() -> void:
	if not cursor.visible:
		_show_cursor()
		return
	picked_button().pressed.emit()
	if is_open():
		_show_cursor()


func _show_cursor() -> void:
	var button := picked_button()
	cursor.position = button.position - Vector2(4, 4)
	cursor.size = button.size + Vector2(8, 8)
	cursor.visible = true


func _add_page() -> Control:
	var page := Control.new()
	page.size = size
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(page)
	return page


## Like Escape: closes the menu, else leaves the screen on top, else opens.
func _on_button_pressed() -> void:
	if not is_open() and go_back.call():
		return
	toggle()


## Each press turns the sound down a step, then round to full again.
func _on_sound_pressed() -> void:
	var value := Sound.next_volume(Sound.volume)
	if is_instance_valid(Sound.current):
		Sound.current.set_volume(value)
	else:
		Sound.volume = value
	sound_button.text = Sound.volume_text()


func _on_vibration_pressed() -> void:
	var path: String = Sound.current.settings_path if is_instance_valid(Sound.current) \
		else Sound.SETTINGS_PATH
	Haptics.set_enabled(not Haptics.enabled, path)
	vibration_button.text = Haptics.text()
	# A buzz to show what has just been turned on.
	Haptics.on_sound("hurt")


## Erasing takes two presses.
func _on_reset_pressed() -> void:
	if reset_button.text == RESET_TEXT:
		reset_button.text = CONFIRM_TEXT
		return
	close()
	reset_requested.emit()


func _add_button(parent: Control, text: String, area: Rect2) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.position = area.position
	button.size = area.size
	button.pressed.connect(Sound.play.bind("menu_confirm"))
	parent.add_child(button)
	return button
