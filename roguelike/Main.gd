extends Node2D
## Deep Delve - a small turn-based dungeon roguelike, drawn entirely with code.

enum Tile { WALL, FLOOR, STAIRS }

const TILE_SIZE := 24
const MAP_W := 40
const MAP_H := 22
const HUD_Y := MAP_H * TILE_SIZE
const FOV_RADIUS := 8

const COLOR_WALL := Color("#2a2a33")
const COLOR_FLOOR := Color("#4a4a57")
const COLOR_FLOOR_DIM := Color("#26262e")
const COLOR_UNSEEN := Color("#0d0d10")
const COLOR_STAIRS := Color("#e8c35a")
const COLOR_PLAYER := Color("#63c8ff")
const COLOR_POTION := Color("#ff6fae")
const COLOR_SWORD := Color("#ffa64d")
const COLOR_SHIELD := Color("#6f9dff")

const MONSTER_TYPES := [
	{ "kind": "老鼠", "color": "#9bd46b", "hp": 6, "atk": 3, "def": 0, "xp": 4 },
	{ "kind": "哥布林", "color": "#71c7a5", "hp": 9, "atk": 4, "def": 1, "xp": 7 },
	{ "kind": "骷髅", "color": "#d8d8d8", "hp": 12, "atk": 5, "def": 2, "xp": 11 },
	{ "kind": "兽人", "color": "#e07b5f", "hp": 16, "atk": 7, "def": 3, "xp": 16 },
]

var map: Array = []
var explored: Array = []
var vis_tiles: Array = []
var rooms: Array = []
var monsters: Array = []
var items: Array = []
var player: Dictionary = {}
var floor_num := 1
var state := "playing"
var messages: Array = []
var turn_count := 0

var hud: CanvasLayer
var stats_label: Label
var log_labels: Array = []
var overlay: Control
var overlay_title: Label
var overlay_sub: Label


func _ready() -> void:
	_build_ui()
	_new_game()
	if OS.get_environment("DD_SMOKE") == "1":
		_run_smoke_test()


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	hud = CanvasLayer.new()
	hud.layer = 10
	add_child(hud)

	var bg := ColorRect.new()
	bg.color = Color("#14141a")
	bg.position = Vector2(0, HUD_Y)
	bg.size = Vector2(960, 640 - HUD_Y)
	hud.add_child(bg)

	stats_label = Label.new()
	stats_label.position = Vector2(12, HUD_Y + 6)
	stats_label.add_theme_font_size_override("font_size", 16)
	stats_label.add_theme_color_override("font_color", Color("#d7d7e0"))
	hud.add_child(stats_label)

	for i in 3:
		var l := Label.new()
		l.position = Vector2(12, HUD_Y + 32 + i * 20)
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color("#9a9aa8"))
		hud.add_child(l)
		log_labels.append(l)

	overlay = Control.new()
	overlay.position = Vector2.ZERO
	overlay.size = Vector2(960, 640)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.size = Vector2(960, 640)
	overlay.add_child(dim)

	overlay_title = Label.new()
	overlay_title.position = Vector2(0, 240)
	overlay_title.size = Vector2(960, 70)
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_title.add_theme_font_size_override("font_size", 42)
	overlay_title.add_theme_color_override("font_color", Color("#ffffff"))
	overlay.add_child(overlay_title)

	overlay_sub = Label.new()
	overlay_sub.position = Vector2(0, 318)
	overlay_sub.size = Vector2(960, 90)
	overlay_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_sub.add_theme_font_size_override("font_size", 18)
	overlay_sub.add_theme_color_override("font_color", Color("#c8c8d4"))
	overlay.add_child(overlay_sub)


func _update_ui() -> void:
	if state == "playing":
		stats_label.text = "HP %d/%d    攻击 %d    防御 %d    等级 %d    EXP %d/%d    药水 x%d    第 %d 层" % [
			player["hp"], player["max_hp"], player["atk"], player["def"],
			player["level"], player["xp"], player["xp_next"], player["potions"], floor_num,
		]
	else:
		stats_label.text = "HP %d/%d    等级 %d    到达深度：第 %d 层" % [
			player["hp"], player["max_hp"], player["level"], floor_num,
		]

	var shown := mini(messages.size(), log_labels.size())
	for i in log_labels.size():
		if i < shown:
			log_labels[i].text = messages[messages.size() - shown + i]
		else:
			log_labels[i].text = ""


