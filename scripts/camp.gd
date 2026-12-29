extends Node2D
## The safe clearing outside the temple. Talk to the old man for the skill tree,
## walk into the doorway to fight the guardian.

signal shop_requested
signal temple_entered

const Art := preload("res://scripts/art.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")

const BOUNDS := Rect2(30, 215, 900, 295)
const PLAYER_RADIUS := 14.0
const PLAYER_SPEED := 220.0
const SPAWN := Vector2(480, 420)
const OLD_MAN := Vector2(300, 320)
const CAMPFIRE := Vector2(375, 345)
const TALK_DISTANCE := 70.0
const DOORWAY := Rect2(715, 215, 70, 30)
const GREETING := "The guardian cannot be beaten... not yet."
const AFTER_FIGHT := "You live! Bring me relics, I will teach you."

## Set these before adding the camp to the tree.
var relics := 0
var summary := ""
var move_speed := PLAYER_SPEED

var touch: TouchControls
var player_position := SPAWN
var talking := false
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
	talking = false
	_was_interacting = true
	touch.reset()


func is_near_old_man() -> bool:
	return player_position.distance_to(OLD_MAN) <= TALK_DISTANCE


func dialogue() -> String:
	return GREETING if summary == "" else AFTER_FIGHT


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
	talking = talking and near
	touch.action_shown = near
	var pressed := interacting and not _was_interacting
	_was_interacting = interacting
	queue_redraw()

	if pressed and near:
		if talking:
			shop_requested.emit()
		else:
			talking = true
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
	Art.camp(self, anim_time)
	Art.campfire(self, CAMPFIRE, anim_time)
	Art.old_man(self, OLD_MAN, anim_time)
	Art.explorer(self, player_position, facing, stride, Color.WHITE)

	_draw_text("Relics: %d" % relics, Vector2(160, 30), 20)
	if summary != "":
		_draw_text(summary, Vector2(400, 525), 18)
	if talking:
		draw_rect(Rect2(90, 214, 420, 58), Color(0.05, 0.04, 0.02, 0.85))
		_draw_text(dialogue(), OLD_MAN + Vector2(0, -82), 17)
		_draw_text("Talk again to learn skills", OLD_MAN + Vector2(0, -58), 14)
	elif is_near_old_man():
		_draw_text("E / Space: talk", OLD_MAN + Vector2(0, -52), 16)


func _draw_text(text: String, center: Vector2, size: int) -> void:
	draw_string_outline(ThemeDB.fallback_font, center - Vector2(300, 0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 600, size, 4, Color.BLACK)
	draw_string(ThemeDB.fallback_font, center - Vector2(300, 0), text,
		HORIZONTAL_ALIGNMENT_CENTER, 600, size)
