extends Node2D
## One fight: owns its state and draws it.

signal finished(damage_dealt: int)

const Health := preload("res://scripts/health.gd")
const BossBrain := preload("res://scripts/boss_brain.gd")
const SkillTree := preload("res://scripts/skill_tree.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")

const BOUNDS := Rect2(20, 60, 920, 460)
const PLAYER_RADIUS := 14.0
const BOSS_RADIUS := 40.0
const BOSS_HEALTH := 3000
const BOSS_SPEED := 130.0
const RAGE_TIME := 60.0
const DASH_TIME := 0.15
const DASH_COOLDOWN := 1.2
const DASH_SPEED_FACTOR := 4.0
const REVIVE_SAFE_TIME := 1.5

const ATTACK_NAMES := {
	BossBrain.Attack.SLAM: "SLAM",
	BossBrain.Attack.CHARGE: "CHARGE",
	BossBrain.Attack.METEOR: "METEOR",
}
const ATTACK_COLORS := {
	BossBrain.Attack.SLAM: Color(1.0, 0.2, 0.2, 0.3),
	BossBrain.Attack.CHARGE: Color(1.0, 0.8, 0.2, 0.3),
	BossBrain.Attack.METEOR: Color(0.8, 0.3, 1.0, 0.3),
}

## Set before adding the arena to the tree, or call reset() after changing it.
var stats: Dictionary = SkillTree.new().stats()

var touch: TouchControls
var player_position: Vector2
var boss_position: Vector2
var player_health: Health
var boss_health: Health
var boss_brain: BossBrain
var damage_dealt: int
var revives_left: int
var elapsed: float
var attack_cooldown: float
var dash_cooldown: float
var dash_time: float
var safe_time: float
var _dash_direction: Vector2
var _reported: bool


func _ready() -> void:
	touch = TouchControls.new()
	touch.dash_unlocked = stats.dash
	add_child(touch)
	reset()


func reset() -> void:
	player_position = Vector2(200, 290)
	boss_position = Vector2(700, 290)
	player_health = Health.new(stats.health)
	boss_health = Health.new(BOSS_HEALTH)
	boss_brain = BossBrain.new()
	damage_dealt = 0
	revives_left = stats.revives
	elapsed = 0.0
	attack_cooldown = 0.0
	dash_cooldown = 0.0
	dash_time = 0.0
	safe_time = 0.0
	_reported = false
	queue_redraw()


func is_over() -> bool:
	return player_health.is_dead() or boss_health.is_dead()


func give_up() -> void:
	if not is_over():
		player_health.damage(player_health.points)
		_report()


func _process(delta: float) -> void:
	var give_up_tapped := touch.take_give_up()
	var dash_tapped := touch.take_dash()
	if Input.is_physical_key_pressed(KEY_R) or give_up_tapped:
		give_up()
		return
	step(delta, (_read_direction() + touch.direction()).limit_length(1.0),
		Input.is_physical_key_pressed(KEY_SPACE) or touch.is_attacking(),
		Input.is_physical_key_pressed(KEY_SHIFT) or dash_tapped)


## One simulation tick, independent of the Input singleton.
func step(delta: float, direction: Vector2, attacking: bool, dashing: bool = false) -> void:
	if is_over():
		return

	elapsed += delta
	attack_cooldown = maxf(attack_cooldown - delta, 0.0)
	dash_cooldown = maxf(dash_cooldown - delta, 0.0)
	safe_time = maxf(safe_time - delta, 0.0)

	_move_player(delta, direction, dashing)
	if attacking:
		_attack()
	if not boss_health.is_dead():
		_update_boss(delta)
	if elapsed >= RAGE_TIME and not boss_health.is_dead():
		# The rage ignores armor, dashes and revives.
		player_health.damage(player_health.points)

	queue_redraw()
	if is_over():
		_report()


func hurt_player(amount: int) -> void:
	if dash_time > 0.0 or safe_time > 0.0:
		return
	player_health.damage(roundi(amount * (1.0 - stats.armor)))
	if player_health.is_dead() and revives_left > 0:
		revives_left -= 1
		player_health.points = player_health.max_points / 2
		safe_time = REVIVE_SAFE_TIME