func _log(msg: String) -> void:
	messages.append(msg)
	if messages.size() > 30:
		messages.pop_front()


# ---------------------------------------------------------------- game flow

func _new_game() -> void:
	floor_num = 1
	turn_count = 0
	state = "playing"
	overlay.visible = false
	messages.clear()
	player = {
		"pos": Vector2i(2, 2),
		"hp": 24, "max_hp": 24,
		"atk": 4, "def": 1,
		"level": 1, "xp": 0, "xp_next": 10,
		"potions": 2,
	}
	_generate_floor()
	_log("你踏入了地牢第 1 层。")
	_log("WASD / 方向键移动，撞向怪物即攻击，E 喝药，空格原地等待。")
	_refresh()


func _generate_floor() -> void:
	map = []
	explored = []
	vis_tiles = []
	for y in MAP_H:
		var row: Array = []
		var ex: Array = []
		var vi: Array = []
		for x in MAP_W:
			row.append(Tile.WALL)
			ex.append(false)
			vi.append(false)
		map.append(row)
		explored.append(ex)
		vis_tiles.append(vi)

	rooms.clear()
	monsters.clear()
	items.clear()

	var attempts := 0
	while rooms.size() < 9 and attempts < 300:
		attempts += 1
		var w := randi_range(5, 9)
		var h := randi_range(4, 6)
		var x := randi_range(1, MAP_W - w - 2)
		var y := randi_range(1, MAP_H - h - 2)
		var r := Rect2i(x, y, w, h)
		var overlaps := false
		for other in rooms:
			if (other as Rect2i).grow(1).intersects(r):
				overlaps = true
				break
		if overlaps:
			continue
		rooms.append(r)
		for yy in range(y, y + h):
			for xx in range(x, x + w):
				map[yy][xx] = Tile.FLOOR

	for i in range(1, rooms.size()):
		var a: Vector2i = (rooms[i - 1] as Rect2i).get_center()
		var b: Vector2i = (rooms[i] as Rect2i).get_center()
		if randf() < 0.5:
			_carve_h(a.x, b.x, a.y)
			_carve_v(a.y, b.y, b.x)
		else:
			_carve_v(a.y, b.y, a.x)
			_carve_h(a.x, b.x, b.y)

	var last_room: Rect2i = rooms[rooms.size() - 1]
	var stairs_pos: Vector2i = last_room.get_center()
	map[stairs_pos.y][stairs_pos.x] = Tile.STAIRS

	var start_room: Rect2i = rooms[0]
	player["pos"] = start_room.get_center()

	var count := mini(4 + floor_num * 2, 16)
	for i in count:
		var spot := _random_floor_tile(1)
		if spot == Vector2i(-1, -1):
			break
		monsters.append(_make_monster(spot))

	var potion_count := 2 + randi_range(0, 2)
	for i in potion_count:
		var spot2 := _random_floor_tile(0)
		if spot2 != Vector2i(-1, -1):
			items.append({ "pos": spot2, "type": "potion" })
	if randf() < 0.4:
		var spot3 := _random_floor_tile(0)
		if spot3 != Vector2i(-1, -1):
			items.append({ "pos": spot3, "type": "sword" })
	if randf() < 0.4:
		var spot4 := _random_floor_tile(0)
		if spot4 != Vector2i(-1, -1):
			items.append({ "pos": spot4, "type": "shield" })

	_recompute_fov()


func _make_monster(pos: Vector2i) -> Dictionary:
	var tier := clampi((floor_num - 1) / 2, 0, MONSTER_TYPES.size() - 1)
	var t: Dictionary = MONSTER_TYPES[tier]
	var bonus := floor_num - 1
	var hp := int(t["hp"]) + bonus * 2
	return {
		"pos": pos,
		"kind": t["kind"],
		"color": Color(t["color"]),
		"hp": hp,
		"max_hp": hp,
		"atk": int(t["atk"]) + bonus,
		"def": int(t["def"]) + int(bonus / 2.0),
		"xp": int(t["xp"]) + bonus,
	}


func _carve_h(x1: int, x2: int, y: int) -> void:
	for x in range(mini(x1, x2), maxi(x1, x2) + 1):
		if y >= 0 and y < MAP_H and x >= 0 and x < MAP_W:
			if map[y][x] == Tile.WALL:
				map[y][x] = Tile.FLOOR


