extends RefCounted
## Permanent upgrades bought with essence (damage dealt to the boss).

## A skill needs at least one level in "requires" before it can be bought.
## The price of the next level is cost * (current level + 1).
const SKILLS := {
	"blade": {"name": "Barbed Whip", "text": "+10 damage", "max": 3, "cost": 100, "requires": ""},
	"haste": {"name": "Quick Wrist", "text": "cooldown -20%", "max": 3, "cost": 200, "requires": "blade"},
	"greed": {"name": "Treasure Hunter", "text": "+25% relics", "max": 2, "cost": 400, "requires": "haste"},
	"razor": {"name": "Razor Whip", "text": "+12 damage", "max": 3, "cost": 600, "requires": "greed"},
	"frenzy": {"name": "Frenzy", "text": "cooldown -15%", "max": 3, "cost": 800, "requires": "razor"},
	"vitality": {"name": "Jungle Grit", "text": "+40 health", "max": 3, "cost": 100, "requires": ""},
	"armor": {"name": "Leather Jacket", "text": "-10% damage taken", "max": 3, "cost": 200, "requires": "vitality"},
	"revive": {"name": "Lucky Idol", "text": "survive death once", "max": 1, "cost": 900, "requires": "armor"},
	"speed": {"name": "Trail Boots", "text": "+10% move speed", "max": 3, "cost": 100, "requires": ""},
	"dash": {"name": "Dodge Roll", "text": "dodge through hits", "max": 1, "cost": 300, "requires": "speed"},
	"dash_cooldown": {"name": "Second Breath", "text": "roll cooldown -30%", "max": 3, "cost": 200, "requires": "dash"},
	"dash_charges": {"name": "Tumbler", "text": "+1 roll charge", "max": 2, "cost": 400, "requires": "dash_cooldown"},
	"dash_damage": {"name": "Battering Roll", "text": "+8 damage rolling into it", "max": 3, "cost": 300, "requires": "dash_charges"},
	"crit_chance": {"name": "Lucky Strike", "text": "+10% critical chance", "max": 3, "cost": 300, "requires": "blade"},
	"crit_power": {"name": "Critical Crack", "text": "critical x2, then +0.5", "max": 3, "cost": 400, "requires": "crit_chance"},
	"combo_power": {"name": "Combo", "text": "+4% damage per combo", "max": 3, "cost": 300, "requires": "haste"},
	"combo_max": {"name": "Long Chain", "text": "+3 max combo", "max": 3, "cost": 400, "requires": "combo_power"},
	"combo_time": {"name": "Steady Rhythm", "text": "+0.5s before reset", "max": 3, "cost": 300, "requires": "combo_max"},
	"stand_health": {"name": "Last Stand", "text": "starts 10% health higher", "max": 5, "cost": 200, "requires": "vitality"},
	"stand_damage": {"name": "Desperation", "text": "+25% damage in last stand", "max": 3, "cost": 300, "requires": "stand_health"},
	"stand_resist": {"name": "Iron Will", "text": "+15% resist in last stand", "max": 3, "cost": 300, "requires": "stand_damage"},
	"bandage_hits": {"name": "Bandage", "text": "heal more often", "max": 3, "cost": 200, "requires": "vitality"},
	"bandage_heal": {"name": "Clean Dressing", "text": "+3 health per bandage", "max": 3, "cost": 300, "requires": "bandage_hits"},
	"ward_block": {"name": "Sacred Ward", "text": "blocks 50 / 75 / 100%", "max": 3, "cost": 400, "requires": "revive"},
	"ward_chance": {"name": "Devotion", "text": "+10% ward chance", "max": 3, "cost": 300, "requires": "ward_block"},
	"hourglass": {"name": "Old Man's Hourglass", "text": "+10s before rage", "max": 1, "cost": 1000, "requires": "revive"},
	"perfect_damage": {"name": "Perfect Roll", "text": "+25 impact damage", "max": 3, "cost": 400, "requires": "dash"},
	"perfect_window": {"name": "Keen Timing", "text": "+0.07s perfect window", "max": 3, "cost": 300, "requires": "perfect_damage"},
	"weak_damage": {"name": "Weak Point", "text": "+25% after its attacks", "max": 3, "cost": 400, "requires": "reach"},
	"weak_time": {"name": "Patient Eye", "text": "+0.4s weak point", "max": 3, "cost": 300, "requires": "weak_damage"},
	"ember_burn": {"name": "Hotter Flame", "text": "+1 burn damage per stack", "max": 3, "cost": 200, "requires": "", "core": "ember"},
	"ember_trail": {"name": "Fire Trail", "text": "rolls leave fire", "max": 3, "cost": 300, "requires": "ember_burn", "core": "ember"},
	"ember_burst": {"name": "Inferno", "text": "+8 burst per stack", "max": 3, "cost": 300, "requires": "ember_trail", "core": "ember"},
	"gale_stun": {"name": "Heavy Gust", "text": "+0.4s stun", "max": 3, "cost": 200, "requires": "", "core": "gale"},
	"gale_multi": {"name": "Multi-shot", "text": "+25% shot damage", "max": 3, "cost": 300, "requires": "gale_stun", "core": "gale"},
	"gale_focus": {"name": "Focused Shot", "text": "rest 1.5s: +50% hit", "max": 3, "cost": 300, "requires": "gale_multi", "core": "gale"},
	"spirit_uses": {"name": "More Spirits", "text": "+1 summon per fight", "max": 3, "cost": 200, "requires": "", "core": "spirit"},
	"spirit_hp": {"name": "Sturdy Spirit", "text": "+1 hit before fading", "max": 3, "cost": 300, "requires": "spirit_uses", "core": "spirit"},
	"spirit_damage": {"name": "Fierce Spirit", "text": "+3 spirit damage", "max": 3, "cost": 300, "requires": "spirit_hp", "core": "spirit"},
	"reach": {"name": "Long Whip", "text": "+25 attack range", "max": 2, "cost": 250, "requires": "dash"},
}

