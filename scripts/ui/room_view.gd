## 집사 방 (코드 그림). 아침·저녁·밤·홈 화면 배경이자 저녁 배치 슬롯 위치를 알려 줌.
## mode: "day" | "eve" | "night". decor: 집 꾸미기 slot → 아이템 정의 (data/decor.json, Decor.resolved).
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

const PALETTES := {
	"day": {"pane": "#bfe3ef", "tint": ""},
	"eve": {"pane": "#ffa766", "tint": "#ff8c3c18"},
	"night": {"pane": "#1f2550", "tint": ""},
}
const NIGHT := Color("#2a2850")

var mode := "day":
	set(v):
		mode = v
		queue_redraw()

## 슬롯 테두리를 강조할지 (저녁 배치 중).
var show_slots := false:
	set(v):
		show_slots = v
		queue_redraw()

var decor: Dictionary = {}:
	set(v):
		decor = v
		queue_redraw()

var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	# 전구 줄은 반짝임
	if _id("shelf") == "lights":
		_t += delta
		queue_redraw()


func floor_y() -> float:
	return floorf(size.y * 0.7)


## 저녁 배치 슬롯 영역 (로컬 좌표).
func slot_rect(id: String) -> Rect2:
	var fy := floor_y()
	match id:
		"pillow":
			return Rect2(12, fy - 70, 56, 30)
		"desk":
			return Rect2(size.x - 112, fy - 92, 60, 30)
		"floor":
			return Rect2(18, fy + 24, 68, 30)
	return Rect2()


## 가구 자리 가운데 x.
func furniture_x() -> float:
	return 44.0


## 캣타워 꼭대기 (고양이가 앉는 곳). 없으면 Vector2(-1, -1).
func perch_pos() -> Vector2:
	if decor.get("furniture", {}).get("perch", false):
		return Vector2(furniture_x(), floor_y() - 92)
	return Vector2(-1, -1)


func _id(slot: String) -> String:
	return str(decor.get(slot, {}).get("id", ""))


func _col(slot: String, key: String, fallback: String) -> Color:
	return _m(Color(str(decor.get(slot, {}).get("colors", {}).get(key, fallback))))


## 밤이면 어둡게.
func _m(c: Color) -> Color:
	return c.lerp(NIGHT, 0.62) if mode == "night" else c


func _box(r: Rect2, c: Color) -> void:
	draw_rect(r.grow(1), UiTheme.INK)
	draw_rect(r, _m(c))


