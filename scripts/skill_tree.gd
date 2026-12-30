extends RefCounted
## Permanent upgrades bought with essence (damage dealt to the boss).

## A skill needs at least one level in "requires" before it can be bought.
## Prices rise with depth: see cost().
const SKILLS := {
	"blade": {"name": "Barbed Whip", "text": "+10 damage", "max": 8, "requires": ""},
	"haste": {"name": "Quick Wrist", "text": "cooldown -20%", "max": 3, "requires": "blade"},
	"greed": {"name": "Treasure Hunter", "text": "+3 {relic} per hit", "max": 2, "requires": "haste"},
	"razor": {"name": "Razor Whip", "text": "+12 damage", "max": 3, "requires": "greed"},
	"frenzy": {"name": "Frenzy", "text": "cooldown -15%", "max": 3, "requires": "razor"},
	"heavy": {"name": "Heavy Handle", "text": "+8 damage", "max": 5, "requires": "frenzy"},
	"momentum": {"name": "Running Lash", "text": "+8 damage", "max": 3, "requires": "blade"},
	"knots": {"name": "Knotted Leather", "text": "+8 damage", "max": 3, "requires": "haste"},
	"gilded": {"name": "Cornered Fury", "text": "+8 damage", "max": 5, "requires": "razor"},
	"double_chance": {"name": "Double Lash", "text": "+10% chance to\nstrike twice", "max": 5, "requires": "blade"},
	"double_strikes": {"name": "Flurry", "text": "double lash strikes\n1 more time", "max": 3, "requires": "double_chance"},
	"bleed_damage": {"name": "Bleeding Edge", "text": "criticals add +4\nburn stacks", "max": 5, "requires": "crit_chance"},
	"bleed_time": {"name": "Deep Cuts", "text": "burn stacks last +1 s", "max": 5, "requires": "bleed_damage"},
	"crit_vulnerable": {"name": "Open Wound", "text": "criticals add 2 vulnerable", "max": 4, "requires": "crit_chance"},
	"finisher_damage": {"name": "Finisher", "text": "", "max": 5, "requires": "blade"},
	"finisher_threshold": {"name": "Headsman", "text": "finisher starts at\n10% more health", "max": 5, "requires": "finisher_damage"},
	"patient": {"name": "Patient Strike", "text": "+50% on a hit after\n2 s without attacking", "max": 3, "requires": "haste"},
	"stone_recharge": {"name": "Stone Skin", "text": "", "max": 5, "requires": "armor"},
	"stone_stacks": {"name": "Layered Stone", "text": "+1 stone shield", "max": 3, "requires": "stone_recharge"},
	"blood_price": {"name": "Blood Price", "text": "criticals heal +2 health", "max": 5, "requires": "bandage_heal"},
	"grudge": {"name": "Grudge", "text": "+15% damage for 4 s\nafter being hit", "max": 3, "requires": "finisher_damage"},
	"sure_footing": {"name": "Sure Footing", "text": "forced displacements\naffect you 25% less", "max": 3, "requires": "speed"},
	"tailwind": {"name": "Tailwind", "text": "+20% speed for 1.5 s\nafter a dash", "max": 3, "requires": "dash"},
	# Of use only once there is a power, and priced as if further down.
	"attunement": {"name": "Attunement", "text": "powers recharge\n8% faster", "max": 5, "requires": "", "needs_power": true, "depth": 2},
	"appraiser": {"name": "Appraiser", "text": "+5 {relic} per hit", "max": 5, "requires": "razor"},
	"crit_relics": {"name": "Lucky Find", "text": "+3 {relic} per critical", "max": 5, "requires": "crit_power"},
	"combo_relics": {"name": "Combo Bounty", "text": "+1 {relic} per combo", "max": 5, "requires": "combo_power"},
	"vitality": {"name": "Jungle Grit", "text": "+40 health", "max": 8, "requires": ""},
	"armor": {"name": "Leather Jacket", "text": "-10% damage taken", "max": 3, "requires": "vitality"},
	"revive": {"name": "Lucky Idol", "text": "survive death once", "max": 1, "requires": "grace"},
	"speed": {"name": "Trail Boots", "text": "+10% move speed", "max": 3, "requires": ""},
	"dash": {"name": "Dodge Dash", "text": "fast movement that\nbypasses hits", "max": 1, "requires": "speed"},
	"dash_cooldown": {"name": "Second Breath", "text": "dash cooldown -30%", "max": 3, "requires": "dash"},
	"dash_charges": {"name": "Tumbler", "text": "+1 dash use", "max": 2, "requires": "dash_cooldown"},
	"dash_damage": {"name": "Battering Dash", "text": "dash deals +8 damage\non contact", "max": 3, "requires": "dash_charges"},
	"crit_chance": {"name": "Lucky Strike", "text": "+5% critical chance", "max": 3, "requires": "blade"},
	"crit_power": {"name": "Critical Crack", "text": "+0.5x critical multiplier", "max": 6, "requires": "crit_chance"},
	"combo_power": {"name": "Combo", "text": "+4% damage per combo", "max": 5, "requires": "haste"},
	"combo_max": {"name": "Long Chain", "text": "+3 max combo", "max": 6, "requires": "combo_power"},
	"combo_time": {"name": "Steady Rhythm", "text": "+0.5s before combo reset", "max": 3, "requires": "combo_max"},
	"stand_health": {"name": "Last Stand", "text": "a boost when nearly dead", "max": 5, "requires": "vitality"},
	"stand_damage": {"name": "Desperation", "text": "+25% damage in last stand", "max": 3, "requires": "stand_health"},
	"stand_resist": {"name": "Iron Will", "text": "+15% resist in last stand", "max": 3, "requires": "stand_damage"},
	"bandage_hits": {"name": "Bandage", "text": "heal more often", "max": 3, "requires": "vitality"},
	"bandage_heal": {"name": "Clean Dressing", "text": "+3 health per bandage", "max": 3, "requires": "bandage_hits"},
	"grace": {"name": "Second Wind", "text": "+0.3s untouchable after a hit", "max": 3, "requires": "bandage_hits"},
	"ward_block": {"name": "Sacred Ward", "text": "blocks 50 / 75 / 100%", "max": 3, "requires": "revive"},
	"ward_chance": {"name": "Devotion", "text": "+5% sacred ward chance", "max": 3, "requires": "ward_block"},
	"hourglass": {"name": "Old Man's Hourglass", "text": "+10s before\ninstant death", "max": 5, "requires": "revive"},
	"sandglass": {"name": "Endless Sands", "text": "+15s before\ninstant death", "max": 5, "requires": "hourglass"},
	"perfect_damage": {"name": "Perfect Dash", "text": "+60 impact damage", "max": 3, "requires": "dash"},
	"perfect_window": {"name": "Keen Timing", "text": "+0.07s to dodge late", "max": 3, "requires": "perfect_damage"},
	"weak_damage": {"name": "Weak Point", "text": "+5 vulnerable on bosses\nafter they attack", "max": 3, "requires": "reach"},
	"weak_time": {"name": "Patient Eye", "text": "+0.4s weak point", "max": 3, "requires": "weak_damage"},
	"ember": {"name": "Ember", "text": "hits add burn damage,\nand can explode", "max": 1, "requires": ""},
	"gale": {"name": "Gale", "text": "a bow whose arrows stun", "max": 1, "requires": ""},
	"spirit": {"name": "Spirit", "text": "a spirit that fights\nfor you and taunts", "max": 1, "requires": ""},
	"ember_burn": {"name": "Hotter Flame", "text": "+1 burn damage per stack", "max": 3, "requires": "ember", "core": "ember"},
	"ember_trail": {"name": "Fire Trail", "text": "dashes leave fire that\nadds burn damage", "max": 3, "requires": "ember", "core": "ember"},
	"ember_burst": {"name": "Inferno", "text": "+8 damage per stack\nwhen exploding", "max": 3, "requires": "ember", "core": "ember"},
	"ember_quick": {"name": "Quick Fuse", "text": "explosion cooldown -2s", "max": 3, "requires": "ember", "core": "ember"},
	"spirit_quick": {"name": "Quick Calling", "text": "spirit recharge -4s", "max": 3, "requires": "spirit", "core": "spirit"},
	"gale_stun": {"name": "Heavy Gust", "text": "+0.3s stun", "max": 3, "requires": "gale", "core": "gale"},
	"gale_multi": {"name": "Multi-shot", "text": "+25% shot damage", "max": 3, "requires": "gale", "core": "gale"},
	"gale_quiver": {"name": "Full Quiver", "text": "+1 gust charge", "max": 5, "requires": "gale", "core": "gale"},
	"gale_focus": {"name": "Focused Shot", "text": "rest 1.5s: +50% hit", "max": 3, "requires": "gale", "core": "gale"},
	"spirit_uses": {"name": "More Spirits", "text": "+1 spirit use", "max": 3, "requires": "spirit", "core": "spirit"},
	"spirit_hp": {"name": "Sturdy Spirit", "text": "spirits survive\n1 more hit", "max": 3, "requires": "spirit", "core": "spirit"},
	"spirit_damage": {"name": "Fierce Spirit", "text": "+3 spirit damage", "max": 3, "requires": "spirit", "core": "spirit"},
	"ember_deep": {"name": "Deeper Burn", "text": "+1 max burn stack", "max": 5, "requires": "ember_burn", "core": "ember"},
	"ember_wildfire": {"name": "Wildfire", "text": "+33% burn at full stacks", "max": 3, "requires": "ember_burn", "core": "ember"},
	"ember_cauterize": {"name": "Cauterize", "text": "explosion heals +2 per stack", "max": 3, "requires": "ember_trail", "core": "ember"},
	"ember_kindling": {"name": "Kindling", "text": "explosion keeps 1 stack", "max": 3, "requires": "ember_burst", "core": "ember"},
	"gale_exposed": {"name": "Exposed", "text": "+4 vulnerable while stunned", "max": 3, "requires": "gale_stun", "core": "gale"},
	"gale_squall": {"name": "Quick Squall", "text": "gust cooldown -3s", "max": 3, "requires": "gale_stun", "core": "gale"},
	"gale_eye": {"name": "Eye of the Storm", "text": "heal 3% of stun damage", "max": 3, "requires": "gale_multi", "core": "gale"},
	"gale_sharp": {"name": "Sharpshooter", "text": "deal more damage\nat long range", "max": 3, "requires": "gale_focus", "core": "gale"},
	"spirit_pace": {"name": "Haunting Pace", "text": "spirit attacks 25% faster", "max": 3, "requires": "spirit_uses", "core": "spirit"},
	"spirit_kinship": {"name": "Kinship", "text": "you deal +5% damage\nper spirit", "max": 3, "requires": "spirit_uses", "core": "spirit"},
	"spirit_siphon": {"name": "Soul Siphon", "text": "spirits heal you for\n+10% of their damage", "max": 3, "requires": "spirit_hp", "core": "spirit"},
	"spirit_gift": {"name": "Parting Gift", "text": "a dying decoy\nblasts for +40", "max": 3, "requires": "spirit_damage", "core": "spirit"},
	"reach": {"name": "Long Whip", "text": "+25 attack range", "max": 2, "requires": "haste"},
}

