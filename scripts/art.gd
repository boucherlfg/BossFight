extends RefCounted
## Jungle temple drawing routines. Everything is drawn in code.

const SKIN := Color(0.87, 0.67, 0.49)
const LEATHER := Color(0.45, 0.27, 0.13)
const HAT := Color(0.36, 0.22, 0.11)
const TROUSERS := Color(0.55, 0.47, 0.3)
const STONE := Color(0.47, 0.49, 0.42)
const STONE_DARK := Color(0.30, 0.32, 0.27)
const STONE_LIGHT := Color(0.60, 0.62, 0.52)
const MOSS := Color(0.27, 0.45, 0.18)
const GOLD := Color(0.87, 0.69, 0.22)
const LEAF := Color(0.13, 0.36, 0.17)
const LEAF_LIGHT := Color(0.22, 0.50, 0.22)


## Jungle around a mossy stone floor lit by torches.
static func temple(canvas: CanvasItem, floor_rect: Rect2, time: float) -> void:
	canvas.draw_rect(Rect2(0, 0, 960, 540), Color(0.05, 0.13, 0.08))
	canvas.draw_rect(floor_rect, Color(0.19, 0.18, 0.13))
	var tile := Vector2(floor_rect.size.x / 12.0, floor_rect.size.y / 6.0)
	for column in 12:
		for row in 6:
			var seed_value := hash(Vector2i(column, row))
			var shade := 0.9 + 0.04 * (seed_value % 6)
			var at := floor_rect.position + tile * Vector2(column, row)
			canvas.draw_rect(Rect2(at + Vector2(2, 2), tile - Vector2(4, 4)),
				Color(0.24 * shade, 0.23 * shade, 0.17 * shade))
			if seed_value % 5 == 0:
				canvas.draw_circle(at + tile * Vector2(0.2, 0.8), 7, Color(MOSS, 0.5))
				canvas.draw_circle(at + tile * Vector2(0.3, 0.85), 5, Color(MOSS, 0.4))
			if seed_value % 7 == 0:
				canvas.draw_polyline(PackedVector2Array([at + tile * Vector2(0.6, 0.1),
					at + tile * Vector2(0.5, 0.4), at + tile * Vector2(0.7, 0.6)]),
					Color(0.1, 0.1, 0.07), 1.5)

	# Sun emblem carved in the middle of the floor.
	var center := floor_rect.get_center()
	var carving := Color(0.45, 0.38, 0.18, 0.35)
	canvas.draw_arc(center, 90, 0, TAU, 48, carving, 4)
	canvas.draw_arc(center, 55, 0, TAU, 32, carving, 3)
	for i in 12:
		var ray := Vector2.from_angle(TAU * i / 12.0)
		canvas.draw_line(center + ray * 60, center + ray * 85, carving, 3)

	canvas.draw_rect(floor_rect.grow(3), STONE_DARK, false, 6)
	for i in 25:
		var x := floor_rect.position.x + i * floor_rect.size.x / 24.0
		_leaves(canvas, Vector2(x, floor_rect.end.y + 12), i)
	for i in 10:
		var y := floor_rect.position.y + i * floor_rect.size.y / 9.0
		_leaves(canvas, Vector2(floor_rect.position.x - 12, y), i + 3)
		_leaves(canvas, Vector2(floor_rect.end.x + 12, y), i + 5)
	for x: float in [floor_rect.position.x + 6, floor_rect.end.x - 6]:
		for y: float in [floor_rect.position.y + 10, floor_rect.end.y - 10]:
			_torch(canvas, Vector2(x, y), time + x + y)