func _draw() -> void:
	var p: Dictionary = PALETTES.get(mode, PALETTES["day"])
	var w := size.x
	var h := size.y
	var fy := floor_y()
	var ink := UiTheme.INK
	_draw_wall(w, fy)
	# 창문 + 커튼
	var win := Rect2(floorf(w * 0.5) - 44, 22, 88, 66)
	draw_rect(win.grow(1), ink)
	draw_rect(win, _m(Color("#fffdf6")))
	var pane := Color(p["pane"])
	draw_rect(Rect2(win.position + Vector2(4, 4), Vector2(38, 58)), pane)
	draw_rect(Rect2(win.position + Vector2(46, 4), Vector2(38, 58)), pane)
	if mode == "night":
		draw_rect(Rect2(win.position + Vector2(60, 12), Vector2(10, 10)), Color("#fff6c4"))
		draw_rect(Rect2(win.position + Vector2(65, 12), Vector2(5, 5)), pane)
		for s in [Vector2(10, 16), Vector2(24, 40), Vector2(52, 48), Vector2(16, 52)]:
			draw_rect(Rect2(win.position + s, Vector2(1, 1)), Color.WHITE)
	elif mode == "eve":
		draw_rect(Rect2(win.position + Vector2(4, 44), Vector2(80, 18)), Color("#ffd07a"))
	else:
		# 구름 한 점
		draw_rect(Rect2(win.position + Vector2(10, 14), Vector2(18, 5)), Color.WHITE)
		draw_rect(Rect2(win.position + Vector2(14, 11), Vector2(9, 3)), Color.WHITE)
	_draw_curtain(win)
	_draw_wall_item(Rect2(18, 30, 34, 44))
	_draw_floor(w, h, fy)
	if mode == "day":
		# 창문으로 들어온 햇빛
		var lx := win.position.x
		draw_colored_polygon(PackedVector2Array([Vector2(lx + 6, fy + 1), Vector2(lx + 82, fy + 1), Vector2(lx + 104, h), Vector2(lx + 22, h)]), Color(1, 1, 0.85, 0.22))
	_draw_rug(w, h, fy)
	# 침대 (왼쪽)
	var bed := Rect2(6, fy - 40, 140, 44)
	_box(Rect2(bed.position.x, bed.position.y - 22, 8, 66), Color("#8a5a3b"))
	_box(bed, Color("#b97f4f"))
	var blanket := Color("#8fb8de") if mode != "night" else Color("#5b6fa8")
	draw_rect(Rect2(bed.position + Vector2(40, -10), Vector2(100, 22)).grow(1), ink)
	draw_rect(Rect2(bed.position + Vector2(40, -10), Vector2(100, 22)), blanket)
	for i in 4:
		draw_rect(Rect2(bed.position + Vector2(48 + i * 24, -6), Vector2(6, 6)), blanket.lightened(0.3))
	_box(Rect2(bed.position + Vector2(12, -14), Vector2(34, 14)), Color("#fffdf6"))
	# 책상 (오른쪽)
	var desk := Rect2(w - 130, fy - 62, 122, 6)
	_draw_shelf(desk)
	_box(desk, Color("#a26a3f"))
	for lx in [desk.position.x + 4, desk.end.x - 10]:
		_box(Rect2(lx, desk.end.y, 6, fy - desk.end.y), Color("#a26a3f"))
	var lap := Rect2(desk.position.x + 66, desk.position.y - 22, 30, 20)
	draw_rect(lap.grow(1), ink)
	draw_rect(lap, Color("#55505e"))
	draw_rect(lap.grow(-3), Color("#9fd0ff") if mode == "night" else Color("#d6eef7"))
	# 머그컵
	_box(Rect2(desk.position.x + 102, desk.position.y - 9, 8, 9), Color("#ff8a65"))
	if mode == "night":
		var lamp := Vector2(desk.position.x + 18, desk.position.y - 24)
		draw_rect(Rect2(lamp, Vector2(4, 24)), Color("#c58b3e"))
		draw_rect(Rect2(lamp + Vector2(-8, -8), Vector2(20, 10)).grow(1), ink)
		draw_rect(Rect2(lamp + Vector2(-8, -8), Vector2(20, 10)), Color("#ffd95e"))
		draw_circle(lamp + Vector2(2, 10), 70, Color(1.0, 0.85, 0.37, 0.12))
	_draw_furniture(fy)
	_draw_plant(w, fy)
	if p["tint"] != "":
		draw_rect(Rect2(0, 0, w, h), Color(p["tint"]))
	if show_slots:
		for id in ["pillow", "desk", "floor"]:
			_dashed(slot_rect(id), UiTheme.ORANGE if id == "pillow" else ink)
	draw_rect(Rect2(0, 0, w, h), ink, false, 1.0)


# ---- 벽·바닥 ----

func _draw_wall(w: float, fy: float) -> void:
	var base := _col("wallpaper", "wall", "#f6e3c8")
	var line := _col("wallpaper", "line", "#ecd3b2")
	draw_rect(Rect2(0, 0, w, fy), base)
	match str(decor.get("wallpaper", {}).get("pattern", "stripe")):
		"dots":
			for y in range(8, int(fy), 14):
				for x in range(6 + (y / 14 % 2) * 7, int(w), 14):
					draw_rect(Rect2(x, y, 3, 3), line)
		"check":
			for y in range(0, int(fy), 16):
				for x in range(0, int(w), 16):
					if (x / 16 + y / 16) % 2 == 0:
						draw_rect(Rect2(x, y, 16, 16), line)
		"stars":
			for y in range(10, int(fy), 22):
				for x in range(8 + (y / 22 % 2) * 11, int(w), 22):
					draw_rect(Rect2(x, y - 2, 1, 5), line)
					draw_rect(Rect2(x - 2, y, 5, 1), line)
		"paws":
			for y in range(10, int(fy), 24):
				for x in range(10 + (y / 24 % 2) * 12, int(w), 24):
					draw_rect(Rect2(x, y + 2, 5, 4), line)
					for dx in [-1, 2, 5]:
						draw_rect(Rect2(x + dx, y - 1, 2, 2), line)
		_:
			var x := 8.0
			while x < w:
				draw_rect(Rect2(x, 0, 1, fy), line)
				x += 16.0
	# 걸레받이
	draw_rect(Rect2(0, fy - 4, w, 4), _m(Color("#fffdf6")))