## Price of a first level, by the number of skills that come before it.
const DEPTH_PRICES: Array[int] = [50, 200, 700, 2200, 7000, 22000]
## A power's upgrades come after the guardian, so they are priced further down.
const CORE_DEPTH := 1
const LEVEL_GROWTH := 2.0

## The powers the guardian's core can unlock. Each is a node of the tree.
const CORES: Array[String] = ["ember", "gale", "spirit"]

var essence := 0
## The first boss, the Slime King, drops the first core.
var slime_beaten := false
## The stone guardian drops the second core.
var guardian_beaten := false
## The Ember Tyrant drops the third core.
var demon_beaten := false
## The Hollow Mother drops a core too, with no power left for it to buy yet.
var mother_beaten := false
## Cores handed out by the cheat, on top of the guardians'.
var bonus_cores := 0
## The unlocked powers, empty until a core is spent. The choices are permanent.
var core := ""
var second_core := ""
var third_core := ""
var levels := {}


func level(id: String) -> int:
	return levels.get(id, 0)


func depth(id: String) -> int:
	var steps: int = CORE_DEPTH if SKILLS[id].has("core") else SKILLS[id].get("depth", 0)
	# Counts the skills above this one.
	var parent: String = SKILLS[id].requires
	while parent != "":
		steps += 1
		parent = SKILLS[parent].requires
	return steps