static func explorer(canvas: CanvasItem, at: Vector2, facing: float, stride: float,
		tint: Color) -> void:
	_shadow(canvas, at + Vector2(0, 14), 14)
	var step := sin(stride) * 4.0
	canvas.draw_line(at + Vector2(-5, 4), at + Vector2(-5, 15 + step), TROUSERS * tint, 6)
	canvas.draw_line(at + Vector2(5, 4), at + Vector2(5, 15 - step), TROUSERS * tint, 6)
	canvas.draw_rect(Rect2(at + Vector2(-9, -8), Vector2(18, 16)), LEATHER * tint)
	canvas.draw_rect(Rect2(at + Vector2(-3, -8), Vector2(6, 12)), Color(0.85, 0.8, 0.62) * tint)
	canvas.draw_line(at + Vector2(-8 * facing, -8), at + Vector2(8 * facing, 6),
		Color(0.2, 0.12, 0.05) * tint, 2.5)
	canvas.draw_rect(Rect2(at + Vector2(8 * facing - 4, 3), Vector2(9, 8)),
		Color(0.6, 0.45, 0.22) * tint)
	var head := at + Vector2(0, -14)
	canvas.draw_circle(head, 7, SKIN * tint)
	canvas.draw_circle(head + Vector2(3 * facing, -1), 1.3, Color(0.1, 0.08, 0.05) * tint)
	_ellipse(canvas, head + Vector2(0, -5), Vector2(14, 4), HAT * tint)
	canvas.draw_rect(Rect2(head + Vector2(-7, -13), Vector2(14, 8)), HAT * tint)
	canvas.draw_rect(Rect2(head + Vector2(-7, -8), Vector2(14, 2)), Color(0.15, 0.09, 0.04) * tint)


## Whip from the explorer's hand to the target. progress goes from 0 to 1.
static func whip(canvas: CanvasItem, hand: Vector2, target: Vector2, progress: float) -> void:
	var reach := minf(progress * 2.0, 1.0)
	var tip := hand.lerp(target, reach)
	var side := hand.direction_to(target).orthogonal() * 40.0 * (1.0 - progress)
	var points := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		points.append(hand.lerp(tip, t) + side * sin(t * PI))
	canvas.draw_polyline(points, Color(0.62, 0.42, 0.2), 3)
	if progress >= 0.5:
		var spark := Color(1.0, 0.95, 0.7, 1.0 - progress)
		for i in 8:
			var ray := Vector2.from_angle(TAU * i / 8.0)
			canvas.draw_line(tip + ray * 4, tip + ray * (8 + 14 * progress), spark, 2)


## The stone idol. raise lifts its fists (0 to 1) before it strikes.
static func guardian(canvas: CanvasItem, at: Vector2, radius: float, raise: float,
		enraged: bool, flash: float, time: float) -> void:
	_shadow(canvas, at + Vector2(0, radius * 0.8), radius)
	var shake := Vector2(sin(time * 60.0), 0) * 2.0 * raise
	var body := at + shake
	var stone := STONE.lerp(Color.WHITE, flash)
	var points := PackedVector2Array()
	for i in 8:
		points.append(body + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * radius)
	canvas.draw_colored_polygon(points, stone)
	points.append(points[0])
	canvas.draw_polyline(points, STONE_DARK, 3)

	canvas.draw_rect(Rect2(body + Vector2(-24, -34), Vector2(48, 9)), GOLD)
	for i in 5:
		canvas.draw_rect(Rect2(body + Vector2(-22 + i * 10, -44 + absi(i - 2) * 3), Vector2(6, 11)), GOLD)
	canvas.draw_rect(Rect2(body + Vector2(-23, -18), Vector2(46, 7)), STONE_DARK)
	var eyes := Color(1.0, 0.2, 0.1) if enraged else Color(0.3, 1.0, 0.6)
	for x: float in [-13.0, 13.0]:
		canvas.draw_circle(body + Vector2(x, -6), 8, Color(eyes, 0.25 + 0.25 * raise))
		canvas.draw_circle(body + Vector2(x, -6), 4.5, eyes)
	canvas.draw_rect(Rect2(body + Vector2(-14, 9), Vector2(28, 13)), STONE_DARK)
	for i in 4:
		canvas.draw_rect(Rect2(body + Vector2(-12 + i * 7, 9), Vector2(4, 5)), STONE_LIGHT)
	canvas.draw_circle(body + Vector2(-27, 14), 7, Color(MOSS, 0.8))
	canvas.draw_circle(body + Vector2(22, -27), 6, Color(MOSS, 0.8))

	for side: float in [-1.0, 1.0]:
		var fist := at + Vector2(side * (radius + 8), 12 - 34 * raise)
		canvas.draw_circle(fist, 15, STONE_DARK)
		canvas.draw_circle(fist + Vector2(-2, -2), 12, stone)


