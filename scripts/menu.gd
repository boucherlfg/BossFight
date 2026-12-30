extends Control
## The menu button and its panel: resume, give up, key bindings, the list of
## effects, the player's stats, reset progression.

signal opened
signal closed
signal give_up_requested
signal reset_requested

const KeyBindings := preload("res://scripts/key_bindings.gd")
const ICON := preload("res://assets/menu.png")
const Art := preload("res://scripts/art.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const Arena := preload("res://scripts/arena.gd")
## Every effect the fights show as an icon, and what it means. First those on the
## boss, then those on the player.
const BOSS_EFFECTS := {
	"resist": "Armored: reduces damage taken by boss.",
	"weak": "Vulnerable: increased damage received.",
	"fury": "Fury: faster hit and more damage dealt.",
	"burn": "Burn: damage over time.",
	"stun": "Stun: prevents any action for some time.",
	"trail": "Fire trail: it burns in the flames your dash leaves.",
	"taunt": "Distracted: the boss's attack is diverted from you.",
	"bleed": "Bleed: damage over time from a critical hit.",
}
const PLAYER_EFFECTS := {
	"safe": "Untouchable: for a moment, nothing can hurt you.",
	"combo": "Combo: hits in a row.",
	"stand": "Last Stand: at low health, you deal more and take less.",
	"perfect": "Perfect Dash: your next hit deals 50% more.",
	"wind": "Wind: after a gust, a few shots reach anywhere, weaker from afar.",
	"possessed": "Possessed: your controls are reversed.",
	"shield": "Stone Skin: each shield blocks one hit.",
	"grudge": "Grudge: more damage after being hit.",
	"patient": "Patient: your next hit is much stronger.",
	"tailwind": "Tailwind: faster after a dash.",
}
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
## One line per action.
var binding_labels := {}
var resume_button: Button
var give_up_button: Button
var reset_button: Button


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
	resume_button = _add_button(main_page, "Resume", Rect2(330, 80, 300, 56))
	resume_button.pressed.connect(close)
	give_up_button = _add_button(main_page, "Give up", Rect2(330, 144, 300, 56))
	give_up_button.pressed.connect(func() -> void:
		close()
		give_up_requested.emit())
	keys_button = _add_button(main_page, "Key bindings", Rect2(330, 208, 300, 56))
	keys_button.pressed.connect(show_keys)
	effects_button = _add_button(main_page, "Effects", Rect2(330, 272, 300, 56))
	effects_button.pressed.connect(show_effects)
	stats_button = _add_button(main_page, "Stats", Rect2(330, 336, 300, 56))
	stats_button.pressed.connect(show_stats)
	reset_button = _add_button(main_page, RESET_TEXT, Rect2(330, 430, 300, 56))
	reset_button.pressed.connect(_on_reset_pressed)

	keys_page = _add_page()
	keys_page.visible = false
	var actions: Array = KeyBindings.ACTIONS.keys()
	for i in actions.size():
		var line := Label.new()
		line.text = "%s: %s" % [KeyBindings.ACTIONS[actions[i]], KeyBindings.label(actions[i])]
		line.position = Vector2(0, 80 + 34 * i)
		line.size = Vector2(960, 28)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		keys_page.add_child(line)
		binding_labels[actions[i]] = line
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
	for i in 4:
		var column := Label.new()
		column.position = Vector2(20 + 236 * i, 66)
		column.size = Vector2(224, 400)
		column.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_theme_font_size_override("font_size", 13)
		column.add_theme_constant_override("line_spacing", 0)
		stats_page.add_child(column)
		stat_labels.append(column)
	stats_back_button = _add_button(stats_page, "Back", Rect2(360, 478, 240, 50))
	stats_back_button.pressed.connect(show_main)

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
	opened.emit()


func close() -> void:
	if not is_open():
		return
	panel.visible = false
	closed.emit()


func show_main() -> void:
	keys_page.visible = false
	effects_page.visible = false
	stats_page.visible = false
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
	for i in stat_labels.size():
		stat_labels[i].text = "\n".join(PackedStringArray(columns[i])) if i < columns.size() else ""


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
		"Bleed: " + ("%d a second for %d s" % [stats.bleed_dps, stats.bleed_time]
			if stats.bleed_dps > 0 else "none"),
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
		"", "Relics per damage: %d%%" % roundi(tree.relic_share() * 100),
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
			lines = ["GALE", "Gust cooldown: %d s" % stats.gust_cooldown,
				"Wind shots: %d" % stats.wind_shots, "Stun: %.1f s" % stats.stun_time,
				"Damage lost at range: %d%%" % roundi(stats.falloff * 100)]
			extras = [[stats.multi, "Wind shots: +%d%% damage" % (25 * stats.multi)],
				[stats.focus, "Focus: +%d%% damage" % (50 * stats.focus)],
				[stats.exposed_stacks, "Stunned: +%d%% taken" % roundi(
					stats.exposed_stacks * Arena.VULNERABLE_STACK * 100)],
				[stats.storm_heal, "Stunned hits heal %d%%" % roundi(stats.storm_heal * 100)]]
		"spirit":
			lines = ["SPIRIT", "Summon charges: %d" % stats.spirit_uses,
				"Recharge: %d s" % stats.spirit_cooldown, "Hits a decoy takes: %d" % stats.spirit_hp,
				"Decoy damage: %d" % stats.spirit_damage,
				"Strikes every %.2f s" % stats.spirit_interval]
			extras = [[stats.kinship, "Your damage beside one: +%d%%" % roundi(stats.kinship * 100)],
				[stats.siphon, "Heals %d%% of their damage" % roundi(stats.siphon * 100)],
				[stats.gift_damage, "Dying blast: %d" % stats.gift_damage]]
	for extra: Array in extras:
		if extra[0] > 0:
			lines.append(extra[1])
	return lines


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
	parent.add_child(button)
	return button