func _draw_floor(w: float, h: float, fy: float) -> void:
	var base := _col("floor", "floor", "#d9a86c")
	var line := _col("floor", "line", "#c79457")
	draw_rect(Rect2(0, fy, w, h - fy), base)
	draw_rect(Rect2(0, fy, w, 1), UiTheme.INK)
	match str(decor.get("floor", {}).get("pattern", "planks")):
		"check":
			for y in range(int(fy) + 1, int(h), 14):
				for x in range(0, int(w), 14):
					if ((x / 14) + (y - int(fy)) / 14) % 2 == 0:
						draw_rect(Rect2(x, y, 14, 14), line)
		"dots":
			for y in range(int(fy) + 6, int(h), 10):
				for x in range(4 + ((y - int(fy)) / 10 % 2) * 5, int(w), 10):
					draw_rect(Rect2(x, y, 2, 2), line)
		_:
			var py := fy + 14
			var row := 0
			while py < h:
				draw_rect(Rect2(0, py, w, 1), line)
				var off := 40.0 if row % 2 == 0 else 80.0
				var x := off
				while x < w:
					draw_rect(Rect2(x, py - 13, 1, 13), line)
					x += 120.0
				py += 14
				row += 1


# ---- 꾸미기 아이템 ----

func _draw_curtain(win: Rect2) -> void:
	var it: Dictionary = decor.get("window", {})
	if not it.has("colors"):
		return
	var main := _col("window", "main", "#ffd84d")
	var dark := _col("window", "dark", "#e6b52e")
	var top := win.position.y - 6
	for side in [win.position.x - 12, win.end.x - 4]:
		var r := Rect2(side, top, 16, win.size.y + 18)
		draw_rect(r.grow(1), UiTheme.INK)
		draw_rect(r, main)
		for i in 3:
			draw_rect(Rect2(r.position.x + 3 + i * 5, r.position.y + 2, 1, r.size.y - 4), dark)
		draw_rect(Rect2(r.position.x - 1, r.position.y + r.size.y * 0.55, 18, 3), dark)
	var val := Rect2(win.position.x - 14, top - 4, win.size.x + 28, 8)
	draw_rect(val.grow(1), UiTheme.INK)
	draw_rect(val, main)
	var x := val.position.x + 2
	while x < val.end.x - 4:
		draw_rect(Rect2(x, val.end.y, 4, 2), main)
		x += 8