## Shockwave, cracks and dust. progress goes from 0 to 1.
static func slam_burst(canvas: CanvasItem, at: Vector2, radius: float, progress: float) -> void:
	var fade := 1.0 - progress
	canvas.draw_arc(at, radius * progress, 0, TAU, 64, Color(1.0, 0.9, 0.6, fade), 10 * fade + 2)
	canvas.draw_arc(at, radius * progress * 0.65, 0, TAU, 48, Color(0.8, 0.7, 0.5, fade), 4)
	for i in 9:
		var ray := Vector2.from_angle(TAU * i / 9.0 + 0.3)
		var bend := ray.orthogonal() * 8.0
		canvas.draw_polyline(PackedVector2Array([at + ray * 30, at + ray * radius * 0.6 + bend,
			at + ray * radius * 0.95]), Color(0.05, 0.04, 0.02, fade), 3)
		dust(canvas, at + ray * radius * progress, 1.0 - fade, 10)


static func dust(canvas: CanvasItem, at: Vector2, progress: float, size: float) -> void:
	var color := Color(0.66, 0.58, 0.42, 0.6 * (1.0 - progress))
	for i in 3:
		var drift := Vector2.from_angle(TAU * i / 3.0 + 0.5) * size * progress
		canvas.draw_circle(at + drift, size * (0.5 + progress * 0.6), color)


static func boulder(canvas: CanvasItem, at: Vector2, radius: float, spin: float) -> void:
	var points := PackedVector2Array()
	for i in 9:
		var bump := 1.0 if i % 2 == 0 else 0.84
		points.append(at + Vector2.from_angle(spin + TAU * i / 9.0) * radius * bump)
	canvas.draw_colored_polygon(points, STONE)
	points.append(points[0])
	canvas.draw_polyline(points, STONE_DARK, 3)
	canvas.draw_circle(at + Vector2.from_angle(spin) * radius * 0.35, radius * 0.18, STONE_DARK)
	canvas.draw_circle(at + Vector2.from_angle(spin + 2.5) * radius * 0.5, radius * 0.15, MOSS)


## Rocks flying out where a boulder landed.
static func debris(canvas: CanvasItem, at: Vector2, radius: float, progress: float) -> void:
	var fade := 1.0 - progress
	canvas.draw_circle(at, radius * (0.5 + 0.5 * progress), Color(0.66, 0.58, 0.42, 0.45 * fade))
	for i in 10:
		var ray := Vector2.from_angle(TAU * i / 10.0)
		var hop := Vector2(0, -sin(progress * PI) * 30.0)
		canvas.draw_circle(at + ray * radius * progress + hop, 8 * fade + 1, Color(STONE_LIGHT, fade))


static func _shadow(canvas: CanvasItem, at: Vector2, radius: float) -> void:
	_ellipse(canvas, at, Vector2(radius, radius * 0.4), Color(0, 0, 0, 0.35))


static func _ellipse(canvas: CanvasItem, at: Vector2, radii: Vector2, color: Color) -> void:
	canvas.draw_set_transform(at, 0.0, Vector2(1.0, radii.y / radii.x))
	canvas.draw_circle(Vector2.ZERO, radii.x, color)
	canvas.draw_set_transform(Vector2.ZERO)


static func _leaves(canvas: CanvasItem, at: Vector2, variant: int) -> void:
	canvas.draw_circle(at, 13 + variant % 3 * 2, LEAF)
	canvas.draw_circle(at + Vector2(9, -5), 8, LEAF_LIGHT if variant % 2 == 0 else LEAF)
	canvas.draw_circle(at + Vector2(-8, 4), 9, LEAF)


static func _torch(canvas: CanvasItem, at: Vector2, time: float) -> void:
	var flicker := sin(time * 11.0) * 2.0 + sin(time * 23.0)
	canvas.draw_circle(at, 34 + flicker * 2, Color(1.0, 0.6, 0.2, 0.09))
	canvas.draw_rect(Rect2(at + Vector2(-3, 0), Vector2(6, 12)), LEATHER)
	canvas.draw_circle(at, 7 + flicker * 0.5, Color(1.0, 0.45, 0.1))
	canvas.draw_circle(at + Vector2(0, 2), 3.5, Color(1.0, 0.85, 0.3))