## The powers the guardian's core can grant.
const CORES := {
	"ember": {"name": "Ember", "text": "Hits set the boss burning.\nPower: burst the burn."},
	"gale": {"name": "Gale", "text": "Attacks fly, weaker from afar.\nPower: a gust that stuns."},
	"spirit": {"name": "Spirit", "text": "Call a spirit that fights\nand draws the boss's attacks."},
}

var essence := 0
var guardian_beaten := false
## Empty until a core is chosen. The choice is permanent.
var core := ""
var levels := {}


func level(id: String) -> int:
	return levels.get(id, 0)


func cost(id: String) -> int:
	return SKILLS[id].cost * (level(id) + 1)


func is_unlocked(id: String) -> bool:
	var parent: String = SKILLS[id].requires
	return parent == "" or level(parent) > 0


func is_maxed(id: String) -> bool:
	return level(id) >= SKILLS[id].max


## Power skills only exist for the chosen core.
func is_available(id: String) -> bool:
	return not SKILLS[id].has("core") or SKILLS[id].core == core


func choose_core(choice: String) -> bool:
	if core != "" or not CORES.has(choice):
		return false
	core = choice
	return true


func can_buy(id: String) -> bool:
	return is_available(id) and is_unlocked(id) and not is_maxed(id) and essence >= cost(id)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	essence -= cost(id)
	levels[id] = level(id) + 1
	return true


## Adds the essence earned by a fight and returns it.
func reward(damage_dealt: int) -> int:
	var earned := roundi(damage_dealt * (1.0 + 0.25 * level("greed")))
	essence += earned
	return earned


## Chance for the Sacred Ward to trigger: none until it is bought.
func _ward_chance() -> float:
	return 0.15 + 0.1 * level("ward_chance") if level("ward_block") > 0 else 0.0


## Player stats with every bought upgrade applied.
func stats() -> Dictionary:
	return {
		"damage": 6 + 10 * level("blade") + 12 * level("razor"),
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
		"crit_chance": 0.1 * level("crit_chance"),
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
		"extra_time": 10.0 * level("hourglass"),
		"perfect_damage": 25 * level("perfect_damage"),
		"perfect_window": 0.2 + 0.07 * level("perfect_window"),
		"weak_bonus": 0.25 * level("weak_damage"),
		"weak_time": 0.8 + 0.4 * level("weak_time"),
		"core": core,
		"burn_dps": 1 + level("ember_burn"),
		"trail_dps": 6 * level("ember_trail"),
		"burst_damage": 12 + 8 * level("ember_burst"),
		"stun_time": 0.8 + 0.4 * level("gale_stun"),
		"multi": level("gale_multi"),
		"focus": level("gale_focus"),
		"spirit_uses": 2 + level("spirit_uses"),
		"spirit_hp": 2 + level("spirit_hp"),
		"spirit_damage": 2 + 3 * level("spirit_damage"),
	}
