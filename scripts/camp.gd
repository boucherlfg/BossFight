extends Node2D
## The safe clearing outside the temple. Talk to the old man for the skill tree,
## walk into the doorway to fight the guardian.

signal shop_requested
signal temple_entered

const Art := preload("res://scripts/art.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")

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

## Set these before adding the camp to the tree.
var relics := 0
## The second floor: a haunted forest.
var forest := false
## The guardian's core has not been spent yet.
var has_core := false
var summary := ""
var move_speed := PLAYER_SPEED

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
	touch.action_label = "TALK"
	touch.action_shown = false
	touch.give_up_shown = false
	add_child(touch)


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
	var interacting := touch.is_attacking()
	for key: Key in [KEY_E, KEY_SPACE, KEY_ENTER]:
		interacting = interacting or Input.is_physical_key_pressed(key)
	if touch.take_action_tap():
		_was_interacting = false
		interacting = true
	step(delta, direction, interacting)


## One tick, independent of the Input singleton.
func step(delta: float, direction: Vector2, interacting: bool) -> void:
	anim_time += delta
	var velocity := direction.limit_length(1.0) * move_speed
	var inner := BOUNDS.grow(-PLAYER_RADIUS)
	player_position = (player_position + velocity * delta).clamp(inner.position, inner.end)
	if velocity.x != 0.0:
		facing = signf(velocity.x)
	stride = stride + delta * 16.0 if velocity != Vector2.ZERO else 0.0

	var near := is_near_old_man()
	touch.action_shown = near
	var pressed := interacting and not _was_interacting
	_was_interacting = interacting
	queue_redraw()

	if pressed and near:
		shop_requested.emit()
	elif DOORWAY.has_point(player_position) and not _entered:
		_entered = true
		temple_entered.emit()


func _read_direction() -> Vector2:
	var direction := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		direction.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		direction.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		direction.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		direction.y += 1
	return direction


func _draw() -> void:
	if forest:
		Art.forest_camp(self)
	else:
		Art.camp(self, anim_time)
	Art.campfire(self, CAMPFIRE, anim_time)
	Art.old_man(self, OLD_MAN, anim_time)
	Art.explorer(self, player_position, facing, stride, Color.WHITE)

	_draw_text("Relics: %d" % relics, Vector2(160, 30), 20)
	if summary != "":
		_draw_text(summary, Vector2(400, 525), 18)
	if is_near_old_man():
		_draw_bubble()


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
