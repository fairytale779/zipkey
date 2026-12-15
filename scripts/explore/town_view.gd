## 동네 지도 (낮 탐색). 장소 노드를 눌러 이동. 170x150 논리 픽셀을 2배로 그림.
extends Control

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")

signal place_tapped(id: String)

const S := 2.0

var map: Dictionary = {}
var closed: Array = []  ## 못 가는 장소 (회색)
var hidden_places: Array = []  ## 아예 안 보이는 장소
var current := ""
var quest_marks: Dictionary = {}  ## 장소 id → "main" | "sub" (의뢰로 갈 곳)
var sparkle: Dictionary = {}  ## 장소 id → true (냄새 맡기 중 물건 있는 곳)
var weather := "sunny"  ## 배경 그림 날씨 (sunny | rain | snow | heat)
var cat_icon: TextureRect
var _bg: Texture2D
var _labels := {}


func setup(p_map: Dictionary, cat_img: Image) -> void:
	map = p_map
	custom_minimum_size = Vector2(map["size"][0], map["size"][1]) * S
	var arts: Dictionary = map.get("town", {}).get("art", {})
	var path := str(arts.get(weather, arts.get("sunny", "")))
	if path != "" and ResourceLoader.exists(path):
		_bg = load(path)
	for p in map["places"]:
		var l := UiKit.label(str(p["name"]), 8)
		l.theme_type_variation = "HeaderLabel"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_labels[p["id"]] = l
	cat_icon = UiKit.image_rect(cat_img, 1)
	cat_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cat_icon)
	refresh()


func node_pos(id: String) -> Vector2:
	for p in map["places"]:
		if p["id"] == id:
			return Vector2(p["map"][0], p["map"][1]) * S
	return Vector2.ZERO


## 고양이 아이콘 위치 (발이 노드에 오도록).
func cat_pos_for(world: Vector2) -> Vector2:
	return world - Vector2(cat_icon.size.x / 2.0, cat_icon.size.y + 6)


func refresh() -> void:
	for p in map.get("places", []):
		var l: Label = _labels[p["id"]]
		l.visible = not hidden_places.has(p["id"])
		l.reset_size()
		l.position = node_pos(p["id"]) + Vector2(-l.size.x / 2.0, 12)
		l.modulate = Color(1, 1, 1, 0.5) if closed.has(p["id"]) else Color.WHITE
	if current != "" and cat_icon:
		cat_icon.position = cat_pos_for(node_pos(current))
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	var pressed: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) \
		or (e is InputEventScreenTouch and e.pressed)
	if not pressed:
		return
	var best := ""
	var best_d := 30.0
	for p in map.get("places", []):
		if hidden_places.has(p["id"]):
			continue
		var d: float = node_pos(p["id"]).distance_to(e.position)
		if d < best_d:
			best_d = d
			best = p["id"]
	if best != "":
		place_tapped.emit(best)
		accept_event()


