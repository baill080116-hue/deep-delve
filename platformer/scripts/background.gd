class_name Background
extends Node2D
## 屏幕空间视差背景：天空 / 远山 / 云。

enum Kind { SKY, HILLS, CLOUDS }

var kind: Kind = Kind.SKY
var drift := 0.0

const VIEW_W := 960.0
const VIEW_H := 640.0


func _draw() -> void:
	match kind:
		Kind.SKY:
			_draw_sky()
		Kind.HILLS:
			_draw_hills()
		Kind.CLOUDS:
			_draw_clouds()


func _draw_sky() -> void:
	var bands := 32
	var top := Color("#4fa8e8")
	var bottom := Color("#cdeeff")
	for i in bands:
		var t := float(i) / float(bands - 1)
		var c := top.lerp(bottom, t)
		draw_rect(Rect2(0, VIEW_H * i / bands, VIEW_W, VIEW_H / bands + 1), c, true)


func _draw_hills() -> void:
	var far := Color("#7fc38a")
	var near := Color("#5aa96b")
	var x := -300.0
	var i := 0
	while x < VIEW_W + 400.0:
		var r := 130.0 + float((i * 37) % 70)
		draw_circle(Vector2(x, VIEW_H - 120.0), r, far)
		x += 210.0
		i += 1
	x = -150.0
	i = 0
	while x < VIEW_W + 400.0:
		var r2 := 110.0 + float((i * 53) % 60)
		draw_circle(Vector2(x, VIEW_H - 70.0), r2, near)
		x += 260.0
		i += 1


func _draw_clouds() -> void:
	var c := Color(1, 1, 1, 0.88)
	var positions := [
		Vector2(120, 110), Vector2(420, 70), Vector2(760, 140),
		Vector2(1050, 90), Vector2(1320, 130), Vector2(-120, 150),
	]
	for p in positions:
		var base: Vector2 = p + Vector2(drift, 0)
		draw_circle(base + Vector2(0, 0), 26, c)
		draw_circle(base + Vector2(28, 6), 20, c)
		draw_circle(base + Vector2(-28, 8), 18, c)
		draw_circle(base + Vector2(8, -14), 20, c)
		draw_rect(Rect2(base.x - 46, base.y + 2, 92, 16), c, true)