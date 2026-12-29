extends Node2D
## The safe clearing outside the temple. Talk to the old man for the skill tree,
## walk into the doorway to fight the guardian. A dummy takes practice hits.

signal shop_requested
signal temple_entered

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
const CAMPFIRE := Vector2(375, 345)
const TALK_DISTANCE := 70.0
const DOORWAY := Rect2(715, 215, 70, 30)
## The old man, and his speech bubble above him: clicking either opens the tree.
const OLD_MAN_AREA := Rect2(272, 280, 56, 72)
const BUBBLE := Rect2(110, 170, 380, 100)
const CTA := Rect2(225, 232, 150, 30)
const FIRST_LORE := "That idol was not carved to keep you out..."
const LATER_LORE := "Every blow you land wakes the old magic."
const FOREST_LORE := "I knew her, before the forest took her."
const FOREST_LATER_LORE := "She still sings when she thinks none hear."
const CORE_LORE := "That core... let me wake its power."
## How long a damage number floats above the dummy.
const NUMBER_TIME := 0.8
## Baseline of the relic count, in the top left corner.
const RELICS_AT := Vector2(8, 22)

## Set these before adding the camp to the tree.
var relics := 0
## The second floor: a haunted forest.
var forest := false
## The guardian's core has not been spent yet.
var has_core := false
var summary := ""
var move_speed := PLAYER_SPEED
## The player's fighting stats, tried out on the dummy.
var stats: Dictionary = SkillTree.new().stats()

var practice: Practice
## Damage numbers: {amount, age}.
var numbers: Array[Dictionary] = []
var _counted := 0
var _power_was_pressed := true

var touch: TouchControls
var player_position := SPAWN
var facing := -1.0
var stride := 0.0
var anim_time := 0.0
## Starts true so that a key still held from the previous screen does nothing.
var _was_interacting := true
var _entered := false


func _ready() -> void:
	touch = TouchControls.new()
	add_child(touch)
	practice = Practice.new()
	add_child(practice)
	set_stats(stats)


## Call again after buying upgrades.
func set_stats(new_stats: Dictionary) -> void:
	stats = new_stats
	practice.stats = stats.duplicate()
	practice.reset()
	numbers.clear()
	_counted = 0
	touch.dash_unlocked = stats.dash
	touch.power_label = Practice.POWER_NAMES.get(stats.core, "")


## Call when coming back to the camp from another screen.
func resume() -> void:
	_was_interacting = true
	touch.reset()


func is_near_old_man() -> bool:
	return player_position.distance_to(OLD_MAN) <= TALK_DISTANCE


func lore() -> String:
	if has_core:
		return CORE_LORE
	if forest:
		return FOREST_LORE if summary == "" else FOREST_LATER_LORE
	return FIRST_LORE if summary == "" else LATER_LORE


## A click or a tap (touches arrive as mouse clicks too).
func click(at: Vector2) -> void:
	if OLD_MAN_AREA.has_point(at) or (is_near_old_man() and BUBBLE.has_point(at)):
		shop_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click(event.position)


func _process(delta: float) -> void:
	var direction := (_read_direction() + touch.direction()).limit_length(1.0)
	var attacking: bool = touch.is_attacking() or KeyBindings.is_pressed("attack")
	var interacting: bool = attacking or KeyBindings.is_pressed("power") \
		or Input.is_physical_key_pressed(KEY_ENTER)
	if touch.take_action_tap():
		_was_interacting = false
		interacting = true
		attacking = true
	var power := KeyBindings.is_pressed("power")
	if touch.take_power() or (power and not _power_was_pressed):
		use_power()
	_power_was_pressed = power
	step(delta, direction, interacting, attacking,
		touch.take_dash() or KeyBindings.is_pressed("roll"))


## Near the old man the power key talks to him instead.
func use_power() -> void:
	if not is_near_old_man():
		practice.use_power()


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
	elif DOORWAY.has_point(player_position) and not _entered:
		_entered = true
		temple_entered.emit()