## The deeper the skill, the dearer, and each further level costs double the one
## before it.
## A power costs one core instead of relics.
func cost(id: String) -> int:
	if CORES.has(id):
		return 1
	return roundi(DEPTH_PRICES[depth(id)] * pow(LEVEL_GROWTH, level(id)))


## The powers chosen, in the order they were taken.
func chosen() -> Array[String]:
	var list: Array[String] = []
	for name: String in [core, second_core, third_core]:
		if name != "":
			list.append(name)
	return list


## Cores in hand: each guardian drops one, and a power uses one up.
func cores() -> int:
	var held := _earned_cores() + bonus_cores - chosen().size()
	# There are only so many powers to fill.
	return clampi(held, 0, CORES.size() - chosen().size())


## One each from the king, the guardian, the Tyrant and the Mother. Beating a boss further on
## implies having beaten those before it.
func _earned_cores() -> int:
	var past_guardian := guardian_beaten or demon_beaten or mother_beaten
	return int(slime_beaten or past_guardian) + int(past_guardian) \
		+ int(demon_beaten or mother_beaten) + int(mother_beaten)


## Which floor is being fought: 0 to 4.
func stage() -> int:
	if mother_beaten:
		return 4
	if demon_beaten:
		return 3
	if guardian_beaten:
		return 2
	return int(slime_beaten)


