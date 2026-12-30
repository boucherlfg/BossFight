extends "res://scripts/forest_arena.gd"
## The camp's training dummy. It runs on the fight's own rules, so that attacks,
## rolls and powers deal what they would against a boss, but nothing fights back.
## The camp steps it and draws what it needs; the node itself stays hidden.

const DUMMY_AT := Vector2(760, 400)
const DUMMY_RADIUS := 18.0
const ENDLESS := 1000000000

## Where the dummy stands. The camp may move it.
var dummy_at := DUMMY_AT


func _ready() -> void:
	super()
	visible = false
	set_process(false)
	# The camp has its own on-screen controls.
	touch.process_mode = Node.PROCESS_MODE_DISABLED


func reset() -> void:
	# The dummy shows what the player really deals.
	resistance = 0.0
	super()
	boss_position = dummy_at
	boss_radius = DUMMY_RADIUS
	boss_health = Health.new(ENDLESS)
	rage_limit = INF


## The dummy only takes what is dealt to it.
func _update_boss(delta: float) -> void:
	# Summons come back here, though never more decoys than a fight would allow.
	spirit_uses = maxi(stats.spirit_uses - spirits.size(), 0)
	stun_time = maxf(stun_time - delta, 0.0)
	_update_fire(delta)
	_update_spirit(delta)