## Moving, rolling and hitting the dummy follow the fight's rules.
func _practise(delta: float, direction: Vector2, attacking: bool, rolling: bool) -> void:
	practice.stats.speed = move_speed
	practice.player_position = player_position
	practice.step(delta, direction, attacking, rolling)
	var inner := BOUNDS.grow(-PLAYER_RADIUS)
	player_position = practice.player_position.clamp(inner.position, inner.end)
	if direction != Vector2.ZERO or attacking:
		facing = practice.facing
	stride = practice.stride

	for number in numbers:
		number.age += delta
	numbers = numbers.filter(func(n: Dictionary) -> bool: return n.age < NUMBER_TIME)
	if practice.damage_dealt > _counted:
		numbers.append({"amount": practice.damage_dealt - _counted, "age": 0.0})
		_counted = practice.damage_dealt

	touch.ready_fraction = practice.touch.ready_fraction
	touch.dash_ready = practice.touch.dash_ready
	touch.dash_count = practice.touch.dash_count
	touch.dash_fraction = practice.touch.dash_fraction
	touch.power_ready = practice.touch.power_ready
	touch.power_fraction = practice.touch.power_fraction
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
	return direction


func _draw() -> void:
	if forest:
		Art.forest_camp(self)
	else:
		Art.camp(self, anim_time)
	Art.campfire(self, CAMPFIRE, anim_time)
	Art.old_man(self, OLD_MAN, anim_time)
	_draw_practice()

	_draw_relics()
	Art.abilities(self, touch.abilities(), Practice.ABILITIES_AT)
	if summary != "":
		_draw_text(summary, Vector2(400, 525), 18)
	if is_near_old_man():
		_draw_bubble()


## Left aligned, so that it stays in the corner however large it grows.
func _draw_relics() -> void:
	var text := "Relics: %d" % relics
	draw_string_outline(ThemeDB.fallback_font, RELICS_AT, text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 4, Color.BLACK)
	draw_string(ThemeDB.fallback_font, RELICS_AT, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)


func _draw_practice() -> void:
	for fire in practice.fires:
		Art.flame(self, fire.pos, anim_time)
	for effect in practice.effects:
		if effect.kind == "slam":
			Art.slam_burst(self, effect.from, effect.age / Practice.EFFECT_TIME.slam)
	var whipped := practice.effect_progress("whip")
	var shake := signf(sin(anim_time * 60.0)) * 3.0 if whipped >= 0.0 else 0.0
	Art.dummy(self, Practice.DUMMY_AT, shake)
	var tint := Color(1, 1, 1, 0.45 if practice.dash_time > 0.0 else 1.0)
	Art.explorer(self, player_position, facing, stride, tint)
	if not practice.spirit.is_empty():
		Art.explorer(self, practice.spirit.pos, facing, 0.0, Color(0.5, 0.9, 1.0, 0.6))
	for effect in practice.effects:
		var progress: float = effect.age / Practice.EFFECT_TIME[effect.kind]
		if effect.kind == "whip":
			Art.whip(self, player_position + Vector2(9 * facing, -4), effect.to, progress)
		elif effect.kind == "strike":
			Art.strike(self, effect.from, progress)
	for number in numbers:
		_draw_text(str(number.amount),
			Practice.DUMMY_AT + Vector2(0, -40 - 40 * number.age / NUMBER_TIME), 20)
	if stats.core == "ember" and practice.stacks > 0:
		_draw_text("Burn x%d" % practice.stacks, Practice.DUMMY_AT + Vector2(0, 52), 14)


func _draw_bubble() -> void:
	var paper := Color(0.93, 0.88, 0.72)
	draw_rect(BUBBLE, paper)
	draw_colored_polygon(PackedVector2Array([Vector2(288, 270), Vector2(312, 270),
		Vector2(300, 282)]), paper)
	_draw_plain(lore(), Vector2(300, 204), 16, Color(0.15, 0.1, 0.05))
	draw_rect(CTA, Color(0.45, 0.27, 0.13))
	_draw_plain("Open skill tree", CTA.get_center() + Vector2(0, 6), 16, paper)


func _draw_plain(text: String, center: Vector2, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, center - Vector2(300, 0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 600, size, color)


func _draw_text(text: String, center: Vector2, size: int) -> void:
	draw_string_outline(ThemeDB.fallback_font, center - Vector2(300, 0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 600, size, 4, Color.BLACK)
	draw_string(ThemeDB.fallback_font, center - Vector2(300, 0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 600, size)
