extends "res://scripts/power_arena.gd"
## Third floor: a serpent of three heads over a drowned temple. Each head runs its
## own fight (serpent_head.gd); this arena is the serpent as a whole. It hands out
## their turns, brings the tide in when one dies, and announces the boss's death
## once all three are gone.
##
## For the powers and the whip, the arena's "boss" is whichever head is being
## fought: _focus() points boss_position and boss_health at it.

const SerpentHead := preload("res://scripts/serpent_head.gd")
const Strike := SerpentHead.Strike

## The order of the attacks, shared by all heads, so no two repeat at once.
const ORDER: Array[Strike] = [Strike.LUNGE, Strike.TAIL, Strike.WAVE, Strike.MAELSTROM]
## The round floor, for the player's position (his feet are a little lower).
const FLOOR_AT := Vector2(480, 354)
const FLOOR_RADII := Vector2(396, 150)
## How much of the floor is dry with 0, 1 and 2 heads gone.
const DRY: Array[float] = [0.93, 0.74, 0.55]
const TIDE_SPEED := 0.25
## Its scales turn more than the Mother's bark.
const SCALES := 0.35
const TIDE_DAMAGE := 40
## Where around the rim a head may surface, in degrees. Never right in front.
const SPOTS: Array[int] = [180, 215, 250, 270, 290, 325, 0, 35, 145]
const START_SPOTS: Array[int] = [180, 0, 270]
## Time between one head's attack and the next's.
const TURN := 1.5
## Each head lost makes the others this much faster and more hurtful.
const HASTE_PER_HEAD := 0.25
const STRENGTH_PER_HEAD := 0.3
var heads: Array[SerpentHead] = []
var focused := 0
var kills := 0
## The share of the floor that is dry now; it shrinks towards DRY[kills].
var dry := DRY[0]
var turn_left: float
var next_head: int
var next_attack: int
## The rising tide has already bitten the player this time.
var _tide_bit: bool


func _init() -> void:
	boss_max_health = SerpentHead.MAX_HEALTH
	floor_number = 3
	resistance = SCALES
	drops_core = false


func reset() -> void:
	kills = 0
	dry = DRY[0]
	super()
	heads.clear()
	for spot in START_SPOTS:
		var head := SerpentHead.new(spot)
		head.died.connect(_sever.bind(head))
		head.place(self)
		heads.append(head)
	player_position = FLOOR_AT + Vector2(0, 40)
	turn_left = 0.8
	next_head = 0
	next_attack = 0
	_tide_bit = false
	_focus(0)


## The point on the water's edge at an angle, in degrees.
func rim(degrees: float) -> Vector2:
	var angle := deg_to_rad(degrees)
	return FLOOR_AT + Vector2(cos(angle), sin(angle)) * FLOOR_RADII * dry


## Water is solid: nothing leaves the dry part of the floor.
func _clamp_to_arena(point: Vector2, radius: float) -> Vector2:
	var radii := FLOOR_RADII * dry - Vector2(radius, radius * 0.4)
	var offset := point - FLOOR_AT
	var reach := (offset / radii).length()
	return point if reach <= 1.0 else FLOOR_AT + offset / reach


func step(delta: float, direction: Vector2, attacking: bool, dashing: bool = false) -> void:
	var before := player_position
	super(delta, direction, attacking, dashing)
	if not is_over():
		_block_by_tails(before)


## A fallen tail cannot be walked or rolled through: the player stays on the side
## they were on.
func _block_by_tails(before: Vector2) -> void:
	for head in heads:
		if not head.is_solid():
			continue
		var along: Vector2 = (head.to - head.at).normalized()
		var normal := along.orthogonal()
		var side := 1.0 if (before - head.at).dot(normal) >= 0.0 else -1.0
		var off := (player_position - head.at).dot(normal) * side
		if off < SerpentHead.TAIL_SOLID:
			player_position = _beside_wall(head.at, along, normal * side)


