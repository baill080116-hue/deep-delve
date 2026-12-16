class_name Enemy
extends CharacterBody2D
## 走动的蘑菇怪：撞墙掉头，掉下关卡就消失。

const GRAVITY := 2000.0
const SPEED := 62.0
const MAX_FALL := 900.0

var dir := -1
var alive := true
var anim_t := 0.0


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(26, 24)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not alive:
		return
	anim_t += delta
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	velocity.x = dir * SPEED
	if is_on_wall():
		dir = -dir
		velocity.x = dir * SPEED
	move_and_slide()
	queue_redraw()


func squash() -> void:
	alive = false
	set_physics_process(false)
	velocity = Vector2.ZERO
	scale = Vector2(1.3, 0.4)
	queue_redraw()


func _draw() -> void:
	# 身体
	draw_circle(Vector2(0, -3), 15.0, Color("#a2632c"))
	draw_rect(Rect2(-15, -3, 30, 14), Color("#a2632c"), true)
	# 帽子上的斑点
	draw_circle(Vector2(-7, -9), 4.0, Color("#d8a05e"))
	draw_circle(Vector2(6, -6), 3.0, Color("#d8a05e"))
	# 眼睛
	draw_circle(Vector2(-5, -1), 4.0, Color("#f6f6f6"))
	draw_circle(Vector2(5, -1), 4.0, Color("#f6f6f6"))
	draw_circle(Vector2(-5 + dir * 1.2, -1), 2.0, Color("#1a1a22"))
	draw_circle(Vector2(5 + dir * 1.2, -1), 2.0, Color("#1a1a22"))
	# 脚
	var swing := sin(anim_t * 8.0) * 2.0
	draw_rect(Rect2(-12 + swing, 9, 9, 5), Color("#3a2412"), true)
	draw_rect(Rect2(4 - swing, 9, 9, 5), Color("#3a2412"), true)