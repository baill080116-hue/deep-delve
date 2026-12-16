extends Node2D
## 跳跃大冒险 / Jump Quest
## 马里奥式的横版平台跳跃 Demo。全部用几何图形绘制，没有贴图资源。

const TILE := 32
const ROWS := 15
const VIEW_W := 960.0
const VIEW_H := 640.0
const GRAVITY := 2200.0

enum St { TITLE, PLAY, CLEAR, GAMEOVER, WIN }

var state: St = St.TITLE
var grid: Array = []
var level_index := 0
var level_width := 0
var score := 0
var coins := 0
var lives := 3
var time := 0.0

var world: Node2D
var player: Player = null
var enemies: Array = []
var coins_list: Array = []
var floaters: Array = []
var flag_cell := Vector2i(0, 0)
var camera: Camera2D

var bg_layer: CanvasLayer
var bg_hills: Background
var bg_clouds: Background
var hud_layer: CanvasLayer
var coin_label: Label
var score_label: Label
var lives_label: Label
var level_label: Label
var overlay_layer: CanvasLayer
var overlay_bg: ColorRect
var overlay_title: Label
var overlay_sub: Label
var hint_label: Label


func _ready() -> void:
	_setup_input()
	_build_background()
	_build_hud()
	_build_overlay()
	_show_title()
	if OS.get_environment("DD_SMOKE") == "1":
		_run_smoke_test()


# ---------------------------------------------------------------- setup

func _setup_input() -> void:
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("jump", [KEY_SPACE, KEY_W, KEY_UP, KEY_Z])


func _add_key_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _build_background() -> void:
	bg_layer = CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)

	var sky := Background.new()
	sky.kind = Background.Kind.SKY
	bg_layer.add_child(sky)

	bg_hills = Background.new()
	bg_hills.kind = Background.Kind.HILLS
	bg_layer.add_child(bg_hills)

	bg_clouds = Background.new()
	bg_clouds.kind = Background.Kind.CLOUDS
	bg_layer.add_child(bg_clouds)


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)

	coin_label = _make_label(hud_layer, Vector2(20, 16), 22, Color("#ffffff"))
	score_label = _make_label(hud_layer, Vector2(220, 16), 22, Color("#ffffff"))
	level_label = _make_label(hud_layer, Vector2(470, 16), 22, Color("#ffffff"))
	lives_label = _make_label(hud_layer, Vector2(740, 16), 22, Color("#ffffff"))
	_update_hud()