## The dry spot nearest the player that is clear of a wall through `at`, on the
## side `out` points to. Pushing straight out and then keeping to the floor would
## slide the player in along the rim, and so through the wall.
func _beside_wall(at: Vector2, along: Vector2, out: Vector2) -> Vector2:
	var radii := FLOOR_RADII * dry - Vector2(PLAYER_RADIUS, PLAYER_RADIUS * 0.4)
	# Where the line the player is kept to crosses the floor, worked out on a
	# floor squeezed into a unit circle.
	var start := at + out * SerpentHead.TAIL_SOLID
	var from := (start - FLOOR_AT) / radii
	var way := along / radii
	var a := way.length_squared()
	var half_b := from.dot(way)
	var disc := half_b * half_b - a * (from.length_squared() - 1.0)
	if disc < 0.0:
		# No room for a full berth between wall and water: as far out as it goes.
		return FLOOR_AT + out * radii * radii / (out * radii).length()
	var reach := sqrt(disc) / a
	var middle := -half_b / a
	var t := clampf((player_position - start).dot(along), middle - reach, middle + reach)
	return start + along * t


## The closest head that can be hit, or -1.
func nearest_head(point: Vector2) -> int:
	var best := -1
	for i in heads.size():
		if heads[i].is_hittable() and (best == -1
				or heads[i].pos.distance_to(point) < heads[best].pos.distance_to(point)):
			best = i
	return best


func _focus(index: int) -> void:
	if index < 0:
		return
	focused = index
	boss_position = heads[index].pos
	boss_health = heads[index].health
	boss_radius = SerpentHead.RADIUS


## Only the heads that are up.
func solid_bodies() -> Array[Dictionary]:
	var bodies: Array[Dictionary] = []
	for head in heads:
		if head.is_hittable():
			bodies.append({"pos": head.pos, "radius": SerpentHead.RADIUS})
	return bodies


func is_vanished() -> bool:
	return nearest_head(player_position) == -1


func is_furious() -> bool:
	return kills > 0


## Every head lost changes the ones left.
func form() -> int:
	return kills


## The survivors all rear out of the water together.
func _interrupt_boss() -> void:
	super()
	for head in heads:
		if head.state == "dead":
			continue
		if head.state == "hidden":
			head.spot = free_spot(head)
		head.roar(TRANSFORM_TIME, self)
	turn_left = TURN / _haste()


## The tide keeps coming in, and the heads sink again as the roar ends.
func _update_transformation(delta: float) -> void:
	_update_tide(delta)
	for head in heads:
		head.step(delta, self)


func _transformation_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for head in heads:
		if head.state != "dead":
			points.append(head.pos + Vector2(0, -36))
	return points


func _haste() -> float:
	return 1.0 + HASTE_PER_HEAD * kills


func _strength(amount: int) -> int:
	return roundi(amount * (1.0 + STRENGTH_PER_HEAD * kills))


func _aim_spirit(from: Vector2) -> void:
	_focus(nearest_head(from))


## The closest head, if the whip or a shot would get to it.
func reach_target() -> Dictionary:
	var index := nearest_head(player_position)
	if is_over() or index < 0:
		return {}
	var at: Vector2 = heads[index].pos
	var gap := player_position.distance_to(at) - SerpentHead.RADIUS - PLAYER_RADIUS
	if gap > stats.range:
		return {}
	return {"pos": at, "radius": SerpentHead.RADIUS}


func _attack() -> void:
	_focus(nearest_head(player_position))
	super()


func use_power(slot: int = 0) -> void:
	_focus(nearest_head(player_position))
	super(slot)


## A roll can clip whichever head it passes through, though only one.
func _roll_into_boss(start: Vector2) -> void:
	for i in heads.size():
		if heads[i].is_hittable() and not _dash_has_hit:
			_focus(i)
			super(start)


func _update_impact(delta: float) -> void:
	if not impact.is_empty():
		var near := nearest_head(impact.pos)
		_focus(near)
		if near == -1:
			# Every head is under: the impact finds nothing.
			boss_position = Vector2(-10000, -10000)
	super(delta)


func _update_boss(delta: float) -> void:
	_focus(nearest_head(player_position))
	_update_fire(delta)
	_update_spirit(delta)
	if is_over():
		return
	_update_tide(delta)
	if stun_time > 0.0:
		stun_time -= delta
		return
	for head in heads:
		if not is_over():
			head.step(delta, self)
	_update_turns(delta)
	_focus(nearest_head(player_position))


## Only lunges and tail slams can be dodged to the instant.
func time_to_strike() -> float:
	var soonest := INF
	for head in heads:
		if head.state == "windup" and head.attack in [SerpentHead.Strike.LUNGE,
				SerpentHead.Strike.TAIL] and head.covers(player_position, PLAYER_RADIUS):
			soonest = minf(soonest, head.left)
	return soonest


