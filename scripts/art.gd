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
const DOOR := preload("res://assets/door.png")
const SWEEP := preload("res://assets/sweep.png")
const GOO := preload("res://assets/goo.png")
const BOW := preload("res://assets/bow.png")
const ARROW := preload("res://assets/arrow.png")
const DUMMY := preload("res://assets/dummy.png")
const FALLEN := preload("res://assets/fallen.png")
const CRIT := preload("res://assets/crit.png")
const VIGNETTE := preload("res://assets/vignette.png")
const BURST := preload("res://assets/burst.png")
const GUST := preload("res://assets/gust.png")
const SUMMON := preload("res://assets/summon.png")
const ICONS := {
	"whip": preload("res://assets/icon_whip.png"), "roll": preload("res://assets/icon_roll.png"),
	"ember": preload("res://assets/icon_ember.png"), "gale": preload("res://assets/icon_gale.png"),
	"spirit": preload("res://assets/icon_spirit.png"),
	"burn": preload("res://assets/icon_ember.png"), "stun": preload("res://assets/icon_stun.png"),
	"weak": preload("res://assets/icon_weak.png"), "combo": preload("res://assets/icon_combo.png"),
	"fury": preload("res://assets/icon_fury.png"),
	"resist": preload("res://assets/icon_resist.png"),
	"safe": preload("res://assets/icon_safe.png"),
	"trail": preload("res://assets/icon_trail.png"),
	"taunt": preload("res://assets/icon_taunt.png"),
	"stand": preload("res://assets/icon_stand.png"),
	"possessed": preload("res://assets/icon_possessed.png"),
	"slow": preload("res://assets/icon_slow.png"),
	"shield": preload("res://assets/icon_shield.png"),
	"grudge": preload("res://assets/icon_grudge.png"),
	"patient": preload("res://assets/icon_patient.png"),
	"tailwind": preload("res://assets/icon_tailwind.png"),
}
const ICON_SIZE := 42.0
const FOREST_ARENA := preload("res://assets/forest_arena.png")
const FOREST_CAMP := preload("res://assets/forest_camp.png")

const DROWNED_ARENA := preload("res://assets/drowned_arena.png")
const DROWNED_CAMP := preload("res://assets/drowned_camp.png")
const CAVE := preload("res://assets/cave.png")
const CAVE_CAMP := preload("res://assets/cave_camp.png")
const SLIME := preload("res://assets/slime.png")
const VOLCANO_ARENA := preload("res://assets/volcano_arena.png")
const VOLCANO_CAMP := preload("res://assets/volcano_camp.png")
## Frames: armoured, then winged. The imps and pillars likewise have two.
const DEMON := preload("res://assets/demon.png")
const IMP := preload("res://assets/imp.png")
const PILLAR := preload("res://assets/pillar.png")
## Per head: teal, crimson, gold.
const SERPENT_HEADS: Array[Texture2D] = [preload("res://assets/serpent_head_teal.png"),
	preload("res://assets/serpent_head_crimson.png"), preload("res://assets/serpent_head_gold.png")]
const SERPENT_BODIES: Array[Texture2D] = [preload("res://assets/serpent_body_teal.png"),
	preload("res://assets/serpent_body_crimson.png"), preload("res://assets/serpent_body_gold.png")]
const SERPENT_COLORS: Array[Color] = [Color(0.2, 0.65, 0.56), Color(0.78, 0.2, 0.27), Color(0.86, 0.66, 0.18)]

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


static func volcano(canvas: CanvasItem, time: float) -> void:
	canvas.draw_texture_rect(VOLCANO_ARENA, Rect2(0, 0, 960, 540), false)
	_bubbles(canvas, time)


static func volcano_camp(canvas: CanvasItem, time: float) -> void:
	canvas.draw_texture_rect(VOLCANO_CAMP, Rect2(0, 0, 960, 540), false)
	_bubbles(canvas, time)