func _make_label(parent: Node, pos: Vector2, size: int, color: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_overlay() -> void:
	overlay_layer = CanvasLayer.new()
	overlay_layer.layer = 20
	add_child(overlay_layer)

	overlay_bg = ColorRect.new()
	overlay_bg.color = Color(0.05, 0.08, 0.18, 0.82)
	overlay_bg.size = Vector2(VIEW_W, VIEW_H)
	overlay_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_layer.add_child(overlay_bg)

	overlay_title = Label.new()
	overlay_title.position = Vector2(0, 190)
	overlay_title.size = Vector2(VIEW_W, 90)
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_title.add_theme_font_size_override("font_size", 56)
	overlay_title.add_theme_color_override("font_color", Color("#ffe066"))
	overlay_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	overlay_title.add_theme_constant_override("shadow_offset_x", 4)
	overlay_title.add_theme_constant_override("shadow_offset_y", 4)
	overlay_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_layer.add_child(overlay_title)

	overlay_sub = Label.new()
	overlay_sub.position = Vector2(0, 300)
	overlay_sub.size = Vector2(VIEW_W, 200)
	overlay_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_sub.add_theme_font_size_override("font_size", 22)
	overlay_sub.add_theme_color_override("font_color", Color("#e8f0ff"))
	overlay_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_layer.add_child(overlay_sub)

	hint_label = Label.new()
	hint_label.position = Vector2(0, 560)
	hint_label.size = Vector2(VIEW_W, 40)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.add_theme_font_size_override("font_size", 18)
	hint_label.add_theme_color_override("font_color", Color("#9fb4d0"))
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_layer.add_child(hint_label)


func _show_overlay(title: String, sub: String, hint: String) -> void:
	overlay_bg.visible = true
	overlay_title.visible = true
	overlay_sub.visible = true
	hint_label.visible = true
	overlay_title.text = title
	overlay_sub.text = sub
	hint_label.text = hint


func _hide_overlay() -> void:
	overlay_bg.visible = false
	overlay_title.visible = false
	overlay_sub.visible = false
	hint_label.visible = false


func _show_title() -> void:
	state = St.TITLE
	_clear_world()
	_show_overlay(
		"跳跃大冒险",
		"A / D 或 ← → 移动\n空格 / W / ↑ 跳跃（按住跳更高）\n踩怪物头顶消灭它，收集金币，到达旗杆过关",
		"按 Enter 或点击鼠标开始游戏"
	)


func _start_game() -> void:
	score = 0
	coins = 0
	lives = 3
	level_index = 0
	_load_level(0)


# ---------------------------------------------------------------- level loading

func _load_level(idx: int) -> void:
	level_index = idx
	_clear_world()

	if idx == 0:
		grid = _build_level1()
	else:
		grid = _build_level2()
	level_width = grid[0].size()

	world = Node2D.new()
	add_child(world)

	_build_tiles()
	_build_coins()
	_build_enemies()
	_spawn_player()
	_build_camera()

	state = St.PLAY
	_hide_overlay()
	_update_hud()
	queue_redraw()


func _clear_world() -> void:
	if player != null and is_instance_valid(player):
		player.active = false
	if world != null and is_instance_valid(world):
		world.queue_free()
	world = null
	player = null
	camera = null
	enemies.clear()
	coins_list.clear()
	floaters.clear()


func _build_tiles() -> void:
	for y in ROWS:
		for x in level_width:
			var ch := String(grid[y][x])
			if not _is_solid(ch):
				continue
			var body := StaticBody2D.new()
			var shape := RectangleShape2D.new()
			shape.size = Vector2(TILE, TILE)
			var cs := CollisionShape2D.new()
			cs.shape = shape
			body.add_child(cs)
			body.position = _cell_pos(Vector2i(x, y))
			body.set_meta("block", true)
			body.set_meta("cell", Vector2i(x, y))
			world.add_child(body)


func _build_coins() -> void:
	for y in ROWS:
		for x in level_width:
			if String(grid[y][x]) == "o":
				coins_list.append(Vector2i(x, y))


func _build_enemies() -> void:
	for y in ROWS:
		for x in level_width:
			if String(grid[y][x]) == "E":
				var e := Enemy.new()
				e.dir = -1 if (x % 2 == 0) else 1
				e.position = _cell_pos(Vector2i(x, y))
				world.add_child(e)
				enemies.append(e)


func _spawn_player() -> void:
	player = Player.new()
	player.main = self
	player.position = _cell_pos(Vector2i(3, 10))
	world.add_child(player)
	player.active = true


func _build_camera() -> void:
	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_right = level_width * TILE
	camera.limit_top = -100
	camera.limit_bottom = ROWS * TILE + 140
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	player.add_child(camera)
	camera.enabled = true
	camera.make_current()


# ---------------------------------------------------------------- helpers

func _cell_pos(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE + TILE * 0.5, cell.y * TILE + TILE * 0.5)


func _cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(int(pos.x / TILE), int(pos.y / TILE))


func _is_solid(ch: String) -> bool:
	return ch in ["#", "B", "=", "?", "x", "p"]


func _update_hud() -> void:
	coin_label.text = "金币 %d" % coins
	score_label.text = "得分 %d" % score
	level_label.text = "关卡 %d / 2" % (level_index + 1)
	lives_label.text = "生命 %d" % lives


# ---------------------------------------------------------------- main loop

func _process(delta: float) -> void:
	time += delta
	if state == St.PLAY or state == St.CLEAR:
		queue_redraw()

	var cam_x := 0.0
	if camera != null and is_instance_valid(camera):
		cam_x = camera.get_screen_center_position().x
	bg_hills.position.x = -cam_x * 0.28
	bg_clouds.position.x = -cam_x * 0.5 + sin(time * 0.15) * 12.0

	for f in floaters.duplicate():
		f["t"] = float(f["t"]) + delta
		if float(f["t"]) > 0.7:
			floaters.erase(f)


func _physics_process(delta: float) -> void:
	if state != St.PLAY or player == null or not is_instance_valid(player):
		return

	_check_enemy_collisions()
	if state != St.PLAY:
		return
	_check_coins()
	_check_flag()


func _check_enemy_collisions() -> void:
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not (e as Enemy).alive:
			continue
		var dx := absf((e as Enemy).global_position.x - player.global_position.x)
		var dy := (e as Enemy).global_position.y - player.global_position.y
		if dx > 24.0 or dy < -14.0 or dy > 30.0:
			continue
		if player.velocity.y > 40.0 and player.global_position.y < (e as Enemy).global_position.y - 6.0:
			(e as Enemy).squash()
			player.stomp_bounce()
			score += 200
			floaters.append({ "pos": (e as Enemy).global_position + Vector2(0, -20), "t": 0.0, "text": "+200" })
			enemies.erase(e)
			_update_hud()
		else:
			player.hurt(true)
			return


func _check_coins() -> void:
	for c in coins_list.duplicate():
		var cp := _cell_pos(c)
		if player.global_position.distance_to(cp) < 26.0:
			coins_list.erase(c)
			coins += 1
			score += 100
			floaters.append({ "pos": cp, "t": 0.0, "text": "+100" })
			_update_hud()


func _check_flag() -> void:
	var fx := flag_cell.x * TILE + float(TILE) * 0.5
	if player.global_position.x > fx - 6.0:
		_on_level_clear()


func _on_level_clear() -> void:
	state = St.CLEAR
	player.active = false
	score += 1000
	_update_hud()
	if level_index + 1 < 2:
		_show_overlay("过关！", "本关得分 %d\n金币 %d 枚" % [score, coins], "按 Enter 进入下一关")
	else:
		state = St.WIN
		_show_overlay("通关！", "最终得分 %d\n金币 %d 枚\n生命 %d" % [score, coins, lives], "按 R 重新挑战")


func on_head_bump(body: Node) -> void:
	if not body.has_meta("cell"):
		return
	var cell: Vector2i = body.get_meta("cell")
	var ch := String(grid[cell.y][cell.x])
	if ch == "?":
		grid[cell.y][cell.x] = "x"
		coins += 1
		score += 100
		floaters.append({ "pos": _cell_pos(cell) + Vector2(0, -10), "t": 0.0, "text": "+100" })
		_update_hud()
		queue_redraw()
	elif ch == "=":
		floaters.append({ "pos": _cell_pos(cell), "t": 0.0, "text": "" })


func on_player_died() -> void:
	if state != St.PLAY:
		return
	lives -= 1
	_update_hud()
	if lives <= 0:
		state = St.GAMEOVER
		player.active = false
		_show_overlay("游戏结束", "最终得分 %d\n金币 %d 枚" % [score, coins], "按 R 重新开始")
	else:
		_show_overlay("啊哦…", "还剩 %d 条命" % lives, "按 Enter 重新挑战本关")


func on_player_fell() -> void:
	if state != St.PLAY:
		return
	on_player_died()


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	var is_click := false
	if event is InputEventMouseButton:
		is_click = (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if is_click:
		match state:
			St.TITLE:
				_start_game()
			St.CLEAR:
				_load_level(level_index + 1)
			St.GAMEOVER, St.WIN:
				_start_game()
		return

	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	match state:
		St.TITLE:
			if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
				_start_game()
		St.CLEAR:
			if key == KEY_ENTER or key == KEY_KP_ENTER:
				_load_level(level_index + 1)
		St.GAMEOVER, St.WIN:
			if key == KEY_R:
				_start_game()
		_:
			pass


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	_draw_tiles()
	_draw_flag()
	_draw_coins()
	_draw_floaters()


func _draw_tiles() -> void:
	var cam_x := 480.0
	if camera != null and is_instance_valid(camera):
		cam_x = camera.get_screen_center_position().x
	var x0 := maxi(0, int((cam_x - VIEW_W) / TILE))
	var x1 := mini(level_width - 1, int((cam_x + VIEW_W) / TILE))

	for y in ROWS:
		for x in range(x0, x1 + 1):
			var ch := String(grid[y][x])
			var r := Rect2(x * TILE, y * TILE, TILE, TILE)
			match ch:
				"#":
					var above := String(grid[y - 1][x]) if y > 0 else " "
					draw_rect(r, Color("#a4713e"), true)
					draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), Color("#8f5f33"), true)
					if not _is_solid(above):
						draw_rect(Rect2(r.position.x, r.position.y, TILE, 9), Color("#57c04a"), true)
						draw_rect(Rect2(r.position.x, r.position.y + 9, TILE, 3), Color("#3f9a37"), true)
				"B":
					draw_rect(r, Color("#b8b8c0"), true)
					draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), Color("#9c9ca8"), true)
					draw_rect(Rect2(r.position.x + 4, r.position.y + 4, TILE - 8, 3), Color("#d8d8e0"), true)
				"=":
					draw_rect(r, Color("#c06a2a"), true)
					draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(TILE, 2)), Color("#8f4a18"), true)
					draw_rect(Rect2(r.position + Vector2(0, 15), Vector2(TILE, 2)), Color("#8f4a18"), true)
					draw_rect(Rect2(r.position + Vector2(0, 30), Vector2(TILE, 2)), Color("#8f4a18"), true)
					draw_rect(Rect2(r.position + Vector2(15, 2), Vector2(2, 13)), Color("#8f4a18"), true)
					draw_rect(Rect2(r.position + Vector2(7, 17), Vector2(2, 13)), Color("#8f4a18"), true)
				"?":
					draw_rect(r, Color("#f2a33c"), true)
					draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), Color("#ffc46b"), true)
					draw_rect(r, Color("#c9801f"), false, 2.0)
					var font := ThemeDB.fallback_font
					draw_string(font, r.position + Vector2(8, 25), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#8a5200"))
				"x":
					draw_rect(r, Color("#7a6142"), true)
					draw_rect(Rect2(r.position + Vector2(2, 2), r.size - Vector2(4, 4)), Color("#66503a"), true)
				"p":
					draw_rect(r, Color("#2fa84f"), true)
					draw_rect(Rect2(r.position.x + 3, r.position.y, 6, TILE), Color("#4fd06e"), true)
					draw_rect(Rect2(r.position.x + TILE - 9, r.position.y, 6, TILE), Color("#1f7a38"), true)
					var above_p := String(grid[y - 1][x]) if y > 0 else " "
					if above_p != "p":
						draw_rect(Rect2(r.position.x - 3, r.position.y, TILE + 6, 10), Color("#39c25e"), true)
						draw_rect(Rect2(r.position.x - 3, r.position.y, TILE + 6, 3), Color("#6ee88a"), true)
				_:
					pass


func _draw_coins() -> void:
	var s := absf(cos(time * 3.2))
	for c in coins_list:
		var cp := _cell_pos(c)
		draw_set_transform(cp, 0.0, Vector2(maxf(0.18, s), 1.0))
		draw_circle(Vector2.ZERO, 10.0, Color("#f7c81e"))
		draw_circle(Vector2.ZERO, 6.0, Color("#ffe98a"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_flag() -> void:
	var base := Vector2(flag_cell.x * TILE + TILE * 0.5, (flag_cell.y + 1) * TILE)
	var top := base + Vector2(0, -7.0 * TILE)
	draw_rect(Rect2(base.x - 3, top.y, 6, base.y - top.y), Color("#d8d8e0"), true)
	draw_circle(top + Vector2(0, -6), 7.0, Color("#ffd23f"))
	var wave := sin(time * 3.0) * 6.0
	var pts := PackedVector2Array([
		top + Vector2(3, 4),
		top + Vector2(58 + wave, 16),
		top + Vector2(3, 34),
	])
	draw_colored_polygon(pts, Color("#e03a3a"))
	draw_rect(Rect2(base.x - 20, base.y - 6, 40, 6), Color("#7a6142"), true)


func _draw_floaters() -> void:
	var font := ThemeDB.fallback_font
	for f in floaters:
		var t := float(f["t"])
		var p: Vector2 = f["pos"] + Vector2(0, -70.0 * t)
		var a := clampf(1.0 - t / 0.7, 0.0, 1.0)
		var text := String(f["text"])
		if text != "":
			draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.9, 0.4, a))


# ---------------------------------------------------------------- levels

func _empty_grid(w: int) -> Array:
	var g: Array = []
	for y in ROWS:
		var row: Array = []
		for x in w:
			row.append(" ")
		g.append(row)
	return g


func _ground(g: Array, x0: int, x1: int, top: int) -> void:
	for x in range(x0, x1 + 1):
		if x < 0 or x >= g[0].size():
			continue
		for y in range(top, ROWS):
			g[y][x] = "#"


func _place(g: Array, x: int, y: int, ch: String) -> void:
	if x < 0 or x >= g[0].size() or y < 0 or y >= ROWS:
		return
	g[y][x] = ch


func _platform(g: Array, x: int, y: int, w: int, ch: String) -> void:
	for i in w:
		_place(g, x + i, y, ch)


func _coin_row(g: Array, x: int, y: int, n: int) -> void:
	for i in n:
		_place(g, x + i, y, "o")


func _pipe(g: Array, x: int, ground_top: int, height: int) -> void:
	for i in height:
		_place(g, x, ground_top - 1 - i, "p")


func _build_level1() -> Array:
	var g := _empty_grid(100)
	_ground(g, 0, 29, 12)
	_ground(g, 34, 59, 12)
	_ground(g, 64, 99, 12)

	_platform(g, 8, 9, 5, "B")
	_platform(g, 20, 7, 5, "B")
	_platform(g, 40, 9, 5, "B")
	_platform(g, 52, 6, 5, "B")
	_platform(g, 70, 9, 5, "B")
	_platform(g, 80, 7, 5, "B")

	_place(g, 15, 9, "?")
	_place(g, 16, 9, "?")
	_place(g, 17, 9, "=")
	_place(g, 18, 9, "=")
	_place(g, 45, 8, "?")
	_place(g, 86, 8, "?")

	_pipe(g, 26, 12, 2)
	_pipe(g, 66, 12, 2)

	_coin_row(g, 8, 7, 3)
	_coin_row(g, 20, 5, 3)
	_coin_row(g, 40, 7, 3)
	_coin_row(g, 52, 4, 3)
	_coin_row(g, 70, 7, 3)
	_coin_row(g, 80, 5, 3)
	_coin_row(g, 30, 8, 3)
	_coin_row(g, 61, 8, 3)

	_place(g, 12, 11, "E")
	_place(g, 22, 11, "E")
	_place(g, 42, 11, "E")
	_place(g, 48, 11, "E")
	_place(g, 68, 11, "E")
	_place(g, 78, 11, "E")
	_place(g, 90, 11, "E")

	_place(g, 94, 12, "F")
	flag_cell = Vector2i(94, 12)
	return g


func _build_level2() -> Array:
	var g := _empty_grid(120)
	_ground(g, 0, 22, 12)
	_ground(g, 27, 44, 12)
	_ground(g, 49, 63, 9)
	_ground(g, 68, 86, 12)
	_ground(g, 91, 119, 12)

	_platform(g, 10, 9, 4, "B")
	_platform(g, 30, 8, 4, "B")
	_platform(g, 52, 5, 4, "B")
	_platform(g, 70, 9, 4, "B")
	_platform(g, 95, 8, 4, "B")
	_platform(g, 104, 6, 5, "B")

	_place(g, 18, 9, "?")
	_place(g, 19, 9, "=")
	_place(g, 35, 9, "?")
	_place(g, 56, 4, "?")
	_place(g, 74, 8, "?")
	_place(g, 100, 7, "?")

	_pipe(g, 40, 12, 3)
	_pipe(g, 82, 12, 2)

	_coin_row(g, 10, 7, 3)
	_coin_row(g, 23, 7, 3)
	_coin_row(g, 30, 6, 3)
	_coin_row(g, 45, 8, 3)
	_coin_row(g, 52, 3, 3)
	_coin_row(g, 64, 6, 3)
	_coin_row(g, 70, 7, 3)
	_coin_row(g, 88, 7, 3)
	_coin_row(g, 95, 6, 3)
	_coin_row(g, 104, 4, 3)

	_place(g, 14, 11, "E")
	_place(g, 20, 11, "E")
	_place(g, 33, 11, "E")
	_place(g, 38, 11, "E")
	_place(g, 60, 8, "E")
	_place(g, 72, 11, "E")
	_place(g, 78, 11, "E")
	_place(g, 84, 11, "E")
	_place(g, 98, 11, "E")
	_place(g, 110, 11, "E")

	_place(g, 114, 12, "F")
	flag_cell = Vector2i(114, 12)
	return g

# ---------------------------------------------------------------- smoke test (headless CI)

func _run_smoke_test() -> void:
	var problems: Array = []
	for idx in 2:
		_load_level(idx)
		var w: int = level_width
		for y in ROWS:
			if grid[y].size() != w:
				problems.append("level %d row %d width %d != %d" % [idx, y, grid[y].size(), w])
				break
		var start_cell := _cell_of(player.global_position)
		if _is_solid(String(grid[start_cell.y][start_cell.x])):
			problems.append("level %d spawns inside solid" % idx)
		if flag_cell.x <= 0 or flag_cell.x >= w:
			problems.append("level %d bad flag cell" % idx)
		if enemies.size() < 3:
			problems.append("level %d too few enemies (%d)" % [idx, enemies.size()])
		if coins_list.size() < 5:
			problems.append("level %d too few coins (%d)" % [idx, coins_list.size()])
		var solid_count := 0
		for y in ROWS:
			for x in w:
				if _is_solid(String(grid[y][x])):
					solid_count += 1
		if solid_count < 100:
			problems.append("level %d too few solid tiles (%d)" % [idx, solid_count])

	var missing_audio: Array = []
	for an in ["coin", "jump", "stomp", "bump", "die", "clear", "gameover", "music"]:
		if load("res://audio/%s.wav" % an) == null:
			missing_audio.append(an)
	if not missing_audio.is_empty():
		problems.append("missing audio: %s" % str(missing_audio))
	var f: Font = load("res://fonts/NotoSansSC-Regular.otf")
	var cjk_ok: bool = f != null and f.has_char(0x8DF3)
	if not cjk_ok:
		problems.append("CJK font missing glyphs")

	print("SMOKE cjk=%s levels=2 enemies=%d coins=%d" % [str(cjk_ok), enemies.size(), coins_list.size()])
	if problems.is_empty():
		print("SMOKE OK")
		get_tree().quit(0)
	else:
		print("SMOKE FAIL: ", problems)
		get_tree().quit(1)