func _update_tide(delta: float) -> void:
	if dry <= DRY[kills]:
		return
	dry = maxf(dry - TIDE_SPEED * delta, DRY[kills])
	var inside := _clamp_to_arena(player_position, PLAYER_RADIUS)
	if inside == player_position:
		return
	player_position = inside
	if not _tide_bit and dash_time == 0.0:
		_tide_bit = true
		hurt_player(TIDE_DAMAGE)


## Hands the next attack to the next head that is waiting.
func _update_turns(delta: float) -> void:
	turn_left -= delta
	if turn_left > 0.0:
		return
	var attack := ORDER[next_attack % ORDER.size()]
	for ahead in heads.size():
		var index := (next_head + ahead) % heads.size()
		var head := heads[index]
		if head.state == "hidden":
			head.spot = free_spot(head)
			head.start(attack, self)
			next_head = index + 1
			next_attack += 1
			turn_left = TURN / _haste()
			return


## A free place to surface, away from the heads that are up and the one just left.
func free_spot(of: SerpentHead) -> int:
	var free := SPOTS.filter(_is_clear.bind(of))
	return of.spot if free.is_empty() else free[rng.randi_range(0, free.size() - 1)]


## Neither this head's last spot nor beside another head that is up.
func _is_clear(spot: int, of: SerpentHead) -> bool:
	for head in heads:
		var up := head == of or (head.state != "hidden" and head.state != "dead")
		if up and absf(angle_difference(deg_to_rad(spot), deg_to_rad(head.spot))) <= deg_to_rad(30):
			return false
	return true


## A head is destroyed. The last one is the serpent's death, which the game
## hears of; any other brings the tide in.
func _sever(head: SerpentHead) -> void:
	_add_effect("slam", head.pos, head.pos)
	if heads.all(func(h: SerpentHead) -> bool: return h.state == "dead"):
		boss_died.emit()
		return
	kills += 1
	_tide_bit = false
	Sound.play("serpent_tide")


func ambience() -> String:
	return "amb_waves"


func sound_loops() -> Array[String]:
	var list := super()
	if not is_over() and heads.any(func(h: SerpentHead) -> bool:
			return h.state == "active" and h.attack == SerpentHead.Strike.MAELSTROM):
		list.append("serpent_maelstrom")
	return list


func _clear_boss_things() -> void:
	super()
	for head in heads:
		head.calm()


func boss_effects() -> Array[Dictionary]:
	var list := super()
	for effect in list:
		if effect.icon == "fury":
			effect.count = kills
	return list


func _draw_boss_bar() -> void:
	for i in heads.size():
		var box := Rect2(BOSS_BAR + Vector2(i * 103, 0), Vector2(94, 18))
		draw_rect(box, Color(0.3, 0.3, 0.3))
		var health: Health = heads[i].health
		draw_rect(Rect2(box.position, Vector2(box.size.x * health.ratio(), box.size.y)),
			Art.SERPENT_COLORS[i])
		if health.is_dead():
			draw_line(box.position + Vector2(38, 2), box.position + Vector2(56, 16), Color.WHITE, 2)
			draw_line(box.position + Vector2(56, 2), box.position + Vector2(38, 16), Color.WHITE, 2)


func _draw() -> void:
	Art.drowned_arena(self)
	_draw_tide()
	for fire in fires:
		Art.flame(self, fire.pos, anim_time)
	for i in heads.size():
		_draw_warning(i)
	_draw_ground_effects()
	var order: Array = range(heads.size())
	order.sort_custom(func(a: int, b: int) -> bool: return heads[a].pos.y < heads[b].pos.y)
	var drawn_player := false
	for i: int in order:
		if not drawn_player and heads[i].pos.y > player_position.y:
			_draw_fighters()
			drawn_player = true
		if heads[i].state not in ["hidden", "dead"]:
			_draw_head(i)
	if not drawn_player:
		_draw_fighters()
	_draw_hud()


func _draw_fighters() -> void:
	_draw_player()
	for ghost in spirits:
		Art.decoy(self, ghost, facing)