func _draw_wall_item(r: Rect2) -> void:
	var ink := UiTheme.INK
	match _id("wall"):
		"poster_job":
			_box(r, Color("#fffdf6"))
			draw_rect(Rect2(r.position + Vector2(4, 4), Vector2(26, 8)), _m(Color("#ff5d47")))
			for i in 4:
				draw_rect(Rect2(r.position + Vector2(4, 18 + i * 6), Vector2(26, 2)), _m(Color("#c9bfb2")))
		"poster_cat":
			_box(r, Color("#f7b8c8"))
			var c := r.get_center() + Vector2(0, 4)
			draw_circle(c, 9, _m(Color("#2d2a3e")))
			for sx in [-1, 1]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(sx * 8, -4), c + Vector2(sx * 9, -15), c + Vector2(sx * 2, -8)]), _m(Color("#2d2a3e")))
			draw_rect(Rect2(c + Vector2(-4, -2), Vector2(2, 2)), _m(Color("#ffd84d")))
			draw_rect(Rect2(c + Vector2(2, -2), Vector2(2, 2)), _m(Color("#ffd84d")))
			draw_rect(Rect2(r.position + Vector2(4, r.size.y - 7), Vector2(r.size.x - 8, 3)), _m(Color("#fffdf6")))
		"clock":
			var c := r.get_center()
			draw_circle(c, 16, ink)
			draw_circle(c, 14, _m(Color("#8fc3e8")))
			draw_circle(c, 11, _m(Color("#fffdf6")))
			draw_line(c, c + Vector2(0, -8), ink, 2.0)
			draw_line(c, c + Vector2(6, 0), ink, 2.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(14, 0), c + Vector2(22, -6), c + Vector2(22, 6)]), _m(Color("#8fc3e8")))
		"frame":
			_box(r, Color("#a26a3f"))
			draw_rect(r.grow(-3), _m(Color("#dff0f7")))
			draw_rect(Rect2(r.position + Vector2(3, r.size.y - 12), Vector2(r.size.x - 6, 9)), _m(Color("#a9d18e")))
			draw_circle(r.position + Vector2(12, r.size.y - 16), 5, _m(Color("#6b4630")))
			draw_circle(r.position + Vector2(23, r.size.y - 13), 4, _m(Color("#f39a2e")))
			draw_circle(r.position + Vector2(17, 10), 2, _m(Color("#ff8a9a")))


func _draw_shelf(desk: Rect2) -> void:
	var x0 := desk.position.x + 6
	var x1 := desk.end.x - 6
	var y := maxf(8.0, desk.position.y - 74)
	match _id("shelf"):
		"shelf_books":
			var board := Rect2(x0, y + 22, x1 - x0, 4)
			var cols := ["#ff8a65", "#8fc3e8", "#ffd84d", "#9fe0c4", "#c9a0dc"]
			var x := x0 + 4
			for i in 5:
				var bh := 14.0 + (i % 3) * 3
				_box(Rect2(x, board.position.y - bh, 7, bh), Color(cols[i]))
				x += 9
			_box(Rect2(x1 - 22, board.position.y - 8, 12, 8), Color("#d0614c"))
			draw_circle(Vector2(x1 - 16, board.position.y - 12), 6, _m(Color("#5a8a5c")))
			_box(board, Color("#a26a3f"))
		"lights":
			var n := 9
			var prev := Vector2(x0, y + 4)
			for i in range(1, n + 1):
				var t := float(i) / n
				var pt := Vector2(lerpf(x0, x1, t), y + 4 + sin(t * PI) * 14)
				draw_line(prev, pt, UiTheme.INK, 1.0)
				prev = pt
			var cols := ["#ff8a65", "#ffd84d", "#9fe0c4", "#8fc3e8", "#f7b8c8"]
			for i in range(1, n):
				var t := float(i) / n
				var pt := Vector2(lerpf(x0, x1, t), y + 4 + sin(t * PI) * 14)
				var on := mode == "night" or int(_t * 2.0 + i) % 3 != 0
				var c := Color(cols[i % cols.size()])
				if mode == "night":
					draw_circle(pt + Vector2(0, 4), 7, Color(c, 0.25))
				draw_rect(Rect2(pt + Vector2(-2, 1), Vector2(4, 5)).grow(1), UiTheme.INK)
				draw_rect(Rect2(pt + Vector2(-2, 1), Vector2(4, 5)), c if on else c.darkened(0.4))
		"garland":
			var cols := ["#ffd84d", "#9fe0c4", "#f7b8c8", "#8fc3e8", "#ff8a65"]
			draw_line(Vector2(x0, y + 4), Vector2(x1, y + 4), UiTheme.INK, 1.0)
			var x := x0 + 2
			var i := 0
			while x + 10 < x1:
				var tri := PackedVector2Array([Vector2(x, y + 4), Vector2(x + 10, y + 4), Vector2(x + 5, y + 16)])
				draw_colored_polygon(PackedVector2Array([tri[0] + Vector2(-1, -1), tri[1] + Vector2(1, -1), tri[2] + Vector2(0, 2)]), UiTheme.INK)
				draw_colored_polygon(tri, _m(Color(cols[i % cols.size()])))
				x += 13
				i += 1


