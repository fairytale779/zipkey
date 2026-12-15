## 장소 한 곳 (낮 탐색). 뒤질 곳(spot)을 눌러서 찾음. 170x230 논리 픽셀을 2배로 그림.
## 장소에 art(배경 그림)가 있으면 그림을 깔고 뒤질 곳은 투명한 터치 영역. 없으면 kind 별 도형으로 그림.
## 그림은 플레이스홀더: kind 별로 단순 도형.
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

signal spot_tapped(spot_id: String)
signal npc_tapped
signal ground_tapped(index: int)  ## 바닥에 내려놓은 물건

const ItemArt := preload("res://scripts/art/item_art.gd")

const S := 2.0
const INK := Color("#2d2a3e")

var place: Dictionary = {}
const LW := 170.0
const LH := 230.0

var ground_y := 180.0
var _tex_cache := {}
var weather := "sunny"  ## 날씨 그림(<장소>_<날씨>.png)이 있으면 그걸 씀
var haze := 0.0  ## 배경 그림 위 흰 안개 (map.placeHaze)
var glint: Dictionary = {}  ## spot id → true (반짝임)
var footprints: Array = []  ## 눈 오는 날 발자국이 이어진 자리 id
var ground: Array = []  ## 바닥에 내려놓은 물건 [{id, x}] (x 는 논리 좌표)
var searched: Dictionary = {}  ## spot id → true (이미 뒤짐, 빈 곳)
var npc_rect := Rect2()  ## 논리 좌표. 비었으면 NPC 없음
var cat_node: TextureRect
var npc_node: TextureRect


func show_place(p: Dictionary, p_ground_y: float) -> void:
	place = p
	ground_y = float(p.get("floorY", p_ground_y))
	searched = {}
	queue_redraw()


## 날씨 그림의 물건 위치가 맑은 날과 다르면 장소의 weatherRects 를 씀.
func spot_rect(spot: Dictionary) -> Rect2:
	var r: Array = spot["rect"]
	if has_weather_art():
		r = place.get("weatherRects", {}).get(weather, {}).get(spot.get("id", ""), r)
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
	# 내려놓은 물건 → NPC → 반짝이 → 뒤질 곳 순서
	for i in ground.size():
		if ground_rect(i).grow(4).has_point(lp):
			ground_tapped.emit(i)
			accept_event()
			return
	if npc_rect.has_area() and npc_rect.has_point(lp):
		npc_tapped.emit()
		accept_event()
		return
	# 반짝이를 눌렀으면 꼭 그 자리 (다른 자리와 겹쳐도)
	var near := STAR_TAP
	var star := ""
	for s in place.get("spots", []):
		if glint.get(s["id"], false) and star_pos(s).distance_to(lp) <= near:
			near = star_pos(s).distance_to(lp)
			star = s["id"]
	if star != "":
		spot_tapped.emit(star)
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
	var tex := _texture(art_path(str(art.get("file", "")), weather))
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
		if searched.get(s["id"], false) and not glint.get(s["id"], false):
			draw_string(get_theme_default_font(), Vector2(r.get_center().x - 3, maxf(r.position.y - 1, 7.0)), "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, INK.lerp(Color.WHITE, 0.4))
		if int(s.get("reach", 1)) > 1:
			draw_string(get_theme_default_font(), Vector2(maxf(r.position.x, 1.0), maxf(r.position.y - 1, 7.0)), "↑".repeat(int(s["reach"]) - 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#5b8ccf"))
	draw_rect(Rect2(0, 0, LW, LH), INK, false, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 날씨 그림 경로. 없으면 원래(맑은 날) 그림.
static func art_path(file: String, w: String) -> String:
	var p := weather_path(file, w)
	return p if p != "" and ResourceLoader.exists(p) else file


static func weather_path(file: String, w: String) -> String:
	return "%s_%s.%s" % [file.get_basename(), w, file.get_extension()] if file != "" and w != "sunny" else ""


## 지금 장소에 오늘 날씨 그림이 따로 있는지.
func has_weather_art() -> bool:
	var f := str(place.get("art", {}).get("file", ""))
	return art_path(f, weather) != f


func _texture(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


const STAR_TAP := 9.0  ## 반짝이 누르는 반경 (논리 px)


## 반짝이 자리: 뒤질 곳 가운데.
func star_pos(s: Dictionary) -> Vector2:
	return spot_rect(s).get_center()


## 바닥에 내려놓은 물건이 놓인 네모 (논리 좌표).
func ground_rect(i: int) -> Rect2:
	var y := minf(ground_y + 16.0, LH - 6.0)
	return Rect2(float(ground[i]["x"]) - 8.0, y - 15.0, 16.0, 15.0)


## 반짝이와 바닥 물건. 의뢰 목록 종이보다 위에 그려서 안 가려지게 따로 둔 층.
class Marks extends Control:
	var pv: Control
	var _items := {}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var t := Time.get_ticks_msec() / 180.0
		for s in pv.place.get("spots", []):
			if pv.glint.get(s["id"], false):
				_star(pv.star_pos(s) * S, 12.0 + sin(t) * 2.5)
		for i in pv.ground.size():
			var id := str(pv.ground[i]["id"])
			if not _items.has(id):
				_items[id] = ImageTexture.create_from_image(ItemArt.render(id))
			var tex: Texture2D = _items[id]
			var r: Rect2 = pv.ground_rect(i)
			var foot := Vector2(r.get_center().x, r.end.y) * S
			draw_set_transform(foot, 0.0, Vector2(1.0, 0.35))
			draw_circle(Vector2.ZERO, 15.0, Color(0.18, 0.12, 0.1, 0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var sz := tex.get_size() * 3.0
			draw_texture_rect(tex, Rect2((foot - Vector2(sz.x * 0.5, sz.y + 1.0 + absf(sin(t * 0.5)) * 3.0)).floor(), sz), false)
			_star(foot + Vector2(sz.x * 0.5, -sz.y), 4.0 + sin(t + i) * 1.5)

	func _star(c: Vector2, r: float) -> void:
		var q := r * 0.28
		var pts := PackedVector2Array()
		for i in 8:
			pts.append(c + Vector2.from_angle(TAU * i / 8.0 - PI / 2.0) * (r if i % 2 == 0 else q))
		draw_colored_polygon(pts, Color("#ffd84d"))
		pts.append(pts[0])
		draw_polyline(pts, INK, 1.0)
		draw_circle(c, 1.5, Color.WHITE)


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
