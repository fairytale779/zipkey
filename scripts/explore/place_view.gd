## 장소 한 곳 (낮 탐색). 뒤질 곳(spot)을 눌러서 찾음. 170x230 논리 픽셀을 2배로 그림.
## 장소에 art(배경 그림)가 있으면 그림을 깔고 뒤질 곳은 투명한 터치 영역. 없으면 kind 별 도형으로 그림.
## 그림은 플레이스홀더: kind 별로 단순 도형.
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

signal spot_tapped(spot_id: String)
signal npc_tapped

const S := 2.0
const INK := Color("#2d2a3e")

var place: Dictionary = {}
const LW := 170.0
const LH := 230.0

var ground_y := 180.0
var _tex_cache := {}
var haze := 0.0  ## 배경 그림 위 흰 안개 (map.placeHaze)
var glint: Dictionary = {}  ## spot id → true (반짝임)
var footprints: Array = []  ## 눈 오는 날 발자국이 이어진 자리 id
var searched: Dictionary = {}  ## spot id → true (이미 뒤짐, 빈 곳)
var npc_rect := Rect2()  ## 논리 좌표. 비었으면 NPC 없음
var cat_node: TextureRect
var npc_node: TextureRect


func show_place(p: Dictionary, p_ground_y: float) -> void:
	place = p
	ground_y = float(p.get("floorY", p_ground_y))
	searched = {}
	queue_redraw()


func spot_rect(spot: Dictionary) -> Rect2:
	var r: Array = spot["rect"]
	return Rect2(r[0], r[1], r[2], r[3])


## 뒤질 곳 아래 (고양이가 서는 자리), 화면 좌표.
func stand_pos(spot_id: String) -> Vector2:
	for s in place.get("spots", []):
		if s["id"] == spot_id:
			var r := spot_rect(s)
			return Vector2(r.get_center().x, ground_y) * S
	return Vector2(float(place.get("enterX", 85)), ground_y) * S


func _gui_input(e: InputEvent) -> void:
	var pressed: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) \
		or (e is InputEventScreenTouch and e.pressed)
	if not pressed:
		return
	var lp: Vector2 = e.position / S
	if npc_rect.has_area() and npc_rect.has_point(lp):
		npc_tapped.emit()
		accept_event()
		return
	# 작은 것부터 (겹치면 위에 있는 작은 곳 우선)
	var best := ""
	var best_area := INF
	for s in place.get("spots", []):
		var r := spot_rect(s).grow(4)
		if r.has_point(lp) and r.get_area() < best_area:
			best_area = r.get_area()
			best = s["id"]
	if best != "":
		spot_tapped.emit(best)
		accept_event()


func _process(_d: float) -> void:
	if not glint.is_empty():
		queue_redraw()