## Cheat: moves a floor on, or back. Going back past a core takes away the power
## it paid for, and returns the relics spent on it.
func change_stage(by: int) -> void:
	var to := clampi(stage() + by, 0, 4)
	slime_beaten = to >= 1
	guardian_beaten = to >= 2
	demon_beaten = to >= 3
	mother_beaten = to >= 4
	while chosen().size() > _earned_cores() + bonus_cores:
		_give_up_last_power()


func _give_up_last_power() -> void:
	var lost: String = chosen()[-1]
	for id: String in SKILLS:
		if SKILLS[id].get("core", "") == lost:
			for bought in level(id):
				essence += roundi(DEPTH_PRICES[depth(id)] * pow(LEVEL_GROWTH, bought))
			levels.erase(id)
	levels.erase(lost)
	if third_core != "":
		third_core = ""
	elif second_core != "":
		second_core = ""
	else:
		core = ""


func is_unlocked(id: String) -> bool:
	var parent: String = SKILLS[id].requires
	# What is already owned stays in sight, even if it has since been moved.
	return parent == "" or level(parent) > 0 or level(id) > 0


func is_maxed(id: String) -> bool:
	return level(id) >= SKILLS[id].max


## Powers appear with a core, and only the chosen ones' skills remain.
func is_available(id: String) -> bool:
	# The powers always show: without a core they are greyed out, not gone.
	if CORES.has(id):
		return true
	if SKILLS[id].has("needs_power"):
		return not chosen().is_empty()
	return not SKILLS[id].has("core") or chosen().has(SKILLS[id].core)


func choose_core(choice: String) -> bool:
	if not CORES.has(choice) or chosen().has(choice):
		return false
	if core == "":
		core = choice
		# A cheat's core does not move the story on.
		if bonus_cores == 0:
			slime_beaten = true
	elif second_core == "" and (guardian_beaten or demon_beaten or mother_beaten
			or bonus_cores > 0):
		second_core = choice
	elif third_core == "" and (demon_beaten or mother_beaten or bonus_cores > 0):
		third_core = choice
	else:
		return false
	levels[choice] = 1
	return true