func _carve_v(y1: int, y2: int, x: int) -> void:
	for y in range(mini(y1, y2), maxi(y1, y2) + 1):
		if y >= 0 and y < MAP_H and x >= 0 and x < MAP_W:
			if map[y][x] == Tile.WALL:
				map[y][x] = Tile.FLOOR


func _random_floor_tile(from_room: int) -> Vector2i:
	for attempt in 400:
		if rooms.size() <= from_room:
			return Vector2i(-1, -1)
		var idx := randi_range(from_room, rooms.size() - 1)
		var r: Rect2i = rooms[idx]
		var p := Vector2i(
			randi_range(r.position.x + 1, r.position.x + r.size.x - 2),
			randi_range(r.position.y + 1, r.position.y + r.size.y - 2),
		)
		if not _is_walkable(p):
			continue
		if p == player["pos"]:
			continue
		if _monster_at(p) != null:
			continue
		if _item_at(p) != null:
			continue
		return p
	return Vector2i(-1, -1)


func _is_walkable(p: Vector2i) -> bool:
	if p.x < 0 or p.y < 0 or p.x >= MAP_W or p.y >= MAP_H:
		return false
	return map[p.y][p.x] != Tile.WALL


func _monster_at(p: Vector2i) -> Variant:
	for m in monsters:
		if (m as Dictionary)["pos"] == p:
			return m
	return null


func _item_at(p: Vector2i) -> Variant:
	for it in items:
		if (it as Dictionary)["pos"] == p:
			return it
	return null


# ---------------------------------------------------------------- turns

func _player_step(dx: int, dy: int) -> void:
	if state != "playing":
		return
	var target: Vector2i = (player["pos"] as Vector2i) + Vector2i(dx, dy)
	var target_monster = _monster_at(target)
	if target_monster != null:
		_player_attack(target_monster)
	else:
		if not _is_walkable(target):
			return
		player["pos"] = target
		_pickup()
	turn_count += 1
	_monsters_turn()
	_recompute_fov()
	if state == "playing":
		_check_player_death()
	_refresh()


func _wait_turn() -> void:
	if state != "playing":
		return
	turn_count += 1
	_monsters_turn()
	_recompute_fov()
	if state == "playing":
		_check_player_death()
	_refresh()


func _drink_potion() -> void:
	if state != "playing":
		return
	if int(player["potions"]) <= 0:
		_log("你没有药水了。")
		_refresh()
		return
	if int(player["hp"]) >= int(player["max_hp"]):
		_log("生命值已满，不需要喝药。")
		_refresh()
		return
	player["potions"] = int(player["potions"]) - 1
	var heal := 10
	player["hp"] = mini(int(player["max_hp"]), int(player["hp"]) + heal)
	_log("你喝下一瓶药水，恢复 %d 点生命值。" % heal)
	turn_count += 1
	_monsters_turn()
	_recompute_fov()
	_check_player_death()
	_refresh()


func _player_attack(m: Dictionary) -> void:
	var dmg := maxi(1, int(player["atk"]) - int(m["def"]) + randi_range(-1, 1))
	m["hp"] = int(m["hp"]) - dmg
	if int(m["hp"]) <= 0:
		_log("你击杀了%s，获得 %d 点经验。" % [m["kind"], int(m["xp"])])
		monsters.erase(m)
		_gain_xp(int(m["xp"]))
	else:
		_log("你攻击%s，造成 %d 点伤害（剩余 %d）。" % [m["kind"], dmg, int(m["hp"])])


func _pickup() -> void:
	var it = _item_at(player["pos"] as Vector2i)
	if it == null:
		return
	items.erase(it)
	match String(it["type"]):
		"potion":
			player["potions"] = int(player["potions"]) + 1
			_log("你捡到一瓶药水。")
		"sword":
			player["atk"] = int(player["atk"]) + 1
			_log("你捡到一把利剑，攻击力 +1。")
		"shield":
			player["def"] = int(player["def"]) + 1
			_log("你捡到一面盾牌，防御力 +1。")

	var pp: Vector2i = player["pos"]
	if map[pp.y][pp.x] == Tile.STAIRS:
		_descend()


func _descend() -> void:
	floor_num += 1
	_log("你沿着楼梯下到了第 %d 层。" % floor_num)
	_generate_floor()
	_refresh()


