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
