extends RefCounted
## Jungle temple pixel art. The sprites are made by tools/make_sprites.py and
## shown SCALE times larger. Animations are horizontal strips.

const SCALE := 3.0

const BACKGROUND := preload("res://assets/background.png")
const EXPLORER := preload("res://assets/explorer.png")
const GUARDIAN := preload("res://assets/guardian.png")
const FIST := preload("res://assets/fist.png")
const BOULDER := preload("res://assets/boulder.png")
const DUST := preload("res://assets/dust.png")
const SLAM := preload("res://assets/slam.png")
const DEBRIS := preload("res://assets/debris.png")
const SPARK := preload("res://assets/spark.png")
const TORCH := preload("res://assets/torch.png")

const CAMP := preload("res://assets/camp.png")
const OLD_MAN := preload("res://assets/old_man.png")
const CAMPFIRE := preload("res://assets/campfire.png")

const HOLLOW_TREE := preload("res://assets/hollow_tree.png")
const GHOST := preload("res://assets/ghost.png")
const LANTERN := preload("res://assets/lantern.png")
const THORNS := preload("res://assets/thorns.png")
const CORE := preload("res://assets/core.png")
const FOREST_ARENA := preload("res://assets/forest_arena.png")
const FOREST_CAMP := preload("res://assets/forest_camp.png")

const TORCHES: Array[Vector2] = [
	Vector2(30, 66), Vector2(930, 66), Vector2(30, 492), Vector2(930, 492),
]


static func temple(canvas: CanvasItem, time: float) -> void:
	canvas.draw_texture_rect(BACKGROUND, Rect2(0, 0, 960, 540), false)
	for i in TORCHES.size():
		var frame := int(time * 9.0 + i) % 4
		canvas.draw_circle(TORCHES[i], 34 + frame % 2 * 4, Color(1.0, 0.6, 0.2, 0.09))
		_sprite(canvas, TORCH, 4, frame, TORCHES[i])


static func camp(canvas: CanvasItem, time: float) -> void:
	canvas.draw_texture_rect(CAMP, Rect2(0, 0, 960, 540), false)
	for x: float in [690.0, 810.0]:
		_sprite(canvas, TORCH, 4, int(time * 9.0 + x) % 4, Vector2(x, 195))