## The water over whatever the tide has taken, and its foam line.
func _draw_tide() -> void:
	var middle := FLOOR_AT + Vector2(0, 12)
	var edge := PackedVector2Array()
	var rim_points := PackedVector2Array()
	for k in 72:
		var angle := TAU * k / 72.0
		var wobble := 1.0 + 0.018 * sin(angle * 9.0 + anim_time * 2.0) \
			+ 0.01 * sin(angle * 23.0 - anim_time * 3.0)
		var around := Vector2(cos(angle), sin(angle)) * FLOOR_RADII
		edge.append(middle + around * dry * wobble)
		rim_points.append(middle + around * 1.001)
	for k in 72:
		var next := (k + 1) % 72
		draw_colored_polygon(PackedVector2Array([edge[k], rim_points[k], rim_points[next], edge[next]]),
			Color(0.04, 0.17, 0.24, 0.72))
	edge.append(edge[0])
	draw_polyline(edge, Color(0.7, 0.96, 0.91), 3.0)


## The part of a line that lies over the floor, or nothing.
func _across_floor(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start := (from - FLOOR_AT) / FLOOR_RADII
	var along := (to - from) / FLOOR_RADII
	var a := along.length_squared()
	var b := 2.0 * start.dot(along)
	var c := start.length_squared() - 1.0
	var root := b * b - 4.0 * a * c
	if a == 0.0 or root <= 0.0:
		return PackedVector2Array()
	return PackedVector2Array([from.lerp(to, (-b - sqrt(root)) / (2.0 * a)),
		from.lerp(to, (-b + sqrt(root)) / (2.0 * a))])


func _draw_warning(index: int) -> void:
	var head := heads[index]
	var red := Color(1.0, 0.27, 0.2, 0.35)
	var warning: bool = head.state == "windup"
	match head.attack:
		Strike.LUNGE:
			if warning:
				draw_circle(head.at, SerpentHead.LUNGE_RADIUS, red)
		Strike.TAIL:
			var across := _across_floor(head.at, head.to)
			if across.is_empty():
				return
			if warning:
				draw_line(across[0], across[1], red, SerpentHead.TAIL_WIDTH)
			elif head.state == "linger":
				# The tail lies where it fell.
				for k in 17:
					Art.serpent_segment(self, index, across[0].lerp(across[1], k / 16.0),
						0 if k < 5 else (1 if k < 11 else 2))
		Strike.WAVE:
			if warning or head.state == "active":
				_draw_wave(head, warning)
		Strike.MAELSTROM:
			if not warning and head.state != "active":
				return
			draw_circle(head.pos, SerpentHead.BITE_RADIUS, red)
			for k in 4:
				var turn := -anim_time * 5.0 + k * PI / 2
				for ring in 3:
					var radius := SerpentHead.BITE_RADIUS + 30.0 + ring * 45.0
					draw_arc(head.pos, radius, turn + ring * 0.7, turn + ring * 0.7 + 0.8, 10,
						Color(0.6, 0.95, 0.9, 0.25 if warning else 0.6), 4.0)


func _draw_wave(head: SerpentHead, warning: bool) -> void:
	var x: float = head.wave_x + (head.wave_dir * 20.0 if warning else 0.0)
	var share := clampf(1.0 - pow((x - FLOOR_AT.x) / (FLOOR_RADII.x * dry), 2.0), 0.08, 1.0)
	var half := FLOOR_RADII.y * dry * sqrt(share) + 24.0
	var color := Color(1.0, 0.27, 0.2, 0.45) if warning else Color(0.25, 0.68, 0.72, 0.9)
	var top := FLOOR_AT.y - half
	var bottom := FLOOR_AT.y + half
	for part: Vector2 in [Vector2(top, head.at.y - SerpentHead.WAVE_GAP / 2),
			Vector2(head.at.y + SerpentHead.WAVE_GAP / 2, bottom)]:
		if part.y <= part.x:
			continue
		draw_rect(Rect2(x - 14, part.x, 28, part.y - part.x), color)
		if not warning:
			draw_rect(Rect2(x + head.wave_dir * 11 - 3, part.x, 6, part.y - part.x),
				Color(0.85, 1.0, 0.97))


func _draw_splash(at: Vector2, size: float) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0, 0.35))
	draw_arc(Vector2.ZERO, size, 0, TAU, 32, Color(0.7, 0.96, 0.91), 5.0)
	draw_arc(Vector2.ZERO, size + 16 + sin(anim_time * 6.0) * 4.0, 0, TAU, 32,
		Color(0.32, 0.6, 0.65), 4.0)
	draw_set_transform(Vector2.ZERO)