func _gain_xp(amount: int) -> void:
	player["xp"] = int(player["xp"]) + amount
	while int(player["xp"]) >= int(player["xp_next"]):
		player["xp"] = int(player["xp"]) - int(player["xp_next"])
		player["level"] = int(player["level"]) + 1
		player["xp_next"] = int(player["xp_next"]) + 10
		player["max_hp"] = int(player["max_hp"]) + 6
		player["hp"] = int(player["max_hp"])
		player["atk"] = int(player["atk"]) + 1
		player["def"] = int(player["def"]) + 1
		_log("升级！你现在是 %d 级，属性全面提升。" % int(player["level"]))


func _monsters_turn() -> void:
	for m in monsters.duplicate():
		if state != "playing":
			return
		if not monsters.has(m):
			continue
		_monster_act(m as Dictionary)


func _monster_act(m: Dictionary) -> void:
	var mpos: Vector2i = m["pos"]
	var ppos: Vector2i = player["pos"]
	var delta := ppos - mpos
	var dist := absi(delta.x) + absi(delta.y)
	var can_see := dist <= 8 and _has_los(mpos, ppos)

	if dist == 1 and can_see:
		var dmg := maxi(1, int(m["atk"]) - int(player["def"]) + randi_range(-1, 1))
		player["hp"] = int(player["hp"]) - dmg
		_log("%s攻击你，造成 %d 点伤害。" % [m["kind"], dmg])
		return

	if can_see:
		var step := Vector2i(0, 0)
		if absi(delta.x) > absi(delta.y):
			step = Vector2i(signi(delta.x), 0)
		elif absi(delta.y) > absi(delta.x):
			step = Vector2i(0, signi(delta.y))
		else:
			step = Vector2i(signi(delta.x), 0)
		_try_monster_move(m, mpos, step)
	else:
		if randf() < 0.25:
			var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
			_try_monster_move(m, mpos, dirs[randi_range(0, 3)])


func _try_monster_move(m: Dictionary, from: Vector2i, step: Vector2i) -> void:
	if step == Vector2i.ZERO:
		return
	var target := from + step
	if not _is_walkable(target):
		return
	if target == player["pos"]:
		return
	if _monster_at(target) != null:
		return
	m["pos"] = target


func _check_player_death() -> void:
	if int(player["hp"]) > 0:
		return
	player["hp"] = 0
	state = "dead"
	overlay_title.text = "你死了"
	overlay_sub.text = "到达第 %d 层 · 等级 %d\n按 R 重新开始" % [floor_num, int(player["level"])]
	overlay.visible = true


# ---------------------------------------------------------------- vision

func _recompute_fov() -> void:
	for y in MAP_H:
		for x in MAP_W:
			vis_tiles[y][x] = false
	var ppos: Vector2i = player["pos"]
	vis_tiles[ppos.y][ppos.x] = true
	explored[ppos.y][ppos.x] = true
	for y in range(maxi(0, ppos.y - FOV_RADIUS), mini(MAP_H, ppos.y + FOV_RADIUS + 1)):
		for x in range(maxi(0, ppos.x - FOV_RADIUS), mini(MAP_W, ppos.x + FOV_RADIUS + 1)):
			if Vector2(x - ppos.x, y - ppos.y).length() > float(FOV_RADIUS):
				continue
			if _has_los(ppos, Vector2i(x, y)):
				vis_tiles[y][x] = true
				explored[y][x] = true


func _has_los(a: Vector2i, b: Vector2i) -> bool:
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	var x := a.x
	var y := a.y
	var guard := 0
	while guard < 200:
		guard += 1
		if x == b.x and y == b.y:
			return true
		if not (x == a.x and y == a.y):
			if x < 0 or y < 0 or x >= MAP_W or y >= MAP_H:
				return false
			if map[y][x] == Tile.WALL:
				return false
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy
	return false


# ---------------------------------------------------------------- drawing

func _refresh() -> void:
	_update_ui()
	queue_redraw()


