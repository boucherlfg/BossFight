extends Node2D
## Arena: owns the fight state and draws it.

const Health := preload("res://scripts/health.gd")
const BossBrain := preload("res://scripts/boss_brain.gd")

const ARENA := Rect2(20, 60, 920, 460)
const PLAYER_RADIUS := 14.0
const BOSS_RADIUS := 40.0
const PLAYER_SPEED := 260.0
const BOSS_SPEED := 110.0
const ATTACK_RANGE := 40.0
const ATTACK_DAMAGE := 10
const ATTACK_COOLDOWN := 0.35
const SLAM_DAMAGE := 25

var player_position: Vector2
var boss_position: Vector2
var player_health: Health
var boss_health: Health
var boss_brain: BossBrain
var attack_cooldown: float


func _ready() -> void:
	reset()


func reset() -> void:
	player_position = Vector2(200, 290)
	boss_position = Vector2(700, 290)
	player_health = Health.new(100)
	boss_health = Health.new(200)
	boss_brain = BossBrain.new()
	attack_cooldown = 0.0
	queue_redraw()


func is_over() -> bool:
	return player_health.is_dead() or boss_health.is_dead()


func _process(delta: float) -> void:
	if Input.is_physical_key_pressed(KEY_R):
		reset()
		return
	step(delta, _read_direction(), Input.is_physical_key_pressed(KEY_SPACE))


## One simulation tick, independent of the Input singleton.
func step(delta: float, direction: Vector2, attacking: bool) -> void:
	if is_over():
		return

	player_position = _clamp_to_arena(
		player_position + direction.limit_length(1.0) * PLAYER_SPEED * delta, PLAYER_RADIUS)

	attack_cooldown = maxf(attack_cooldown - delta, 0.0)
	var gap := player_position.distance_to(boss_position) - BOSS_RADIUS - PLAYER_RADIUS
	if attacking and attack_cooldown == 0.0 and gap <= ATTACK_RANGE:
		boss_health.damage(ATTACK_DAMAGE)
		attack_cooldown = ATTACK_COOLDOWN
		if boss_health.is_dead():
			queue_redraw()
			return

	if boss_brain.state == BossBrain.State.CHASE:
		boss_position = _clamp_to_arena(
			boss_position.move_toward(player_position, BOSS_SPEED * delta), BOSS_RADIUS)

	var distance := player_position.distance_to(boss_position)
	if boss_brain.step(delta, distance) and distance <= BossBrain.SLAM_RADIUS:
		player_health.damage(SLAM_DAMAGE)

	queue_redraw()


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
	var inner := ARENA.grow(-radius)
	return point.clamp(inner.position, inner.end)


func _draw() -> void:
	draw_rect(ARENA, Color(0.16, 0.16, 0.2))
	if boss_brain.state == BossBrain.State.WINDUP:
		draw_circle(boss_position, BossBrain.SLAM_RADIUS, Color(1, 0.2, 0.2, 0.25))
	draw_circle(boss_position, BOSS_RADIUS, Color(0.8, 0.25, 0.3))
	draw_circle(player_position, PLAYER_RADIUS, Color(0.3, 0.7, 1.0))

	_draw_bar(Vector2(20, 24), player_health.ratio(), Color(0.3, 0.7, 1.0))
	_draw_bar(Vector2(640, 24), boss_health.ratio(), Color(0.8, 0.25, 0.3))

	if is_over():
		var message := "You win! Press R" if boss_health.is_dead() else "You died. Press R"
		draw_string(ThemeDB.fallback_font, Vector2(0, 270), message,
			HORIZONTAL_ALIGNMENT_CENTER, 960, 40)


func _draw_bar(at: Vector2, ratio: float, color: Color) -> void:
	draw_rect(Rect2(at, Vector2(300, 18)), Color(0.3, 0.3, 0.3))
	draw_rect(Rect2(at, Vector2(300 * ratio, 18)), color)