## Lava swelling and bursting round the edges.
static func _bubbles(canvas: CanvasItem, time: float) -> void:
	for i in 8:
		var at := Vector2(30.0 + i * 128.0 if i < 4 else 70.0 + (i - 4) * 260.0,
			44.0 if i < 4 else 526.0)
		var grown := fmod(time * 0.6 + i * 0.37, 1.0)
		canvas.draw_circle(at, 3.0 + 9.0 * grown, Color(1.0, 0.72, 0.25, 0.7 * (1.0 - grown)))


## The Ember Tyrant, turned towards facing.
static func demon(canvas: CanvasItem, at: Vector2, winged: bool, facing: float, tint: Color,
		time: float) -> void:
	_shadow(canvas, at + Vector2(0, 34), 40)
	_sprite(canvas, DEMON, 2, int(winged), at + Vector2(0, -44 + sin(time * 3.0) * 3.0), tint,
		facing < 0)


## hits is how many blows it can still take.
static func imp(canvas: CanvasItem, at: Vector2, winged: bool, time: float, hits: int) -> void:
	_shadow(canvas, at + Vector2(0, 14), 14)
	var hover := sin(time * 8.0 + at.x * 0.05) * 3.0 - (8.0 if winged else 0.0)
	_sprite(canvas, IMP, 2, int(winged), at + Vector2(0, -12 + hover))
	for i in hits:
		var pip := at + Vector2((i - (hits - 1) / 2.0) * 9.0, -46.0 + hover)
		canvas.draw_circle(pip, 3.5, Color.BLACK)
		canvas.draw_circle(pip, 2.5, Color(1.0, 0.6, 0.25))


static func pillar(canvas: CanvasItem, at: Vector2, glowing: bool, cracked: bool) -> void:
	_shadow(canvas, at + Vector2(0, 8), 26)
	_sprite(canvas, PILLAR, 2, int(cracked), at + Vector2(0, -42),
		Color(1.5, 1.2, 0.9) if glowing else Color.WHITE)