func _draw() -> void:
	for y in MAP_H:
		for x in MAP_W:
			var c: Color
			if not explored[y][x]:
				c = COLOR_UNSEEN
			elif vis_tiles[y][x]:
				c = COLOR_WALL if map[y][x] == Tile.WALL else COLOR_FLOOR
			else:
				c = COLOR_FLOOR_DIM
			draw_rect(Rect2(x * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE), c, true)
			if explored[y][x] and vis_tiles[y][x] and map[y][x] == Tile.WALL:
				draw_rect(Rect2(x * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE), Color("#3a3a46"), false, 1.0)

	for y in MAP_H:
		for x in MAP_W:
			if not vis_tiles[y][x]:
				continue
			if map[y][x] == Tile.STAIRS:
				draw_circle(Vector2(x * TILE_SIZE + 12, y * TILE_SIZE + 12), 8.0, COLOR_STAIRS)

	for it in items:
		var ip: Vector2i = (it as Dictionary)["pos"]
		if not vis_tiles[ip.y][ip.x]:
			continue
		var c2 := COLOR_POTION
		match String((it as Dictionary)["type"]):
			"sword":
				c2 = COLOR_SWORD
			"shield":
				c2 = COLOR_SHIELD
		draw_circle(Vector2(ip.x * TILE_SIZE + 12, ip.y * TILE_SIZE + 12), 5.0, c2)

	for m in monsters:
		var mp: Vector2i = (m as Dictionary)["pos"]
		if not vis_tiles[mp.y][mp.x]:
			continue
		var rect := Rect2(mp.x * TILE_SIZE + 4, mp.y * TILE_SIZE + 4, TILE_SIZE - 8, TILE_SIZE - 8)
		draw_rect(rect, (m as Dictionary)["color"], true)
		var frac := float((m as Dictionary)["hp"]) / float((m as Dictionary)["max_hp"])
		draw_rect(Rect2(rect.position.x, rect.position.y - 3, rect.size.x * frac, 2), Color("#ff5555"), true)

	var ppos: Vector2i = player["pos"]
	var pc := Vector2(ppos.x * TILE_SIZE + 12, ppos.y * TILE_SIZE + 12)
	draw_circle(pc, 8.0, COLOR_PLAYER)
	draw_circle(pc, 4.0, Color("#cdefff"))


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if state == "dead":
			if key == KEY_R:
				_new_game()
			return
		match key:
			KEY_W, KEY_UP, KEY_KP_8:
				_player_step(0, -1)
			KEY_S, KEY_DOWN, KEY_KP_5, KEY_KP_2:
				_player_step(0, 1)
			KEY_A, KEY_LEFT, KEY_KP_4:
				_player_step(-1, 0)
			KEY_D, KEY_RIGHT, KEY_KP_6:
				_player_step(1, 0)
			KEY_SPACE, KEY_KP_0:
				_wait_turn()
			KEY_E:
				_drink_potion()
			_:
				pass
# ---------------------------------------------------------------- smoke test (headless)

func _run_smoke_test() -> void:
	var problems: Array = []
	if rooms.size() == 0:
		problems.append("no rooms generated")
	var pp: Vector2i = player["pos"]
	if not _is_walkable(pp):
		problems.append("player start not walkable: %s" % pp)
	if monsters.size() < 1:
		problems.append("no monsters spawned")

	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for i in 300:
		if state != "playing":
			break
		var d: Vector2i = dirs[randi_range(0, 3)]
		_player_step(d.x, d.y)
		if not _is_walkable(player["pos"]):
			problems.append("player walked into wall at %s" % player["pos"])
			break

	var m := _make_monster(player["pos"] + Vector2i(1, 0))
	monsters.append(m)
	var guard := 0
	while monsters.has(m) and guard < 60:
		guard += 1
		_player_attack(m)
	if monsters.has(m):
		problems.append("monster did not die after 60 hits")

	if state == "playing":
		var before := floor_num
		_descend()
		if floor_num != before + 1:
			problems.append("descend failed")

	var vis_count := 0
	for y in MAP_H:
		for x in MAP_W:
			if vis_tiles[y][x]:
				vis_count += 1
	if vis_count < 5:
		problems.append("fov too small: %d" % vis_count)

	print("SMOKE rooms=%d monsters=%d items=%d vis=%d floor=%d turn=%d hp=%d" % [
		rooms.size(), monsters.size(), items.size(), vis_count, floor_num, turn_count, int(player["hp"])
	])
	if problems.is_empty():
		print("SMOKE OK")
		get_tree().quit(0)
	else:
		print("SMOKE FAIL: ", problems)
		get_tree().quit(1)
