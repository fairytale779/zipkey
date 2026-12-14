## 집사 방 (플레이스홀더 그림). 아침·저녁·밤 화면 배경이자 저녁 배치 슬롯 위치를 알려 줌.
## mode: "day" | "eve" | "night"
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

const PALETTES := {
	"day": {"wall": "#f6e3c8", "stripe": "#ecd3b2", "pane": "#bfe3ef", "floor": "#d9a86c", "plank": "#c79457", "tint": ""},
	"eve": {"wall": "#f3cfae", "stripe": "#e8bc98", "pane": "#ffa766", "floor": "#d39a62", "plank": "#bd844e", "tint": "#ff8c3c18"},
	"night": {"wall": "#3d3b63", "stripe": "#35335a", "pane": "#1f2550", "floor": "#6e5444", "plank": "#5d4639", "tint": ""},
}

var mode := "day":
	set(v):
		mode = v
		queue_redraw()

## 슬롯 테두리를 강조할지 (저녁 배치 중).
var show_slots := false:
	set(v):
		show_slots = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)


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


func _draw() -> void:
	var p: Dictionary = PALETTES.get(mode, PALETTES["day"])
	var w := size.x
	var h := size.y
	var fy := floor_y()
	var ink := UiTheme.INK
	# 벽
	draw_rect(Rect2(0, 0, w, fy), Color(p["wall"]))
	var x := 8.0
	while x < w:
		draw_rect(Rect2(x, 0, 1, fy), Color(p["stripe"]))
		x += 16.0
	# 창문
	var win := Rect2(floorf(w * 0.5) - 44, 22, 88, 66)
	draw_rect(win.grow(1), ink)
	draw_rect(win, Color("#fffdf6"))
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
	# 포스터
	var poster := Rect2(18, 30, 34, 44)
	draw_rect(poster.grow(1), ink)
	draw_rect(poster, Color("#fffdf6"))
	draw_rect(Rect2(poster.position + Vector2(4, 4), Vector2(26, 8)), Color("#ff5d47"))
	for i in 4:
		draw_rect(Rect2(poster.position + Vector2(4, 18 + i * 6), Vector2(26, 2)), Color("#c9bfb2"))
	# 바닥
	draw_rect(Rect2(0, fy, w, h - fy), Color(p["floor"]))
	draw_rect(Rect2(0, fy, w, 1), ink)
	var py := fy + 14
	while py < h:
		draw_rect(Rect2(0, py, w, 1), Color(p["plank"]))
		py += 14
	# 침대 (왼쪽)
	var bed := Rect2(6, fy - 40, 140, 44)
	draw_rect(Rect2(bed.position.x, bed.position.y - 22, 8, 66).grow(1), ink)
	draw_rect(Rect2(bed.position.x, bed.position.y - 22, 8, 66), Color("#8a5a3b"))
	draw_rect(bed.grow(1), ink)
	draw_rect(bed, Color("#b97f4f"))
	var blanket := Color("#8fb8de") if mode != "night" else Color("#5b6fa8")
	draw_rect(Rect2(bed.position + Vector2(40, -10), Vector2(100, 22)).grow(1), ink)
	draw_rect(Rect2(bed.position + Vector2(40, -10), Vector2(100, 22)), blanket)
	var pillow := Rect2(bed.position + Vector2(12, -14), Vector2(34, 14))
	draw_rect(pillow.grow(1), ink)
	draw_rect(pillow, Color("#fffdf6"))
	# 책상 (오른쪽)
	var desk := Rect2(w - 130, fy - 62, 122, 6)
	draw_rect(desk.grow(1), ink)
	draw_rect(desk, Color("#a26a3f"))
	for lx in [desk.position.x + 4, desk.end.x - 10]:
		draw_rect(Rect2(lx, desk.end.y, 6, fy - desk.end.y).grow(1), ink)
		draw_rect(Rect2(lx, desk.end.y, 6, fy - desk.end.y), Color("#a26a3f"))
	var lap := Rect2(desk.position.x + 66, desk.position.y - 22, 30, 20)
	draw_rect(lap.grow(1), ink)
	draw_rect(lap, Color("#55505e"))
	draw_rect(lap.grow(-3), Color("#9fd0ff") if mode == "night" else Color("#d6eef7"))
	# 스탠드 불빛 (밤)
	if mode == "night":
		var lamp := Vector2(desk.position.x + 18, desk.position.y - 24)
		draw_rect(Rect2(lamp, Vector2(4, 24)), Color("#c58b3e"))
		draw_rect(Rect2(lamp + Vector2(-8, -8), Vector2(20, 10)).grow(1), ink)
		draw_rect(Rect2(lamp + Vector2(-8, -8), Vector2(20, 10)), Color("#ffd95e"))
		draw_circle(lamp + Vector2(2, 10), 70, Color(1.0, 0.85, 0.37, 0.12))
	if p["tint"] != "":
		draw_rect(Rect2(0, 0, w, h), Color(p["tint"]))
	# 배치 슬롯
	if show_slots:
		for id in ["pillow", "desk", "floor"]:
			_dashed(slot_rect(id), UiTheme.ORANGE if id == "pillow" else ink)
	# 테두리
	draw_rect(Rect2(0, 0, w, h), ink, false, 1.0)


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