func _draw_furniture(fy: float) -> void:
	var cx := furniture_x()
	match _id("furniture"):
		"scratcher":
			_box(Rect2(cx - 16, fy - 6, 32, 6), Color("#a26a3f"))
			_box(Rect2(cx - 5, fy - 46, 10, 40), Color("#d6b98a"))
			for i in 6:
				draw_rect(Rect2(cx - 5, fy - 43 + i * 6, 10, 1), _m(Color("#b89a6a")))
			_box(Rect2(cx - 9, fy - 50, 18, 5), Color("#a26a3f"))
			draw_line(Vector2(cx + 8, fy - 48), Vector2(cx + 14, fy - 30), UiTheme.INK, 1.0)
			draw_circle(Vector2(cx + 14, fy - 28), 3, _m(Color("#ff8a65")))
		"hidey":
			var r := Rect2(cx - 26, fy - 36, 52, 36)
			_box(r, Color("#f7b8c8"))
			# 지붕 고양이 귀
			for sx in [-1, 1]:
				var base := Vector2(cx + sx * 16, r.position.y)
				var tri := PackedVector2Array([base + Vector2(-8, 1), base + Vector2(8, 1), base + Vector2(sx * 4, -12)])
				draw_colored_polygon(PackedVector2Array([tri[0] + Vector2(-1, 0), tri[1] + Vector2(1, 0), tri[2] + Vector2(0, -2)]), UiTheme.INK)
				draw_colored_polygon(tri, _m(Color("#f7b8c8")))
			draw_circle(Vector2(cx, fy - 13), 12, UiTheme.INK)
			draw_circle(Vector2(cx, fy - 13), 11, _m(Color("#5b3a4a")))
			draw_rect(Rect2(cx - 12, fy - 13, 24, 13), _m(Color("#5b3a4a")))
			draw_rect(Rect2(cx - 20, fy - 30, 4, 4), _m(Color("#fffdf6")))
			draw_rect(Rect2(cx + 16, fy - 30, 4, 4), _m(Color("#fffdf6")))
		"tower":
			var post := Color("#d6b98a")
			_box(Rect2(cx - 24, fy - 8, 48, 8), Color("#9fe0c4"))
			_box(Rect2(cx - 5, fy - 92, 10, 84), post)
			for i in 12:
				draw_rect(Rect2(cx - 5, fy - 88 + i * 7, 10, 1), _m(Color("#b89a6a")))
			_box(Rect2(cx - 20, fy - 52, 34, 6), Color("#9fe0c4"))
			_box(Rect2(cx - 22, fy - 94, 44, 6), Color("#9fe0c4"))
			draw_rect(Rect2(cx - 18, fy - 98, 36, 4), _m(Color("#f7b8c8")))
			draw_line(Vector2(cx + 16, fy - 46), Vector2(cx + 16, fy - 32), UiTheme.INK, 1.0)
			draw_circle(Vector2(cx + 16, fy - 30), 3, _m(Color("#ffd84d")))


func _draw_rug(w: float, h: float, fy: float) -> void:
	var it: Dictionary = decor.get("rug", {})
	if not it.has("colors"):
		return
	var main := _col("rug", "main", "#ffd84d")
	var dark := _col("rug", "dark", "#e6b52e")
	var c := Vector2(floorf(w * 0.5), fy + minf(24.0, (h - fy) * 0.5))
	var rx := 64.0
	var ry := minf(14.0, (h - fy) * 0.35)
	match _id("rug"):
		"rug_fish":
			draw_colored_polygon(PackedVector2Array([c + Vector2(rx - 6, 0), c + Vector2(rx + 18, -ry), c + Vector2(rx + 18, ry)]), UiTheme.INK)
			draw_colored_polygon(PackedVector2Array([c + Vector2(rx - 4, 0), c + Vector2(rx + 16, -ry + 2), c + Vector2(rx + 16, ry - 2)]), main)
			_ellipse(c, rx, ry, main, dark)
			draw_circle(c + Vector2(-rx + 16, -2), 3, UiTheme.INK)
			for i in 3:
				draw_arc(c + Vector2(-10 + i * 14, 0), ry * 0.6, -PI / 3, PI / 3, 6, dark, 2.0)
		"rug_paw":
			_ellipse(c + Vector2(0, 2), rx * 0.62, ry, main, dark)
			for i in 4:
				var tx := -36.0 + i * 24.0
				_ellipse(c + Vector2(tx, -ry - 4 + absf(tx) * 0.08), 9, 6, main, dark)
		_:
			_ellipse(c, rx, ry, main, dark)
			_ellipse(c, rx - 12, ry - 5, dark, dark)
			_ellipse(c, rx - 18, ry - 8, main, main)


