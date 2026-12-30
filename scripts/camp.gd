extends Node2D
## The safe clearing outside the temple. Talk to the old man for the skill tree,
## walk into the doorway to fight the guardian. A dummy takes practice hits.

signal shop_requested
signal temple_entered

const Sound := preload("res://scripts/sound.gd")
const KeyBindings := preload("res://scripts/key_bindings.gd")
const Art := preload("res://scripts/art.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const Practice := preload("res://scripts/practice.gd")

const BOUNDS := Rect2(30, 215, 900, 295)
const PLAYER_RADIUS := 14.0
const PLAYER_SPEED := 180.0
const SPAWN := Vector2(480, 420)
const OLD_MAN := Vector2(300, 320)
## The drowned camp: the old man at the end of a dock, the door on a landing.
## Only these two can be walked on; the water around them is solid.
const DOCK_WALK := Rect2(170, 345, 600, 60)
const LANDING_WALK := Rect2(750, 330, 190, 105)
const DOCK_OLD_MAN := Vector2(250, 366)
const DOCK_DOORWAY := Rect2(830, 326, 70, 18)
const DOCK_SPAWN := Vector2(640, 375)
const DOCK_DUMMY := Vector2(490, 366)
const CAMPFIRE := Vector2(375, 345)
const TALK_DISTANCE := 70.0
const DOORWAY := Rect2(715, 215, 70, 30)
## The old man, and his speech bubble above him: clicking either opens the tree.
const OLD_MAN_AREA := Rect2(272, 280, 56, 72)
const BUBBLE := Rect2(110, 170, 380, 100)
const CAVE_LORE := "Something down there swallowed a king whole."
const CAVE_LATER_LORE := "It comes apart. It always comes back together."
const DROWNED_LORE := "The water keeps what the temple forgot."
const DROWNED_LATER_LORE := "Three heads, and one hunger between them."
const CTA := Rect2(225, 232, 150, 30)
const FIRST_LORE := "That idol was not carved to keep you out..."
const LATER_LORE := "Every blow you land wakes the old magic."
const FOREST_LORE := "I knew her, before the forest took her."
const FOREST_LATER_LORE := "She still sings when she thinks none hear."
const VOLCANO_LORE := "He was a warlord. The mountain made him more."
const VOLCANO_LATER_LORE := "Break what feeds him, or lose the ground you stand on."
const CORE_LORE := "That core... let me wake its power."
## How long a damage number floats above the dummy.
const NUMBER_TIME := 0.8

## Set these before adding the camp to the tree.
## The first floor: a cave.
var cave := false
## The third floor: a ledge on a volcano.
var volcano := false
## The fourth floor: a haunted forest.
var forest := false
## The fifth floor: a dock over a drowned temple.
var drowned := false
## The guardian's core has not been spent yet.
var has_core := false
## Back from a fight: the old man has something else to say.
var returned := false
var move_speed := PLAYER_SPEED
## The player's fighting stats, tried out on the dummy.
var stats: Dictionary = SkillTree.new().stats()

var practice: Practice
## Damage numbers: {amount, age, crit}.
var numbers: Array[Dictionary] = []
var _counted := 0
var _crits_counted := 0
var _power_was_pressed := true
var _power2_was_pressed := true
var _power3_was_pressed := true

var touch: TouchControls
var player_position := SPAWN
var facing := -1.0
var stride := 0.0
var anim_time := 0.0
## Starts true so that a key still held from the previous screen does nothing.
var _was_interacting := true
var _entered := false


func _ready() -> void:
	if drowned:
		player_position = DOCK_SPAWN
	touch = TouchControls.new()
	add_child(touch)
	practice = Practice.new()
	add_child(practice)
	if drowned:
		practice.dummy_at = DOCK_DUMMY
	set_stats(stats)


## Call again after buying upgrades.
func set_stats(new_stats: Dictionary) -> void:
	stats = new_stats
	practice.stats = stats.duplicate()
	practice.footing_sound = "step_planks" if drowned else \
		"step_stone" if cave or volcano else "step_leaves"
	practice.reset()
	numbers.clear()
	_counted = 0
	_crits_counted = 0
	touch.dash_unlocked = stats.dash
	Practice.label_powers(touch, stats)


## Call when coming back to the camp from another screen.
func resume() -> void:
	_was_interacting = true
	_power_was_pressed = true
	_power2_was_pressed = true
	_power3_was_pressed = true
	touch.reset()


func is_near_old_man() -> bool:
	return player_position.distance_to(old_man_at()) <= TALK_DISTANCE


func old_man_at() -> Vector2:
	return DOCK_OLD_MAN if drowned else OLD_MAN


func doorway() -> Rect2:
	return DOCK_DOORWAY if drowned else DOORWAY


## The nearest place to stand: the clearing, or on the water's edge the dock and
## the landing.
func _on_land(point: Vector2) -> Vector2:
	if not drowned:
		var inner := BOUNDS.grow(-PLAYER_RADIUS)
		return point.clamp(inner.position, inner.end)
	var best := point.clamp(DOCK_WALK.position, DOCK_WALK.end)
	var other := point.clamp(LANDING_WALK.position, LANDING_WALK.end)
	return best if best.distance_to(point) <= other.distance_to(point) else other


func lore() -> String:
	if has_core:
		return CORE_LORE
	if drowned:
		return DROWNED_LATER_LORE if returned else DROWNED_LORE
	if cave:
		return CAVE_LATER_LORE if returned else CAVE_LORE
	if volcano:
		return VOLCANO_LATER_LORE if returned else VOLCANO_LORE
	if forest:
		return FOREST_LATER_LORE if returned else FOREST_LORE
	return LATER_LORE if returned else FIRST_LORE


## A click or a tap (touches arrive as mouse clicks too).
func click(at: Vector2) -> void:
	var moved := old_man_at() - OLD_MAN
	if OLD_MAN_AREA.has_point(at - moved) or (is_near_old_man() and BUBBLE.has_point(at - moved)):
		shop_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click(event.position)


func _process(delta: float) -> void:
	var direction := (_read_direction() + touch.direction()).limit_length(1.0)
	var held := KeyBindings.is_pressed("attack")
	var interacting: bool = held or touch.is_attacking() or KeyBindings.is_pressed("power") \
		or Input.is_physical_key_pressed(KEY_ENTER)
	var tapped := touch.take_action_tap()
	if tapped:
		_was_interacting = false
		interacting = true
	var attacking := practice.attack_pressed(held, tapped)
	var power := KeyBindings.is_pressed("power")
	if touch.take_power() or (power and not _power_was_pressed):
		use_power()
	_power_was_pressed = power
	var power2 := KeyBindings.is_pressed("power2")
	if touch.take_power2() or (power2 and not _power2_was_pressed):
		use_power(1)
	_power2_was_pressed = power2
	var power3 := KeyBindings.is_pressed("power3")
	if touch.take_power3() or (power3 and not _power3_was_pressed):
		use_power(2)
	_power3_was_pressed = power3
	step(delta, direction, interacting, attacking,
		touch.take_dash() or KeyBindings.is_pressed("roll"))


## Near the old man the power key talks to him instead.
func use_power(slot: int = 0) -> void:
	# Only the first power's key doubles as the talk key.
	if slot > 0 or not is_near_old_man():
		practice.use_power(slot)


## One tick, independent of the Input singleton.
func step(delta: float, direction: Vector2, interacting: bool, attacking: bool = false,
		rolling: bool = false) -> void:
	anim_time += delta
	_practise(delta, direction, attacking and not is_near_old_man(), rolling)

	var near := is_near_old_man()
	touch.action_label = "TALK" if near else "ATTACK"
	var pressed := interacting and not _was_interacting
	_was_interacting = interacting
	queue_redraw()

	if pressed and near:
		shop_requested.emit()
	elif doorway().has_point(player_position) and not _entered:
		_entered = true
		temple_entered.emit()


## Moving, rolling and hitting the dummy follow the fight's rules.
func _practise(delta: float, direction: Vector2, attacking: bool, rolling: bool) -> void:
	practice.stats.speed = move_speed
	practice.player_position = player_position
	practice.step(delta, direction, attacking, rolling)
	player_position = _on_land(practice.player_position)
	if direction != Vector2.ZERO or attacking:
		facing = practice.facing
	stride = practice.stride

	for number in numbers:
		number.age += delta
	numbers = numbers.filter(func(n: Dictionary) -> bool: return n.age < NUMBER_TIME)
	if practice.damage_dealt > _counted:
		numbers.append({"amount": practice.damage_dealt - _counted, "age": 0.0,
			"crit": practice.crits > _crits_counted})
		_counted = practice.damage_dealt
	_crits_counted = practice.crits

	touch.ready_fraction = practice.touch.ready_fraction
	touch.dash_ready = practice.touch.dash_ready
	touch.in_range = not practice.reach_target().is_empty()
	touch.dash_count = practice.touch.dash_count
	touch.dash_fraction = practice.touch.dash_fraction
	touch.power_ready = practice.touch.power_ready
	touch.power_fraction = practice.touch.power_fraction
	touch.power_count = practice.touch.power_count
	touch.power2_ready = practice.touch.power2_ready
	touch.power2_fraction = practice.touch.power2_fraction
	touch.power2_count = practice.touch.power2_count
	touch.power3_ready = practice.touch.power3_ready
	touch.power3_fraction = practice.touch.power3_fraction
	touch.power3_count = practice.touch.power3_count
	touch.queue_redraw()


func _read_direction() -> Vector2:
	var direction := Vector2.ZERO
	if KeyBindings.is_pressed("left"):
		direction.x -= 1
	if KeyBindings.is_pressed("right"):
		direction.x += 1
	if KeyBindings.is_pressed("up"):
		direction.y -= 1
	if KeyBindings.is_pressed("down"):
		direction.y += 1
	return direction + KeyBindings.stick()


func _draw() -> void:
	if drowned:
		Art.drowned_camp(self)
	elif volcano:
		Art.volcano_camp(self, anim_time)
	elif forest:
		Art.forest_camp(self)
	elif cave:
		Art.cave_camp(self, anim_time)
	else:
		Art.camp(self, anim_time)
	if not drowned:
		Art.campfire(self, CAMPFIRE, anim_time)
	Art.old_man(self, old_man_at(), anim_time)
	_draw_practice()

	Art.abilities(self, touch.abilities(), Practice.ABILITIES_AT)
	if is_near_old_man():
		_draw_bubble()


func _draw_practice() -> void:
	for fire in practice.fires:
		Art.flame(self, fire.pos, anim_time)
	for effect in practice.effects:
		if effect.kind == "slam":
			Art.slam_burst(self, effect.from, effect.age / Practice.EFFECT_TIME.slam)
	var whipped := practice.effect_progress("whip")
	var shake := signf(sin(anim_time * 60.0)) * 3.0 if whipped >= 0.0 else 0.0
	Art.dummy(self, practice.dummy_at, shake)
	var tint := Color(1, 1, 1, 0.45 if practice.dash_time > 0.0 else 1.0)
	Art.explorer(self, player_position, facing, stride, tint)
	if practice.holds_bow():
		Art.bow(self, player_position + Vector2(14 * facing, -4), facing)
	for ghost in practice.spirits:
		Art.decoy(self, ghost, facing)
	for effect in practice.effects:
		var progress: float = effect.age / Practice.EFFECT_TIME[effect.kind]
		if effect.kind == "whip" and effect.get("bow", false):
			Art.arrow(self, player_position + Vector2(14 * facing, -4), effect.to, progress)
		elif effect.kind == "whip":
			Art.whip(self, player_position + Vector2(9 * facing, -4), effect.to, progress)
		elif effect.kind == "strike":
			Art.strike(self, effect.from, progress)
		elif effect.kind == "crit":
			Art.crit(self, effect.from, progress)
		elif effect.kind == "bolt":
			Art.bolt(self, effect.from, effect.to, progress)
		elif effect.kind in Practice.POWER_EFFECTS:
			Art.power(self, effect.kind, effect.from, progress)
	var reached := practice.reach_target()
	if not reached.is_empty():
		Art.reach_marker(self, reached.pos, reached.radius,
			practice.attack_cooldown == 0.0, anim_time)
	for number in numbers:
		_draw_text(str(number.amount),
			practice.dummy_at + Vector2(0, -40 - 40 * number.age / NUMBER_TIME),
			28 if number.crit else 20)
	# The dummy wears its effects under its feet.
	var worn := practice.boss_effects()
	Art.effects(self, worn, practice.dummy_at + Vector2(3 - worn.size() * 24, 38))


func _draw_bubble() -> void:
	# The bubble follows him to wherever he sits.
	draw_set_transform(old_man_at() - OLD_MAN)
	var paper := Color(0.93, 0.88, 0.72)
	draw_rect(BUBBLE, paper)
	draw_colored_polygon(PackedVector2Array([Vector2(288, 270), Vector2(312, 270),
		Vector2(300, 282)]), paper)
	_draw_plain(lore(), Vector2(300, 204), 16, Color(0.15, 0.1, 0.05))
	draw_rect(CTA, Color(0.45, 0.27, 0.13))
	_draw_plain("Open skill tree", CTA.get_center() + Vector2(0, 6), 16, paper)
	draw_set_transform(Vector2.ZERO)


func _draw_plain(text: String, center: Vector2, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, center - Vector2(300, 0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 600, size, color)


func _draw_text(text: String, center: Vector2, size: int) -> void:
	draw_string_outline(ThemeDB.fallback_font, center - Vector2(300, 0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 600, size, 4, Color.BLACK)
	draw_string(ThemeDB.fallback_font, center - Vector2(300, 0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 600, size)