func can_buy(id: String) -> bool:
	if not is_available(id) or not is_unlocked(id) or is_maxed(id):
		return false
	return cores() >= 1 if CORES.has(id) else essence >= cost(id)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	if CORES.has(id):
		return choose_core(id)
	essence -= cost(id)
	levels[id] = level(id) + 1
	return true


## Adds the essence earned by a fight and returns it. The bonus, collected
## during the fight, comes on top of one relic per point of damage.
func reward(damage_dealt: int, bonus: int = 0) -> int:
	var earned := damage_dealt + bonus
	essence += earned
	return earned


## What a skill's button says it does. Most are fixed; Perfect Roll, Bandage and
## Last Stand spell out their effects with the numbers as they stand.
func description(id: String) -> String:
	if id == "perfect_damage":
		return "Late dodge: %d blast,\ndash refunded" % (60 * maxi(level(id), 1))
	if id == "bandage_hits":
		var owned_hits := level(id)
		var text := "Heal %d health\nevery %d whip hits" % [
			3 + 3 * level("bandage_heal"), 14 - 2 * maxi(owned_hits, 1)]
		if owned_hits > 0 and not is_maxed(id):
			text += " (next %d)" % (12 - 2 * owned_hits)
		return text
	if id == "finisher_damage":
		return "+%d%% damage to a boss\nunder %d%% health" % [
			20 * maxi(level(id), 1), 25 + 10 * level("finisher_threshold")]
	if id == "stone_recharge":
		return "A shield blocks a hit,\nback after %d s" % (20 - 3 * (maxi(level(id), 1) - 1))
	if id == "ward_block":
		return "%d%% chance to block\n%d%% damage" % [
			5 + 5 * level("ward_chance"), [50, 75, 100][clampi(level(id) - 1, 0, 2)]]
	if id == "gale_sharp":
		return "more damage the further you\nshoot from (max %d%%)" % (20 * maxi(level(id), 1))
	if id != "stand_health":
		return SKILLS[id].text
	var owned := level(id)
	var threshold := "Under %d%% health" % (10 * maxi(owned, 1))
	if owned > 0 and not is_maxed(id):
		threshold += " (next %d%%)" % (10 * (owned + 1))
	var numbers := stats()
	return "%s:\n+%d%% damage, -%d%% taken" % [threshold,
		roundi((numbers.stand_damage - 1.0) * 100), roundi(numbers.stand_resist * 100)]


## The share of each power's recharge that is left.
func _attuned() -> float:
	return 1.0 - 0.08 * level("attunement")


## Chance for the Sacred Ward to trigger: none until it is bought.
func _ward_chance() -> float:
	return 0.05 + 0.05 * level("ward_chance") if level("ward_block") > 0 else 0.0


## Every damage upgrade adds a fixed amount: none multiplies the others.
func _damage() -> int:
	return 6 + 10 * level("blade") + 12 * level("razor") \
		+ 8 * (level("momentum") + level("knots") + level("heavy") + level("gilded"))