## Where a head's sprite is drawn this frame: its place plus the movement of
## whatever it is doing. {at, angle, front, root, up}; a negative angle looks up.
func head_pose(index: int) -> Dictionary:
	var head := heads[index]
	var angle := deg_to_rad(head.spot)
	var front: bool = head.spot >= 240 and head.spot <= 300
	# The far head leans in from behind, over its own neck.
	var root := head.base + Vector2(120, -70) if front else FLOOR_AT + Vector2(
		cos(angle) * (FLOOR_RADII.x * dry + 60.0), sin(angle) * (FLOOR_RADII.y * dry + 30.0))
	var at: Vector2 = head.pos + Vector2(sin(anim_time * 1.7 + index * 2.0) * 6.0,
		sin(anim_time * 2.5 + index * 2.0) * 5.0)
	var tilt := sin(anim_time * 2.1 + index) * 0.06
	var done := clampf(1.0 - head.left / head.span, 0.0, 1.0) if head.span > 0.0 else 1.0
	var up := 1.0
	match head.state:
		"rise":
			up = 1.0 - pow(1.0 - done, 3.0)
		"sink":
			up = 1.0 - done * done
		"windup":
			# Drawing back and up, then snapping out of it as it strikes.
			var coil := smoothstep(0.0, 0.7, done)
			if head.attack == Strike.LUNGE and head.left < SerpentHead.DART_TIME:
				var out: float = 1.0 - head.left / SerpentHead.DART_TIME
				coil *= 1.0 - out
				tilt += 0.5 * out
			at += Vector2(-head.facing * 34.0, -30.0) * coil
			tilt -= 0.35 * coil
		"linger":
			var since := head.span - head.left
			if head.attack == Strike.LUNGE:
				tilt += 0.5 * (1.0 - clampf(since / (SerpentHead.HOLD_TIME
					+ SerpentHead.RETURN_TIME), 0.0, 1.0))
			else:
				# A recoil that dies away.
				at.y += sin(since * 14.0) * 12.0 * maxf(1.0 - since * 1.8, 0.0)
		"active":
			tilt -= 0.15 + sin(anim_time * 9.0) * 0.12
	return {"at": root.lerp(at, up), "angle": 0.0 if front else tilt * head.facing,
		"front": front, "root": root, "up": up}


func _draw_head(index: int) -> void:
	var head := heads[index]
	var pose := head_pose(index)
	var at: Vector2 = pose.at
	var root: Vector2 = pose.root
	var tint := Color(1, 1, 1, clampf(pose.up * 3.0, 0.0, 1.0))
	var whipped := effect_progress("whip")
	if index == focused and whipped >= 0.0 and whipped < 0.5:
		tint = Color(1.6, 1.6, 1.6, tint.a)
	if _flickering():
		tint = Color(1.8, 0.5, 0.5, tint.a)
	# The neck joins behind the skull, and turns with it.
	var center := at + Vector2(0, -36)
	var joint: Vector2 = center + (Vector2(6, -30) if pose.front
		else Vector2(-head.facing * 40.0, -4).rotated(pose.angle))
	var bend := Vector2(0, -60) if pose.front else Vector2(-head.facing * 70.0, -60)
	var rise := Vector2(0, -110)
	if head.state == "windup":
		bend *= 1.5
	var reach := head.pos.distance_to(head.base)
	if reach > 60.0:
		# Stretched out in a lunge, it straightens.
		var straight := clampf((reach - 60.0) / 200.0, 0.0, 1.0)
		rise = rise.lerp((joint - root) * 0.33 + Vector2(0, -60), straight)
		bend = bend.lerp((root - joint) * 0.33 + Vector2(0, -60), straight)
	_draw_splash(root, 34.0 + (1.0 - pose.up) * 30.0)
	Art.serpent_neck(self, index, [root, root + rise, joint + bend, joint], tint,
		anim_time * 4.0 + index * 2.0, 16.0 * (1.0 - clampf(reach / 250.0, 0.0, 0.8)))
	# It gapes to strike and chomps while it sweeps.
	var gaping: bool = head.state == "windup" \
		or (head.state == "active" and sin(anim_time * 11.0) > -0.4)
	Art.serpent_head(self, index, 2 if pose.front else (1 if gaping else 0), at,
		head.facing < 0.0, tint, pose.angle)