func _ellipse(c: Vector2, rx: float, ry: float, fill: Color, _edge: Color) -> void:
	var pts := PackedVector2Array()
	var pts_o := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		pts_o.append(c + Vector2(cos(a) * (rx + 1.5), sin(a) * (ry + 1.5)))
	draw_colored_polygon(pts_o, UiTheme.INK)
	draw_colored_polygon(pts, fill)


func _draw_plant(w: float, fy: float) -> void:
	var id := _id("plant")
	if id == "" or id == "plant_none":
		return
	var px := w - 26
	var pot := Rect2(px - 9, fy - 4, 18, 14)
	var green := Color("#5a8a5c")
	match id:
		"cactus":
			_box(Rect2(px - 5, fy - 30, 10, 28), Color("#6fae5a"))
			_box(Rect2(px - 13, fy - 22, 6, 10), Color("#6fae5a"))
			_box(Rect2(px + 7, fy - 26, 6, 12), Color("#6fae5a"))
			draw_rect(Rect2(px - 2, fy - 36, 4, 4), _m(Color("#f7b8c8")))
		"monstera":
			draw_line(Vector2(px, fy - 4), Vector2(px - 8, fy - 30), UiTheme.INK, 2.0)
			draw_line(Vector2(px, fy - 4), Vector2(px + 9, fy - 26), UiTheme.INK, 2.0)
			for l in [Vector2(px - 10, fy - 32), Vector2(px + 10, fy - 28), Vector2(px, fy - 42)]:
				draw_circle(l, 10, UiTheme.INK)
				draw_circle(l, 9, _m(green))
				draw_rect(Rect2(l + Vector2(-1, -7), Vector2(2, 14)), _m(green.darkened(0.25)))
		"sunflower":
			draw_line(Vector2(px, fy - 4), Vector2(px, fy - 40), UiTheme.INK, 3.0)
			draw_line(Vector2(px, fy - 4), Vector2(px, fy - 40), _m(green), 1.0)
			draw_circle(Vector2(px + 5, fy - 18), 4, _m(green))
			for i in 8:
				var a := TAU * i / 8.0
				draw_circle(Vector2(px, fy - 44) + Vector2(cos(a), sin(a)) * 8, 4.5, UiTheme.INK)
			for i in 8:
				var a := TAU * i / 8.0
				draw_circle(Vector2(px, fy - 44) + Vector2(cos(a), sin(a)) * 8, 3.5, _m(Color("#ffd84d")))
			draw_circle(Vector2(px, fy - 44), 5, _m(Color("#8a5a3b")))
	_box(pot, Color("#d0614c"))
	draw_rect(Rect2(pot.position.x - 1, pot.position.y, pot.size.x + 2, 3), _m(Color("#e88a6a")))


func _dashed(r: Rect2, c: Color) -> void:
	var x := r.position.x
	while x < r.end.x:
		draw_rect(Rect2(x, r.position.y, 2, 1), c)
		draw_rect(Rect2(x, r.end.y - 1, 2, 1), c)
		x += 4
	var y := r.position.y
	while y < r.end.y:
		draw_rect(Rect2(r.position.x, y, 1, 2), c)
		draw_rect(Rect2(r.end.x - 1, y, 1, 2), c)
		y += 4
