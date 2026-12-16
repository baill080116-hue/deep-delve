class_name Player
extends CharacterBody2D
## 玩家：跑、跳、踩怪。全部用图形绘制，没有贴图。

const SPEED := 290.0
const ACCEL := 2400.0
const AIR_ACCEL := 1500.0
const FRICTION := 3000.0
const GRAVITY := 2200.0
const JUMP_VELOCITY := -780.0
const MAX_FALL := 1100.0
const COYOTE_TIME := 0.10
const JUMP_BUFFER := 0.12

var main: Node = null
var active := false
var facing := 1
var coyote := 0.0
var buffer := 0.0
var invuln := 0.0
var anim_t := 0.0


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(22, 30)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	queue_redraw()


func _physics_process(delta: float) -> void:
	anim_t += delta
	if invuln > 0.0:
		invuln -= delta
	queue_redraw()

	if not active:
		velocity = Vector2.ZERO
		return

	var dir := 0.0
	if Input.is_action_pressed("move_left"):
		dir -= 1.0
	if Input.is_action_pressed("move_right"):
		dir += 1.0
	if dir != 0.0:
		facing = 1 if dir > 0.0 else -1
		var a := ACCEL if is_on_floor() else AIR_ACCEL
		velocity.x = move_toward(velocity.x, dir * SPEED, a * delta)
	else:
		var f := FRICTION if is_on_floor() else AIR_ACCEL * 0.6
		velocity.x = move_toward(velocity.x, 0.0, f * delta)

	# 重力
	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)

	# 土狼时间 / 跳跃缓冲
	if is_on_floor():
		coyote = COYOTE_TIME
	else:
		coyote = maxf(0.0, coyote - delta)

	if Input.is_action_just_pressed("jump"):
		buffer = JUMP_BUFFER
	else:
		buffer = maxf(0.0, buffer - delta)

	if buffer > 0.0 and coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		buffer = 0.0
		coyote = 0.0

	# 松手小跳
	if Input.is_action_just_released("jump") and velocity.y < -260.0:
		velocity.y = -260.0

	move_and_slide()

	# 顶砖块
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y > 0.5:
			var body := col.get_collider()
			if body != null and body.has_meta("block"):
				if main != null:
					main.on_head_bump(body)

	if global_position.y > 4000.0 and main != null:
		main.on_player_fell()


func stomp_bounce() -> void:
	velocity.y = -520.0


func hurt(respawn: bool) -> void:
	if invuln > 0.0:
		return
	invuln = 1.2
	velocity = Vector2(-facing * 220.0, -380.0)
	if respawn and main != null:
		main.on_player_died()


func _draw() -> void:
	if invuln > 0.0 and int(anim_t * 12.0) % 2 == 0:
		return
	var f := float(facing)
	# 鞋子
	draw_rect(Rect2(-10, 12, 9, 5), Color("#4a2c12"), true)
	draw_rect(Rect2(1, 12, 9, 5), Color("#4a2c12"), true)
	# 背带裤
	draw_rect(Rect2(-10, 0, 20, 14), Color("#2f6bd8"), true)
	draw_rect(Rect2(-10, 0, 20, 3), Color("#1f4fa8"), true)
	# 上衣 / 手臂
	draw_rect(Rect2(-12, -3, 24, 6), Color("#e03a3a"), true)
	# 脸
	draw_circle(Vector2(0, -10), 9.0, Color("#ffc9a0"))
	# 帽子
	draw_rect(Rect2(-10, -23, 20, 8), Color("#e03a3a"), true)
	draw_rect(Rect2(f * 6 - (6 if f > 0 else 0) - 4, -17, 10, 4), Color("#e03a3a"), true)
	# 眼睛
	var eye_x := f * 3.0
	draw_circle(Vector2(eye_x, -11), 2.2, Color("#20202a"))
	# 胡子
	draw_rect(Rect2(-6 + f * 2.0, -6, 9, 3), Color("#3b2a1a"), true)