static func drowned_arena(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(DROWNED_ARENA, Rect2(0, 0, 960, 540), false)


static func drowned_camp(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(DROWNED_CAMP, Rect2(0, 0, 960, 540), false)


static func cave(canvas: CanvasItem, time: float) -> void:
	canvas.draw_texture_rect(CAVE, Rect2(0, 0, 960, 540), false)
	# The glowing mushrooms breathe.
	for at: Vector2 in [Vector2(66, 108), Vector2(894, 120), Vector2(84, 456), Vector2(876, 450)]:
		canvas.draw_circle(at, 34 + sin(time * 2.0 + at.x) * 5.0, Color(0.35, 0.9, 0.7, 0.07))


static func cave_camp(canvas: CanvasItem, time: float) -> void:
	canvas.draw_texture_rect(CAVE_CAMP, Rect2(0, 0, 960, 540), false)
	canvas.draw_circle(Vector2(750, 200), 60 + sin(time * 2.0) * 6.0, Color(0.35, 0.9, 0.5, 0.08))


## A slime of this radius, wobbling; squash flattens it and lift holds it in the
## air over its shadow. The king wears a crown.
static func slime(canvas: CanvasItem, at: Vector2, radius: float, lift: float, squash: float,
		time: float, tint: Color, crowned: bool) -> void:
	_shadow(canvas, at + Vector2(0, radius * 0.6), radius * 0.9)
	var wobble := sin(time * 5.0) * 0.06 + squash * 0.25
	var size := Vector2(radius * 2.3 * (1.0 + wobble), radius * 1.9 * (1.0 - wobble))
	var foot := at + Vector2(0, radius * 0.75 - lift)
	var frame := 0 if fmod(time, 3.0) > 0.15 else 1
	canvas.draw_texture_rect_region(SLIME, Rect2(foot - Vector2(size.x / 2, size.y), size),
		Rect2(frame * SLIME.get_width() / 2.0, 0, SLIME.get_width() / 2.0, SLIME.get_height()), tint)
	if crowned:
		var top := foot - Vector2(0, size.y - 6)
		canvas.draw_colored_polygon(PackedVector2Array([top + Vector2(-22, 4),
			top + Vector2(-24, -22), top + Vector2(-11, -10), top + Vector2(0, -28),
			top + Vector2(11, -10), top + Vector2(24, -22), top + Vector2(22, 4)]),
			Color(1.0, 0.8, 0.2) * tint)


## A serpent's neck along a curve of four points, thin at the water and thick
## behind the head. A ripple runs up it and fins stand on its joints; every rim
## is drawn first, so that the segments read as one body.
static func serpent_neck(canvas: CanvasItem, color: int, curve: Array, tint: Color,
		phase: float, ripple: float) -> void:
	var length: float = curve[0].distance_to(curve[1]) + curve[1].distance_to(curve[2]) \
		+ curve[2].distance_to(curve[3])
	var count := clampi(int(length / 10.0), 24, 80)
	var points: Array[Vector2] = []
	for i in count + 1:
		var t := i / float(count)
		var along: Vector2 = curve[0].bezier_derivative(curve[1], curve[2], curve[3], t)
		var sway := sin(phase - t * 9.0) * ripple * sin(PI * t)
		points.append(curve[0].bezier_interpolate(curve[1], curve[2], curve[3], t)
			+ along.normalized().orthogonal() * sway)
	var fin := Color(SERPENT_COLORS[color].lightened(0.3), tint.a)
	for i in range(3, count - 1, 4):
		var along := (points[i + 1] - points[i - 1]).normalized()
		var side := along.orthogonal()
		# The crest stays on the upper side.
		if side.y > 0.0:
			side = -side
		var girth := 14.0 + 12.0 * i / count
		canvas.draw_colored_polygon(PackedVector2Array([points[i] - along * 9.0 + side * 6.0,
			points[i] + side * (girth + 12.0) - along * 8.0,
			points[i] + along * 9.0 + side * 6.0]), fin)
	var texture := SERPENT_BODIES[color]
	for pass_offset: int in [0, 3]:
		for i in points.size():
			var t := i / float(count)
			var size := 0 if t < 0.35 else (1 if t < 0.7 else 2)
			_sprite(canvas, texture, 6, pass_offset + size, points[i], tint)


## A segment on its own, for a tail lying across the floor.
static func serpent_segment(canvas: CanvasItem, color: int, at: Vector2, size: int) -> void:
	_sprite(canvas, SERPENT_BODIES[color], 6, size, at)
	_sprite(canvas, SERPENT_BODIES[color], 6, 3 + size, at)


## frame: 0 side, 1 side gaping, 2 front. The side view faces right unless mirrored.
static func serpent_head(canvas: CanvasItem, color: int, frame: int, at: Vector2,
		mirrored: bool, tint: Color, angle := 0.0) -> void:
	_shadow(canvas, at + Vector2(0, 14), 46)
	_sprite(canvas, SERPENT_HEADS[color], 3, frame, at + Vector2(0, -36), tint, mirrored, angle)


## A spirit's decoy, with a pip for every hit it can still take.
static func decoy(canvas: CanvasItem, ghost: Dictionary, facing: float) -> void:
	explorer(canvas, ghost.pos, facing, 0.0, Color(0.5, 0.9, 1.0, 0.6))
	var hits: int = ghost.hp
	for i in hits:
		var pip: Vector2 = ghost.pos + Vector2((i - (hits - 1) / 2.0) * 10.0, -42.0)
		canvas.draw_circle(pip, 4.0, Color.BLACK)
		canvas.draw_circle(pip, 3.0, Color(0.6, 0.95, 1.0))


## A boss changing form: motes drawn in, a burst, and all the while the shell
## that nothing gets through.
static func transformation(canvas: CanvasItem, at: Vector2, radius: float,
		progress: float) -> void:
	var shell := radius + 22.0 + sin(progress * 40.0) * 3.0
	var fade := minf((1.0 - progress) * 5.0, 1.0)
	canvas.draw_circle(at, shell, Color(1.0, 0.9, 0.5, 0.16 * fade))
	canvas.draw_arc(at, shell, 0.0, TAU, 48, Color(1.0, 0.95, 0.7, 0.9 * fade), 4.0)
	if progress < 0.55:
		var pulled := progress / 0.55
		for i in 14:
			var way := Vector2.from_angle(TAU * i / 14.0 + pulled * 4.0)
			var far := shell + 110.0 * (1.0 - pulled) * (1.0 + 0.3 * (i % 3))
			canvas.draw_line(at + way * far, at + way * (far + 16.0), Color(1.0, 0.45, 0.3, pulled), 4.0)
		return
	var burst := (progress - 0.55) / 0.45
	canvas.draw_circle(at, radius * 1.6, Color(1, 1, 1, maxf(0.8 - burst * 3.0, 0.0)))
	for i in 3:
		var out := burst - 0.15 * i
		if out > 0.0:
			canvas.draw_arc(at, shell + 190.0 * out, 0.0, TAU, 48,
				Color(1.0, 0.5, 0.3, 1.0 - out), 7.0 - 2.0 * i)


static func hollow_tree(canvas: CanvasItem, at: Vector2, tint: Color) -> void:
	_shadow(canvas, at + Vector2(0, 66), 60)
	_sprite(canvas, HOLLOW_TREE, 1, 0, at + Vector2(0, -12), tint)


static func ghost(canvas: CanvasItem, at: Vector2, time: float, tint: Color) -> void:
	_shadow(canvas, at + Vector2(0, 46), 24)
	var bob := Vector2(0, sin(time * 3.0) * 6.0)
	_sprite(canvas, GHOST, 2, int(time * 4.0) % 2, at + bob, tint)


static func lantern(canvas: CanvasItem, at: Vector2, tint := Color.WHITE) -> void:
	_sprite(canvas, LANTERN, 1, 0, at, tint)


static func thorns(canvas: CanvasItem, at: Vector2) -> void:
	_sprite(canvas, THORNS, 1, 0, at)


static func flame(canvas: CanvasItem, at: Vector2, time: float) -> void:
	_sprite(canvas, TORCH, 4, int(time * 9.0 + at.x) % 4, at)


static func core(canvas: CanvasItem, at: Vector2) -> void:
	_sprite(canvas, CORE, 2, int(Time.get_ticks_msec() / 250) % 2, at)


static func door(canvas: CanvasItem, at: Vector2) -> void:
	_sprite(canvas, DOOR, 1, 0, at)


static func dummy(canvas: CanvasItem, at: Vector2, shake: float) -> void:
	_shadow(canvas, at + Vector2(0, 30), 16)
	_sprite(canvas, DUMMY, 1, 0, at + Vector2(shake, 0))


## A row of icons, each filling from the bottom as its ability recharges. See
## TouchControls.abilities() for the list.
static func abilities(canvas: CanvasItem, list: Array[Dictionary], at: Vector2) -> void:
	for i in list.size():
		var ability := list[i]
		var box := Rect2(at + Vector2(i * (ICON_SIZE + 6), 0), Vector2(ICON_SIZE, ICON_SIZE))
		canvas.draw_rect(box, Color(0, 0, 0, 0.65))
		var height: float = ICON_SIZE * clampf(ability.fraction, 0.0, 1.0)
		canvas.draw_rect(Rect2(box.position + Vector2(0, ICON_SIZE - height),
			Vector2(ICON_SIZE, height)),
			Color(0.75, 0.55, 0.2, 0.85) if ability.ready else Color(0.45, 0.4, 0.35, 0.7))
		var icon: Texture2D = ICONS[ability.icon]
		canvas.draw_texture(icon, box.get_center() - icon.get_size() / 2,
			Color.WHITE if ability.ready else Color(0.65, 0.65, 0.65))
		canvas.draw_rect(box, Color(1.0, 0.85, 0.45) if ability.ready
			else Color(0.4, 0.35, 0.3), false, 2.0)
		# Summons left matter even when it is the last.
		if ability.count > (0 if ability.icon == "spirit" else 1):
			var corner := box.end - Vector2(12, 3)
			canvas.draw_string_outline(ThemeDB.fallback_font, corner, str(ability.count),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color.BLACK)
			canvas.draw_string(ThemeDB.fallback_font, corner, str(ability.count),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15)


## Effects in a row that starts at the given top left corner. Each box drains as
## its time runs out. See Arena.boss_effects() for the list.
static func effects(canvas: CanvasItem, list: Array[Dictionary], top_left: Vector2) -> void:
	for i in list.size():
		var effect := list[i]
		var at := top_left + Vector2(i * (ICON_SIZE + 6), 0)
		var box := Rect2(at, Vector2(ICON_SIZE, ICON_SIZE))
		canvas.draw_rect(box, Color(0, 0, 0, 0.65))
		var height: float = ICON_SIZE * clampf(effect.fraction, 0.0, 1.0)
		canvas.draw_rect(Rect2(box.position + Vector2(0, ICON_SIZE - height),
			Vector2(ICON_SIZE, height)), Color(0.55, 0.25, 0.2, 0.8))
		var icon: Texture2D = ICONS[effect.icon]
		canvas.draw_texture(icon, box.get_center() - icon.get_size() / 2)
		canvas.draw_rect(box, Color(0.9, 0.5, 0.35), false, 2.0)
		if effect.count > 0:
			var corner := Vector2(box.position.x, box.end.y - 3)
			canvas.draw_string_outline(ThemeDB.fallback_font, corner, str(effect.count),
				HORIZONTAL_ALIGNMENT_RIGHT, ICON_SIZE - 3, 16, 5, Color.BLACK)
			canvas.draw_string(ThemeDB.fallback_font, corner, str(effect.count),
				HORIZONTAL_ALIGNMENT_RIGHT, ICON_SIZE - 3, 16)


## The closing dark: the rim takes the color's full alpha, the middle a little.
static func vignette(canvas: CanvasItem, color: Color) -> void:
	if color.a <= 0.0:
		return
	var screen := Rect2(0, 0, 960, 540)
	canvas.draw_rect(screen, Color(color, color.a * 0.25))
	canvas.draw_texture_rect(VIGNETTE, screen, false, color)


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


## The moment a core's power goes off: kind is "burst", "gust" or "summon".
static func power(canvas: CanvasItem, kind: String, at: Vector2, progress: float) -> void:
	match kind:
		"burst":
			_sprite(canvas, BURST, 4, _frame_at(progress, 4), at)
		"gust":
			_sprite(canvas, GUST, 4, _frame_at(progress, 4), at)
		"summon":
			_sprite(canvas, SUMMON, 4, _frame_at(progress, 4), at + Vector2(0, -36))


## A critical hit: a golden burst with its name rising out of it.
static func crit(canvas: CanvasItem, at: Vector2, progress: float) -> void:
	_sprite(canvas, CRIT, 4, _frame_at(progress, 4), at)
	var fade := 1.0 - clampf((progress - 0.6) / 0.4, 0.0, 1.0)
	var top := at + Vector2(-60, -30 - 24 * progress)
	canvas.draw_string_outline(ThemeDB.fallback_font, top, "CRIT!",
		HORIZONTAL_ALIGNMENT_CENTER, 120, 24, 6, Color(0.2, 0.08, 0.02, fade))
	canvas.draw_string(ThemeDB.fallback_font, top, "CRIT!",
		HORIZONTAL_ALIGNMENT_CENTER, 120, 24, Color(1.0, 0.85, 0.25, fade))


## The explorer's death. progress goes from 0, buckling, to 1, lying still.
static func fallen(canvas: CanvasItem, at: Vector2, facing: float, progress: float,
		tint: Color = Color.WHITE) -> void:
	_shadow(canvas, at + Vector2(0, 16), 14 if progress < 0.5 else 36)
	_sprite(canvas, FALLEN, 2, 0 if progress < 0.5 else 1, at + Vector2(0, -18), tint, facing < 0)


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


## Slime clinging to a mired player: it bubbles up round their feet and drips.
static func goo(canvas: CanvasItem, at: Vector2, time: float) -> void:
	_sprite(canvas, GOO, 3, int(time * 7.0) % 3, at + Vector2(0, 10))


## The bow held while a gust's shots last, on the side the player faces.
static func bow(canvas: CanvasItem, hand: Vector2, facing: float) -> void:
	canvas.draw_set_transform(hand, 0.0, Vector2(signf(facing) * SCALE, SCALE))
	canvas.draw_texture(BOW, -BOW.get_size() / 2.0)
	canvas.draw_set_transform(Vector2.ZERO)


## A shot from it: the arrow flies to what it hits, and bursts there.
static func arrow(canvas: CanvasItem, hand: Vector2, target: Vector2, progress: float) -> void:
	if progress >= 0.6:
		strike(canvas, target, (progress - 0.6) / 0.4)
		return
	canvas.draw_set_transform(hand.lerp(target, progress / 0.6), hand.angle_to_point(target),
		Vector2(SCALE, SCALE))
	canvas.draw_texture(ARROW, -ARROW.get_size() / 2.0)
	canvas.draw_set_transform(Vector2.ZERO)


static func strike(canvas: CanvasItem, at: Vector2, progress: float) -> void:
	_sprite(canvas, SPARK, 3, _frame_at(progress, 3), at)


## A decoy's blow: a ghostly orb that flies from it, trailing, and bursts on
## what it hits.
static func bolt(canvas: CanvasItem, from: Vector2, to: Vector2, progress: float) -> void:
	var flight := clampf(progress / 0.7, 0.0, 1.0)
	if progress >= 0.7:
		strike(canvas, to, (progress - 0.7) / 0.3)
		return
	for i in 5:
		var at := from.lerp(to, maxf(flight - i * 0.07, 0.0))
		canvas.draw_circle(at, 8.0 - i * 1.3, Color(0.55, 0.9, 1.0, 0.85 - i * 0.16))
	canvas.draw_circle(from.lerp(to, flight), 4.0, Color.WHITE)


## Brackets around whatever the whip can reach: gold and breathing when a swing
## is ready, pale and still while it recharges.
static func reach_marker(canvas: CanvasItem, at: Vector2, radius: float, ready: bool,
		time: float) -> void:
	var out := radius + 8.0 + (sin(time * 8.0) * 3.0 if ready else 0.0)
	var color := Color(1.0, 0.85, 0.3) if ready else Color(1.0, 1.0, 1.0, 0.35)
	var arm := maxf(radius * 0.4, 9.0)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var tip := at + corner * out
		var points := PackedVector2Array(
			[tip - Vector2(corner.x * arm, 0), tip, tip - Vector2(0, corner.y * arm)])
		canvas.draw_polyline(points, Color(0, 0, 0, color.a * 0.7), 7.0)
		canvas.draw_polyline(points, color, 3.0)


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


## The tree's swing, over the same half circle as its warning.
static func sweep(canvas: CanvasItem, at: Vector2, toward: Vector2, progress: float) -> void:
	var width := SWEEP.get_width() / 5.0
	var height := float(SWEEP.get_height())
	canvas.draw_set_transform(at, at.angle_to_point(toward), Vector2(SCALE, SCALE))
	canvas.draw_texture_rect_region(SWEEP, Rect2(0, -height / 2.0, width, height),
		Rect2(_frame_at(progress, 5) * width, 0, width, height))
	canvas.draw_set_transform(Vector2.ZERO)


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
		center: Vector2, tint := Color.WHITE, mirrored := false, angle := 0.0) -> void:
	var size := Vector2(texture.get_width() / float(frames), texture.get_height())
	var region := Rect2(Vector2(size.x * frame, 0), size)
	var corner := (-size * SCALE / 2).snappedf(SCALE)
	canvas.draw_set_transform(center.snappedf(SCALE), angle, Vector2(-1 if mirrored else 1, 1))
	canvas.draw_texture_rect_region(texture, Rect2(corner, size * SCALE), region, tint)
	canvas.draw_set_transform(Vector2.ZERO)


static func _shadow(canvas: CanvasItem, at: Vector2, radius: float) -> void:
	canvas.draw_set_transform(at, 0.0, Vector2(1.0, 0.4))
	canvas.draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.35))
	canvas.draw_set_transform(Vector2.ZERO)