func _draw() -> void:
	if place.is_empty():
		return
	var art: Dictionary = place.get("art", {})
	var tex := _texture(str(art.get("file", "")))
	if tex != null:
		var crop := float(art.get("cropY", 0))
		draw_texture_rect_region(tex, Rect2(0, 0, LW * S, LH * S), Rect2(0, crop, LW * S, LH * S))
		draw_rect(Rect2(0, 0, LW * S, LH * S), Color(1, 1, 1, haze))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))
	if tex == null:
		var wall := Color(str(place.get("wall", "#f6e3c8")))
		var ground := Color(str(place.get("ground", "#c9b9a6")))
		draw_rect(Rect2(0, 0, LW, ground_y), wall)
		draw_rect(Rect2(0, ground_y, LW, LH - ground_y), ground)
		draw_rect(Rect2(0, ground_y, LW, 1), INK)
		draw_set_transform(Vector2(0, float(place.get("decorY", 0)) * S), 0.0, Vector2(S, S))
		_decor(str(place["id"]), wall)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))
		for s in place.get("spots", []):
			_draw_spot(s)
	_draw_footprints()
	for s in place.get("spots", []):
		var r := spot_rect(s)
		if glint.get(s["id"], false):
			_star(Vector2(r.end.x - 2, r.position.y + 2))
		elif searched.get(s["id"], false):
			draw_string(get_theme_default_font(), Vector2(r.get_center().x - 3, maxf(r.position.y - 1, 7.0)), "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, INK.lerp(Color.WHITE, 0.4))
		if int(s.get("reach", 1)) > 1:
			draw_string(get_theme_default_font(), Vector2(maxf(r.position.x, 1.0), maxf(r.position.y - 1, 7.0)), "↑".repeat(int(s["reach"]) - 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#5b8ccf"))
	draw_rect(Rect2(0, 0, LW, LH), INK, false, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _texture(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


func _star(c: Vector2) -> void:
	var t := Time.get_ticks_msec() / 180.0
	var r := 2.5 + sin(t) * 1.0
	draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color("#ffcc4d"), 1.0)
	draw_line(c - Vector2(0, r), c + Vector2(0, r), Color("#ffcc4d"), 1.0)
	draw_rect(Rect2(c - Vector2(0.5, 0.5), Vector2(1, 1)), Color.WHITE)


## 장소 배경 장식.
func _decor(id: String, wall: Color) -> void:
	match id:
		"home":
			_door(Rect2(70, 56, 24, 44), Color("#8a5a3b"))
			_window(Rect2(10, 24, 26, 20))
		"alley":
			_window(Rect2(12, 20, 22, 18))
			_window(Rect2(46, 20, 22, 18))
			for x in [0, 60, 120]:
				draw_rect(Rect2(x, 54, 46, 1), wall.darkened(0.12))
		"pcbang":
			draw_rect(Rect2(46, 8, 40, 16), INK)
			draw_string(get_theme_default_font(), Vector2(52, 20), "PC방", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#7ef0d0"))
			for x in [8, 120, 150]:
				draw_rect(Rect2(x, 40, 2, 2), Color("#ff7ad9"))
		"board":
			draw_circle(Vector2(140, 24), 10, Color("#ffe066"))
			draw_rect(Rect2(0, 60, 170, 40), Color("#a9d18e"))
		"store":
			draw_rect(Rect2(36, 10, 100, 12), Color("#7ec8a8"))
			draw_string(get_theme_default_font(), Vector2(68, 20), "편의점", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
			draw_rect(Rect2(40, 26, 92, 34), Color("#bfe3ef"))
			draw_rect(Rect2(40, 26, 92, 34), INK, false, 1.0)
			draw_rect(Rect2(86, 26, 1, 34), INK)
		"park":
			draw_circle(Vector2(150, 20), 9, Color("#ffe066"))
			draw_rect(Rect2(0, 70, 170, 30), Color("#a9d18e"))
		"market":
			for i in 8:
				var x := 10 + i * 20
				draw_circle(Vector2(x, 14 + (i % 2) * 3), 3, Color("#ff9f6b"))
			draw_line(Vector2(0, 10), Vector2(170, 10), INK, 1.0)
		"company":
			draw_rect(Rect2(40, 6, 90, 94), Color("#8ea3c0"))
			draw_rect(Rect2(40, 6, 90, 94), INK, false, 1.0)
			for y in range(14, 80, 16):
				for x in range(48, 124, 18):
					draw_rect(Rect2(x, y, 12, 10), Color("#e3f5fb"))
			_door(Rect2(74, 76, 22, 24), Color("#5b6478"))


func _door(r: Rect2, c: Color) -> void:
	draw_rect(r.grow(1), INK)
	draw_rect(r, c)
	draw_rect(Rect2(r.end.x - 5, r.get_center().y, 2, 2), Color("#ffd95e"))


func _window(r: Rect2) -> void:
	draw_rect(r.grow(1), INK)
	draw_rect(r, Color("#fdf3d8"))
	draw_rect(Rect2(r.get_center().x, r.position.y, 1, r.size.y), INK)


## 뒤질 곳 그림.
## 눈 위 발자국: 화면 아래 가운데에서 자리까지 작은 발바닥 점.
func _draw_footprints() -> void:
	if footprints.is_empty():
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var start := Vector2(LW * S * 0.5, LH * S - 14)
	for s in place.get("spots", []):
		if not footprints.has(s["id"]):
			continue
		var target := spot_rect(s).get_center() * S
		var n := maxi(3, int(start.distance_to(target) / 22.0))
		var dir := (target - start).normalized()
		var side := Vector2(-dir.y, dir.x) * 4.0
		for i in range(1, n):
			var pt := start.lerp(target, float(i) / n) + (side if i % 2 == 0 else -side)
			draw_circle(pt, 4.0, Color(0.25, 0.3, 0.48, 0.85))
			for k in [-1, 0, 1]:
				draw_circle(pt + dir * 6.0 + Vector2(-dir.y, dir.x) * k * 3.2, 1.7, Color(0.25, 0.3, 0.48, 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(S, S))


func _draw_spot(s: Dictionary) -> void:
	var r := spot_rect(s)
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	match str(s.get("kind", "box")):
		"pot":
			_box(Rect2(x + 2, y + h * 0.5, w - 4, h * 0.5), Color("#c46a3c"))
			draw_circle(Vector2(x + w / 2, y + h * 0.35), w * 0.45, INK)
			draw_circle(Vector2(x + w / 2, y + h * 0.35), w * 0.45 - 1, Color("#6dbb6a"))
		"mailbox":
			_box(Rect2(x + w / 2 - 1, y + h * 0.5, 2, h * 0.5), Color("#6b6470"))
			_box(Rect2(x, y, w, h * 0.5), Color("#e0524a"))
		"box":
			_box(r, Color("#c99a5b"))
			draw_rect(Rect2(x + w / 2 - 1, y, 2, h * 0.4), Color("#e8c98d"))
			if h > 24:
				_box(Rect2(x + 4, y - 12, w - 10, 12), Color("#d4a86a"))
		"ledge":
			_box(r, Color("#a9443a"))
		"roof":
			_box(r, Color("#d0614c"))
			var tx := x
			while tx < r.end.x:
				draw_rect(Rect2(tx, y + 4, 2, 1), Color("#a9443a"))
				tx += 5
		"trash":
			_box(Rect2(x, y + 4, w, h - 4), Color("#8a8f99"))
			_box(Rect2(x - 1, y, w + 2, 4), Color("#6b7079"))
		"bike":
			draw_arc(Vector2(x + 8, r.end.y - 8), 7, 0, TAU, 16, INK, 2.0)
			draw_arc(Vector2(r.end.x - 8, r.end.y - 8), 7, 0, TAU, 16, INK, 2.0)
			draw_line(Vector2(x + 8, r.end.y - 8), Vector2(x + w / 2, y + 4), Color("#5b8ccf"), 2.0)
			draw_line(Vector2(x + w / 2, y + 4), Vector2(r.end.x - 8, r.end.y - 8), Color("#5b8ccf"), 2.0)
		"desk":
			_box(Rect2(x, y + h * 0.45, w, 4), Color("#8a6a4a"))
			_box(Rect2(x + 2, y + h * 0.45 + 4, 3, h * 0.55 - 4), Color("#6b5038"))
			_box(Rect2(r.end.x - 5, y + h * 0.45 + 4, 3, h * 0.55 - 4), Color("#6b5038"))
			_box(Rect2(x + w * 0.2, y, w * 0.6, h * 0.38), Color("#2a2a2e"))
			draw_rect(Rect2(x + w * 0.2 + 2, y + 2, w * 0.6 - 4, h * 0.38 - 4), Color("#5bd0f0"))
		"chair":
			_box(Rect2(x + 2, y, w - 4, h * 0.5), Color("#3a3a46"))
			_box(Rect2(x, y + h * 0.5, w, 4), Color("#3a3a46"))
			_box(Rect2(x + w / 2 - 1, y + h * 0.5 + 4, 2, h * 0.5 - 4), INK)
		"sofa":
			_box(Rect2(x, y, w, h * 0.5), Color("#9a4a5a"))
			_box(Rect2(x, y + h * 0.5, w, h * 0.5), Color("#b85c6e"))
		"board":
			_box(Rect2(x + 4, y + h, 2, ground_y - y - h), Color("#6b5038"))
			_box(Rect2(r.end.x - 6, y + h, 2, ground_y - y - h), Color("#6b5038"))
			_box(r, Color("#c9965b"))
			for i in 4:
				draw_rect(Rect2(x + 4 + i * 12, y + 4 + (i % 2) * 8, 9, 12), Color("#fdf3d8") if i != 2 else Color("#ffe066"))
		"bench":
			_box(Rect2(x, y, w, 4), Color("#b07a4a"))
			_box(Rect2(x + 2, y + 4, 2, h - 4), INK)
			_box(Rect2(r.end.x - 4, y + 4, 2, h - 4), INK)
		"bush", "tree":
			if s.get("kind") == "tree":
				_box(Rect2(r.get_center().x - 3, r.end.y, 6, ground_y - r.end.y), Color("#8a5a3b"))
			for i in 3:
				draw_circle(Vector2(x + w * (0.25 + i * 0.25), y + h * 0.55), h * 0.5, INK)
			for i in 3:
				draw_circle(Vector2(x + w * (0.25 + i * 0.25), y + h * 0.55), h * 0.5 - 1, Color("#5fae5c"))
		"pole":
			_box(Rect2(x + 3, y, 4, ground_y - y), Color("#8a8f99"))
			draw_line(Vector2(0, y + 6), Vector2(170, y + 2), INK, 1.0)
		"vending":
			_box(r, Color("#e0524a"))
			draw_rect(Rect2(x + 3, y + 4, w - 6, h * 0.45), Color("#fdf3d8"))
			for i in 3:
				draw_rect(Rect2(x + 4 + i * 6, y + h * 0.6, 3, 3), Color("#ffe066"))
		"table":
			draw_colored_polygon(PackedVector2Array([Vector2(x, y + 10), Vector2(x + w / 2, y), Vector2(r.end.x, y + 10)]), Color("#e0524a"))
			_box(Rect2(x + w / 2 - 1, y + 10, 2, h - 10), INK)
			_box(Rect2(x + 6, y + h * 0.6, w - 12, 3), Color("#f4f4f4"))
		"cart":
			draw_rect(Rect2(x, y, w, h * 0.6), INK, false, 1.0)
			for i in 4:
				draw_line(Vector2(x + i * w / 4.0, y), Vector2(x + i * w / 4.0, y + h * 0.6), INK, 1.0)
			draw_circle(Vector2(x + 4, r.end.y - 3), 2.5, INK)
			draw_circle(Vector2(r.end.x - 4, r.end.y - 3), 2.5, INK)
		"slide":
			_box(Rect2(x, y + 6, 4, h - 6), Color("#5b8ccf"))
			draw_line(Vector2(x + 2, y + 6), Vector2(r.end.x, r.end.y - 2), INK, 6.0)
			draw_line(Vector2(x + 2, y + 6), Vector2(r.end.x, r.end.y - 2), Color("#ffcc4d"), 4.0)
		"sand":
			_box(r, Color("#f1d9ae"))
			_box(Rect2(x + 30, y - 6, 8, 8), Color("#e0524a"))
		"swing":
			draw_line(Vector2(x, r.end.y), Vector2(x + 6, y), INK, 2.0)
			draw_line(Vector2(r.end.x, r.end.y), Vector2(r.end.x - 6, y), INK, 2.0)
			draw_line(Vector2(x + 6, y), Vector2(r.end.x - 6, y), INK, 2.0)
			for sx in [x + 12, r.end.x - 16]:
				draw_line(Vector2(sx, y), Vector2(sx, y + h * 0.6), INK, 1.0)
				draw_line(Vector2(sx + 4, y), Vector2(sx + 4, y + h * 0.6), INK, 1.0)
				_box(Rect2(sx - 1, y + h * 0.6, 7, 3), Color("#e0524a"))
		"stall":
			for i in int(w / 8):
				draw_rect(Rect2(x + i * 8, y, 8, 8), Color("#5b8ccf") if i % 2 == 0 else Color.WHITE)
			_box(Rect2(x, y + h * 0.55, w, h * 0.45), Color("#b07a4a"))
			for i in 3:
				draw_rect(Rect2(x + 6 + i * 14, y + h * 0.55 - 4, 10, 4), Color("#9cc3d9"))
		"crate":
			_box(r, Color("#b07a4a"))
			draw_line(r.position, r.end, Color("#8a5a3b"), 1.0)
			_box(Rect2(x + 4, y - 10, w - 8, 10), Color("#c4915e"))
		"basket":
			_box(r, Color("#d4a86a"))
			for i in 4:
				draw_rect(Rect2(x, y + i * 4 + 2, w, 1), Color("#a9844a"))
		_:
			_box(r, Color("#c99a5b"))


func _box(r: Rect2, c: Color) -> void:
	draw_rect(r.grow(1), INK)
	draw_rect(r, c)
