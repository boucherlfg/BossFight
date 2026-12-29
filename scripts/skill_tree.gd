extends RefCounted
## Permanent upgrades bought with essence (damage dealt to the boss).

## A skill needs at least one level in "requires" before it can be bought.
## The price of the next level is cost * (current level + 1).
const SKILLS := {
	"blade": {"name": "Barbed Whip", "text": "+10 damage", "max": 3, "cost": 100, "requires": ""},
	"haste": {"name": "Quick Wrist", "text": "cooldown -20%", "max": 3, "cost": 200, "requires": "blade"},
	"greed": {"name": "Treasure Hunter", "text": "+25% relics", "max": 2, "cost": 400, "requires": "haste"},
	"vitality": {"name": "Jungle Grit", "text": "+40 health", "max": 3, "cost": 100, "requires": ""},
	"armor": {"name": "Leather Jacket", "text": "-10% damage taken", "max": 3, "cost": 200, "requires": "vitality"},
	"revive": {"name": "Lucky Idol", "text": "survive death once", "max": 1, "cost": 900, "requires": "armor"},
	"speed": {"name": "Trail Boots", "text": "+10% move speed", "max": 3, "cost": 100, "requires": ""},
	"dash": {"name": "Dodge Roll", "text": "dodge through hits", "max": 1, "cost": 300, "requires": "speed"},
	"dash_cooldown": {"name": "Second Breath", "text": "roll recharges 20% faster", "max": 3, "cost": 200, "requires": "dash"},
	"dash_charges": {"name": "Tumbler", "text": "+1 roll charge", "max": 2, "cost": 400, "requires": "dash_cooldown"},
	"dash_damage": {"name": "Battering Roll", "text": "+8 damage rolling into it", "max": 3, "cost": 300, "requires": "dash_charges"},
	"reach": {"name": "Long Whip", "text": "+25 attack range", "max": 2, "cost": 250, "requires": "dash"},
}

var essence := 0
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


func can_buy(id: String) -> bool:
	return is_unlocked(id) and not is_maxed(id) and essence >= cost(id)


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
		"damage": 6 + 10 * level("blade"),
		"cooldown": 0.8 * (1.0 - 0.2 * level("haste")),
		"health": 70 + 40 * level("vitality"),
		"armor": 0.1 * level("armor"),
		"revives": level("revive"),
		"speed": 180.0 * (1.0 + 0.1 * level("speed")),
		"dash": level("dash") > 0,
		"dash_cooldown": 1.2 * (1.0 - 0.2 * level("dash_cooldown")),
		"dash_charges": 1 + level("dash_charges"),
		"dash_damage": 8 * level("dash_damage"),
		"range": 40.0 + 25.0 * level("reach"),
	}