static func forest(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(FOREST_ARENA, Rect2(0, 0, 960, 540), false)


static func forest_camp(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(FOREST_CAMP, Rect2(0, 0, 960, 540), false)


static func hollow_tree(canvas: CanvasItem, at: Vector2, tint: Color) -> void:
	_shadow(canvas, at + Vector2(0, 66), 60)
	_sprite(canvas, HOLLOW_TREE, 1, 0, at + Vector2(0, -12), tint)


static func ghost(canvas: CanvasItem, at: Vector2, time: float, tint: Color) -> void:
	_shadow(canvas, at + Vector2(0, 46), 24)
	var bob := Vector2(0, sin(time * 3.0) * 6.0)
	_sprite(canvas, GHOST, 2, int(time * 4.0) % 2, at + bob, tint)


static func lantern(canvas: CanvasItem, at: Vector2) -> void:
	_sprite(canvas, LANTERN, 1, 0, at)


static func thorns(canvas: CanvasItem, at: Vector2) -> void:
	_sprite(canvas, THORNS, 1, 0, at)


static func flame(canvas: CanvasItem, at: Vector2, time: float) -> void:
	_sprite(canvas, TORCH, 4, int(time * 9.0 + at.x) % 4, at)


static func core(canvas: CanvasItem, at: Vector2) -> void:
	_sprite(canvas, CORE, 2, int(Time.get_ticks_msec() / 250) % 2, at)


## A stone door standing open on a dark forest.
static func door(canvas: CanvasItem, at: Vector2) -> void:
	canvas.draw_rect(Rect2(at - Vector2(90, 150), Vector2(180, 250)), Color(0.45, 0.47, 0.4))
	canvas.draw_rect(Rect2(at - Vector2(66, 126), Vector2(132, 226)), Color(0.12, 0.12, 0.2))
	_sprite(canvas, HOLLOW_TREE, 1, 0, at + Vector2(0, 10), Color(0.5, 0.5, 0.7))


static func old_man(canvas: CanvasItem, at: Vector2, time: float) -> void:
	_shadow(canvas, at + Vector2(0, 24), 16)
	_sprite(canvas, OLD_MAN, 2, int(time * 1.5) % 2, at + Vector2(0, -6))


static func campfire(canvas: CanvasItem, at: Vector2, time: float) -> void:
	canvas.draw_circle(at, 70 + sin(time * 9.0) * 4, Color(1.0, 0.6, 0.2, 0.1))
	_sprite(canvas, CAMPFIRE, 4, int(time * 8.0) % 4, at)


static func explorer(canvas: CanvasItem, at: Vector2, facing: float, stride: float,
		tint: Color) -> void:
	_shadow(canvas, at + Vector2(0, 15), 14)
	var frame := int(stride * 0.5) % 4
	_sprite(canvas, EXPLORER, 4, frame, at + Vector2(0, -12), tint, facing < 0)


## Whip from the explorer's hand to the target. progress goes from 0 to 1.
static func whip(canvas: CanvasItem, hand: Vector2, target: Vector2, progress: float) -> void:
	var tip := hand.lerp(target, minf(progress * 2.0, 1.0))
	var side := hand.direction_to(target).orthogonal() * 40.0 * (1.0 - progress)
	var length := int(hand.distance_to(tip) / SCALE) + 2
	for i in length + 1:
		var t := float(i) / length
		var point := (hand.lerp(tip, t) + side * sin(t * PI)).snappedf(SCALE)
		var color := Color(0.66, 0.45, 0.2) if i % 4 < 3 else Color(0.35, 0.2, 0.08)
		canvas.draw_rect(Rect2(point, Vector2(SCALE, SCALE)), color)
	if progress >= 0.5:
		_sprite(canvas, SPARK, 3, _frame_at((progress - 0.5) * 2.0, 3), tip)


static func strike(canvas: CanvasItem, at: Vector2, progress: float) -> void:
	_sprite(canvas, SPARK, 3, _frame_at(progress, 3), at)


## The stone idol. raise lifts its fists (0 to 1) before it strikes.
static func guardian(canvas: CanvasItem, at: Vector2, radius: float, raise: float,
		enraged: bool, flash: float, time: float) -> void:
	_shadow(canvas, at + Vector2(0, radius * 0.95), radius)
	var shake := Vector2(signf(sin(time * 60.0)) * SCALE if raise > 0.4 else 0.0, 0)
	var frame := (2 if enraged else 0) + (1 if raise > 0.0 else 0)
	_sprite(canvas, GUARDIAN, 5, frame, at + shake)
	if flash > 0.0:
		_sprite(canvas, GUARDIAN, 5, 4, at + shake, Color(1, 1, 1, flash))
	for side: float in [-1.0, 1.0]:
		var fist_at := at + Vector2(side * (radius + 14), 18 - 45 * raise)
		_sprite(canvas, FIST, 1, 0, fist_at, Color.WHITE, side > 0)


static func slam_burst(canvas: CanvasItem, at: Vector2, progress: float) -> void:
	_sprite(canvas, SLAM, 6, _frame_at(progress, 6), at)


static func dust(canvas: CanvasItem, at: Vector2, progress: float) -> void:
	_sprite(canvas, DUST, 4, _frame_at(progress, 4), at)


static func boulder(canvas: CanvasItem, at: Vector2, time: float) -> void:
	_sprite(canvas, BOULDER, 4, int(time * 14.0) % 4, at)


## Rocks flying out where a boulder landed.
static func debris(canvas: CanvasItem, at: Vector2, progress: float) -> void:
	_sprite(canvas, DEBRIS, 6, _frame_at(progress, 6), at)


static func _frame_at(progress: float, count: int) -> int:
	return clampi(int(progress * count), 0, count - 1)


## Draws one frame of a strip, centered on a point and snapped to the pixel grid.
static func _sprite(canvas: CanvasItem, texture: Texture2D, frames: int, frame: int,
		center: Vector2, tint := Color.WHITE, mirrored := false) -> void:
	var size := Vector2(texture.get_width() / float(frames), texture.get_height())
	var region := Rect2(Vector2(size.x * frame, 0), size)
	var corner := (-size * SCALE / 2).snappedf(SCALE)
	canvas.draw_set_transform(center.snappedf(SCALE), 0.0, Vector2(-1 if mirrored else 1, 1))
	canvas.draw_texture_rect_region(texture, Rect2(corner, size * SCALE), region, tint)
	canvas.draw_set_transform(Vector2.ZERO)


static func _shadow(canvas: CanvasItem, at: Vector2, radius: float) -> void:
	canvas.draw_set_transform(at, 0.0, Vector2(1.0, 0.4))
	canvas.draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.35))
	canvas.draw_set_transform(Vector2.ZERO)