## Player stats with every bought upgrade applied.
func stats() -> Dictionary:
	return {
		"damage": _damage(),
		"cooldown": 0.8 * (1.0 - 0.2 * level("haste")) * pow(0.85, level("frenzy")),
		"health": 70 + 40 * level("vitality"),
		"armor": 0.1 * level("armor"),
		"revives": level("revive"),
		"speed": 180.0 * (1.0 + 0.1 * level("speed")),
		"dash": level("dash") > 0,
		"dash_cooldown": 3.0 * pow(0.7, level("dash_cooldown")),
		"dash_charges": 1 + level("dash_charges"),
		"dash_damage": 8 * level("dash_damage"),
		"range": 40.0 + 25.0 * level("reach"),
		"hit_relics": 3 * level("greed") + 5 * level("appraiser"),
		"crit_relics": 3 * level("crit_relics"),
		"combo_relics": level("combo_relics"),
		"crit_chance": 0.05 * level("crit_chance"),
		"crit_multiplier": 2.0 + 0.5 * level("crit_power"),
		"combo_step": 0.04 * level("combo_power"),
		"combo_max": 3 + 3 * level("combo_max"),
		"combo_window": 1.5 + 0.5 * level("combo_time"),
		"stand_health": 0.1 * level("stand_health"),
		"stand_damage": 1.25 + 0.25 * level("stand_damage"),
		"stand_resist": 0.1 + 0.15 * level("stand_resist"),
		"bandage_every": 14 - 2 * level("bandage_hits") if level("bandage_hits") > 0 else 0,
		"bandage_heal": 3 + 3 * level("bandage_heal"),
		"ward_chance": _ward_chance(),
		"ward_block": [0.0, 0.5, 0.75, 1.0][level("ward_block")],
		"extra_time": 10.0 * level("hourglass") + 15.0 * level("sandglass"),
		"grace": 0.3 * level("grace"),
		"perfect_damage": 60 * level("perfect_damage"),
		"perfect_window": 0.2 + 0.07 * level("perfect_window"),
		"weak_stacks": 5 * level("weak_damage"),
		"weak_time": 0.8 + 0.4 * level("weak_time"),
		"double_chance": 0.1 * level("double_chance"),
		"extra_strikes": 1 + level("double_strikes"),
		# Burn stacks a critical adds, past any limit, and how long they last.
		"crit_burn": 4 * level("bleed_damage"),
		"burn_time": 5.0 + level("bleed_time"),
		"crit_stacks": 2 * level("crit_vulnerable"),
		"finisher_bonus": 0.2 * level("finisher_damage"),
		"finisher_under": 0.25 + 0.1 * level("finisher_threshold"),
		"patient_bonus": 0.5 * level("patient"),
		"shields": 1 + level("stone_stacks") if level("stone_recharge") > 0 else 0,
		"shield_recharge": 20.0 - 3.0 * (maxi(level("stone_recharge"), 1) - 1),
		"crit_heal": 2 * level("blood_price"),
		"grudge_bonus": 0.15 * level("grudge"),
		"footing": 0.25 * level("sure_footing"),
		"tailwind": 0.2 * level("tailwind"),
		"core": core,
		"cores": chosen(),
		"burn_dps": 1 + level("ember_burn"),
		"trail_dps": 6 * level("ember_trail"),
		"burst_damage": 12 + 8 * level("ember_burst"),
		"stun_time": 0.8 + 0.3 * level("gale_stun"),
		"multi": level("gale_multi"),
		"focus": level("gale_focus"),
		"gale_uses": 5 + level("gale_quiver"),
		"spirit_uses": 1 + level("spirit_uses"),
		"spirit_hp": 1 + level("spirit_hp"),
		"spirit_damage": 2 + 3 * level("spirit_damage"),
		"max_stacks": 5 + level("ember_deep"),
		"wildfire": level("ember_wildfire") / 3.0,
		"cauterize": 2 * level("ember_cauterize"),
		"kindling": level("ember_kindling"),
		"exposed_stacks": 4 * level("gale_exposed"),
		"burst_cooldown": (12.0 - 2.0 * level("ember_quick")) * _attuned(),
		"gust_cooldown": (20.0 - 3.0 * level("gale_squall")) * _attuned(),
		"spirit_cooldown": (24.0 - 4.0 * level("spirit_quick")) * _attuned(),
		"storm_heal": 0.03 * level("gale_eye"),
		"sharp": 0.2 * level("gale_sharp"),
		"spirit_interval": 1.0 / (1.0 + 0.25 * level("spirit_pace")),
		"kinship": 0.05 * level("spirit_kinship"),
		"siphon": 0.1 * level("spirit_siphon"),
		"gift_damage": 40 * level("spirit_gift"),
	}