func _draw() -> void:
	var w: float = map["size"][0] * S
	var h: float = map["size"][1] * S
	if _bg != null:
		var crop := float(map.get("town", {}).get("cropY", 0))
		draw_texture_rect_region(_bg, Rect2(0, 0, w, h), Rect2(0, crop, w, h))
		draw_rect(Rect2(0, 0, w, h), Color(1, 1, 1, float(map.get("town", {}).get("haze", 0.0))))
		_draw_art_overlay()
		draw_rect(Rect2(0, 0, w, h), UiTheme.INK, false, 2.0)
		return
	draw_rect(Rect2(0, 0, w, h), Color("#d7ecc4"))
	draw_rect(Rect2(0, 0, w, h), UiTheme.INK, false, 2.0)
	# 잔디 점
	var seed_i := 7
	for i in 60:
		seed_i = (seed_i * 1103515245 + 12345) & 0x7fffffff
		draw_rect(Rect2(seed_i % int(w), (seed_i >> 9) % int(h), 2, 2), Color("#bcdca4"))
	# 길
	for l in map.get("links", []):
		if hidden_places.has(l[0]) or hidden_places.has(l[1]):
			continue
		var a := node_pos(l[0])
		var b := node_pos(l[1])
		var blocked: bool = closed.has(l[0]) or closed.has(l[1])
		draw_line(a, b, UiTheme.INK, 12.0)
		draw_line(a, b, Color("#d9cdb8") if blocked else Color("#f6e9cf"), 8.0)
		var mid := (a + b) / 2.0
		draw_string(get_theme_default_font(), mid + Vector2(-6, 4), "%d초" % int(l[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiTheme.INK.lerp(Color.WHITE, 0.35))
	# 장소 집 모양
	for p in map.get("places", []):
		if hidden_places.has(p["id"]):
			continue
		var c := node_pos(p["id"])
		var wall := Color(str(p.get("wall", "#f6e3c8")))
		var shut: bool = closed.has(p["id"])
		if shut:
			wall = wall.lerp(Color("#9aa0aa"), 0.6)
		var body := Rect2(c.x - 14, c.y - 10, 28, 18)
		draw_rect(body.grow(1), UiTheme.INK)
		draw_rect(body, wall)
		var roof := PackedVector2Array([Vector2(c.x - 18, c.y - 9), Vector2(c.x, c.y - 24), Vector2(c.x + 18, c.y - 9)])
		draw_colored_polygon(roof, UiTheme.INK)
		var roof_in := PackedVector2Array([Vector2(c.x - 14, c.y - 10), Vector2(c.x, c.y - 21), Vector2(c.x + 14, c.y - 10)])
		draw_colored_polygon(roof_in, Color("#9aa0aa") if shut else Color("#d0614c"))
		draw_rect(Rect2(c.x - 4, c.y - 2, 8, 10), UiTheme.INK.lerp(wall, 0.4))
		if p["id"] == current:
			draw_arc(c + Vector2(0, -4), 26, 0, TAU, 24, UiTheme.YELLOW, 3.0)
		if sparkle.get(p["id"], false):
			_star(c + Vector2(16, -22))
		if shut:
			for i in 5:
				draw_line(c + Vector2(-16 + i * 8, -30), c + Vector2(-20 + i * 8, -22), Color("#5b8ccf"), 2.0)


## 배경 그림 위: 발자국 점선 길 + 장소 핀.
func _draw_art_overlay() -> void:
	var st := UiTheme.text_style(11)
	var font: Font = st["font"] if st["font"] != null else get_theme_default_font()
	var fs: int = st["size"]
	var links: Array = []
	for l in map.get("links", []):
		if not (hidden_places.has(l[0]) or hidden_places.has(l[1])):
			links.append(l)
	# 굵은 길: 잉크 테두리 → 노란 길 → 발자국 점
	for l in links:
		draw_line(node_pos(l[0]), node_pos(l[1]), UiTheme.INK, 10.0)
	for l in links:
		var blocked: bool = closed.has(l[0]) or closed.has(l[1])
		draw_line(node_pos(l[0]), node_pos(l[1]), Color("#b8bcc4") if blocked else UiTheme.YELLOW, 6.0)
	for l in links:
		var a := node_pos(l[0])
		var b := node_pos(l[1])
		var n := maxi(2, int(a.distance_to(b) / 12.0))
		for i in range(1, n):
			draw_circle(a.lerp(b, float(i) / n), 1.5, UiTheme.INK)
	for l in links:
		var mid := (node_pos(l[0]) + node_pos(l[1])) / 2.0
		var tl := "%d초" % int(l[2])
		var tw := font.get_string_size(tl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box := Rect2(mid - Vector2(tw / 2.0 + 3, fs / 2.0 + 2), Vector2(tw + 6, fs + 4))
		draw_rect(box, UiTheme.INK)
		draw_string(font, Vector2(box.position.x + 3, box.position.y + fs), tl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	for p in map.get("places", []):
		if hidden_places.has(p["id"]):
			continue
		var c := node_pos(p["id"])
		var shut: bool = closed.has(p["id"])
		var fill := Color("#9aa0aa") if shut else (UiTheme.YELLOW if p["id"] == current else Color("#ff8a65"))
		draw_circle(c, 12.0, UiTheme.INK)
		draw_circle(c, 9.5, fill)
		draw_circle(c, 3.0, UiTheme.INK)
		if p["id"] == current:
			draw_arc(c, 16, 0, TAU, 24, UiTheme.INK, 4.0)
			draw_arc(c, 16, 0, TAU, 24, UiTheme.YELLOW, 2.0)
		if sparkle.get(p["id"], false):
			_star(c + Vector2(10, -12))
		if quest_marks.has(p["id"]):
			_quest_badge(c + Vector2(-13, -15), quest_marks[p["id"]] == "main", font)


## 의뢰 표시: 메인은 노란 ★, 나머지는 민트 !. 살짝 통통 튐.
func _quest_badge(c: Vector2, main: bool, font: Font) -> void:
	var bob := sin(Time.get_ticks_msec() / 220.0) * 1.5
	c.y += bob
	draw_circle(c, 9.0, UiTheme.INK)
	draw_circle(c, 7.5, UiTheme.YELLOW if main else UiTheme.MINT)
	var st := UiTheme.text_style(11)
	var fs: int = st["size"]
	var tx := "★" if main else "!"
	var tw := font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, c + Vector2(-tw / 2.0, fs * 0.38), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.INK)


func _star(c: Vector2) -> void:
	var t := Time.get_ticks_msec() / 200.0
	var r := 4.0 + sin(t) * 1.0
	draw_line(c - Vector2(r, 0), c + Vector2(r, 0), UiTheme.YELLOW, 2.0)
	draw_line(c - Vector2(0, r), c + Vector2(0, r), UiTheme.YELLOW, 2.0)


func _process(_d: float) -> void:
	if not sparkle.is_empty() or not quest_marks.is_empty():
		queue_redraw()