func _report() -> void:
	if not _reported:
		_reported = true
		queue_redraw()
		finished.emit(damage_dealt)


func _move_player(delta: float, direction: Vector2, dashing: bool) -> void:
	if dashing and stats.dash and dash_cooldown == 0.0 and direction != Vector2.ZERO:
		dash_time = DASH_TIME
		dash_cooldown = DASH_COOLDOWN
		_dash_direction = direction.normalized()

	var velocity: Vector2 = direction.limit_length(1.0) * stats.speed
	if dash_time > 0.0:
		velocity = _dash_direction * stats.speed * DASH_SPEED_FACTOR
		dash_time = maxf(dash_time - delta, 0.0)
	player_position = _clamp_to_arena(player_position + velocity * delta, PLAYER_RADIUS)


func _attack() -> void:
	var gap := player_position.distance_to(boss_position) - BOSS_RADIUS - PLAYER_RADIUS
	if attack_cooldown > 0.0 or gap > stats.range:
		return
	var before := boss_health.points
	boss_health.damage(stats.damage)
	damage_dealt += before - boss_health.points
	attack_cooldown = stats.cooldown


func _update_boss(delta: float) -> void:
	var enraged := boss_health.ratio() <= 0.5
	var haste := BossBrain.ENRAGED_HASTE if enraged else 1.0
	if boss_brain.state == BossBrain.State.CHASE:
		boss_position = _clamp_to_arena(
			boss_position.move_toward(player_position, BOSS_SPEED * haste * delta), BOSS_RADIUS)

	var landed := boss_brain.step(delta, boss_position, player_position, enraged)
	if landed == BossBrain.Attack.NONE:
		return
	if boss_brain.hits(player_position, PLAYER_RADIUS):
		hurt_player(BossBrain.DAMAGE[landed])
	if landed == BossBrain.Attack.CHARGE:
		boss_position = _clamp_to_arena(boss_brain.target, BOSS_RADIUS)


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


func _clamp_to_arena(point: Vector2, radius: float) -> Vector2:
	var inner := BOUNDS.grow(-radius)
	return point.clamp(inner.position, inner.end)


func _draw() -> void:
	draw_rect(BOUNDS, Color(0.16, 0.16, 0.2))
	if boss_brain.state == BossBrain.State.WINDUP:
		_draw_telegraph()
	draw_circle(boss_position, BOSS_RADIUS, Color(0.8, 0.25, 0.3))
	var player_color := Color(0.3, 0.7, 1.0)
	if dash_time > 0.0 or safe_time > 0.0:
		player_color.a = 0.4
	draw_circle(player_position, PLAYER_RADIUS, player_color)

	_draw_bar(Vector2(20, 24), player_health.ratio(), Color(0.3, 0.7, 1.0))
	_draw_bar(Vector2(640, 24), boss_health.ratio(), Color(0.8, 0.25, 0.3))
	_draw_text("Rage in %d" % ceili(maxf(RAGE_TIME - elapsed, 0.0)), 40, 20)
	_draw_text("Damage: %d" % damage_dealt, 80, 18)

	if is_over():
		_draw_text("YOU WIN!" if boss_health.is_dead() else "You died", 270, 40)


func _draw_telegraph() -> void:
	var color: Color = ATTACK_COLORS[boss_brain.attack]
	_draw_text(ATTACK_NAMES[boss_brain.attack], 520, 22)
	match boss_brain.attack:
		BossBrain.Attack.SLAM:
			draw_circle(boss_brain.origin, BossBrain.SLAM_RADIUS, color)
		BossBrain.Attack.METEOR:
			draw_circle(boss_brain.target, BossBrain.METEOR_RADIUS, color)
		BossBrain.Attack.CHARGE:
			draw_line(boss_brain.origin, boss_brain.target, color, BossBrain.CHARGE_WIDTH)


func _draw_text(text: String, y: float, size: int) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, 960, size)


func _draw_bar(at: Vector2, ratio: float, color: Color) -> void:
	draw_rect(Rect2(at, Vector2(300, 18)), Color(0.3, 0.3, 0.3))
	draw_rect(Rect2(at, Vector2(300 * ratio, 18)), color)
