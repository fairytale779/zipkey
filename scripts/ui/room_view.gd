## 집사 방. 빈 방 그림(방 테마) 위에 꾸미기 아이템 그림을 겹쳐 그림.
## 아침·저녁·밤·홈 화면 배경이자 저녁 배치 슬롯 위치를 알려 줌.
## mode: "day" | "eve" | "night". decor: 칸 → 아이템 정의 (Decor.resolved). 배치 좌표는 data/decor.json.
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

## 그림 없는 저녁·밤 방, 그리고 아이템 그림에 씌우는 색.
const TINT := {"day": Color.WHITE, "eve": Color(1.0, 0.86, 0.74), "night": Color(0.5, 0.52, 0.74)}
const BASE_W := 340.0
const ORDER := ["window", "wall", "shelf", "bed", "desk", "rug", "furniture", "plant"]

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

static var _tex_cache := {}

var _wiggle := {}  ## 칸 → 남은 초 (눌렀을 때 들썩)
var _glow := {}  ## 칸 → 남은 초 (전구 반짝)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	for m in [_wiggle, _glow]:
		for k in m.keys():
			m[k] -= delta
			if m[k] <= 0.0:
				m.erase(k)
			queue_redraw()


func wiggle(slot: String) -> void:
	_wiggle[slot] = 0.5


func glow(slot: String) -> void:
	_glow[slot] = 4.0


## 누를 수 있는 영역. 커튼이 없어도 창문은 누를 수 있음.
func tap_rect(slot: String) -> Rect2:
	var r := item_rect(slot)
	return window_rect() if slot == "window" and r.size.x <= 0.0 else r


## 이 자리(로컬 좌표)에 있는 맨 앞 가구 칸. 없으면 "".
func slot_at(p: Vector2) -> String:
	for i in range(ORDER.size() - 1, -1, -1):
		var r := tap_rect(ORDER[i])
		if r.size.x > 0.0 and r.grow(3).has_point(p):
			return ORDER[i]
	return ""


func _cfg() -> Dictionary:
	return GameState.day_data.get("decor", {})


func _slot_cfg(id: String) -> Dictionary:
	for s in _cfg().get("slots", []):
		if s["id"] == id:
			return s
	return {}


func floor_y() -> float:
	return floorf(size.y * 0.7)


func _k() -> float:
	return size.x / BASE_W


static func tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


## 빈 방 그림이 놓일 사각형 (바닥 선을 floor_y 에 맞추고 화면을 덮게).
func room_rect() -> Rect2:
	var fl := float(_cfg().get("room", {}).get("imageFloor", 0.69))
	var s := maxf(size.x, size.y * 1.02)
	return Rect2((size.x - s) * 0.5, floor_y() - fl * s, s, s)


func window_rect() -> Rect2:
	var r := room_rect()
	var f: Array = _cfg().get("room", {}).get("window", [0.275, 0.166, 0.722, 0.482])
	return Rect2(r.position + Vector2(f[0], f[1]) * r.size.x, Vector2(f[2] - f[0], f[3] - f[1]) * r.size.x)


## 칸에 놓인 아이템 그림의 사각형 (없으면 빈 Rect2).
func item_rect(slot: String) -> Rect2:
	var it: Dictionary = decor.get(slot, {})
	var t := tex("res://art/decor/%s.png" % it.get("art", "")) if it.has("art") else null
	if t == null:
		return Rect2()
	var sc := _slot_cfg(slot)
	var asp := float(t.get_height()) / t.get_width()
	if sc.get("anchor", "") == "window":
		var wr := window_rect()
		var w := wr.size.x * float(sc.get("grow", 1.3))
		return Rect2(wr.get_center().x - w * 0.5, wr.position.y + float(sc.get("top", 0)) * _k(), w, w * asp)
	var k := _k()
	var w2 := float(it.get("w", 60)) * k
	var h2 := w2 * asp
	var cx := float(sc.get("x", 170)) * k
	var y := 0.0
	if sc.has("base"):
		y = floor_y() + float(sc["base"]) * k - h2
	else:
		y = floor_y() + float(sc.get("cy", 0)) * k - h2 * 0.5
	return Rect2(cx - w2 * 0.5, y, w2, h2)


## 저녁 배치 슬롯 영역 (로컬 좌표). 침대 베개 위·책상 위 왼쪽·앞바닥.
func slot_rect(id: String) -> Rect2:
	var fy := floor_y()
	var k := _k()
	match id:
		"pillow", "desk":
			var slot := "bed" if id == "pillow" else "desk"
			var r := item_rect(slot)
			var sc := _slot_cfg(slot)
			if r.size.x <= 0.0:
				return Rect2(12, fy - 70, 56, 30) if id == "pillow" else Rect2(size.x - 112, fy - 92, 60, 30)
			var surf := r.end.y - float(sc.get("surface", 0.45)) * r.size.x
			return Rect2(r.position.x + float(sc.get("slotX", 0.05)) * r.size.x, surf - 26, 58, 30)
		"floor":
			return Rect2(18 * k, fy + 26, 68, 30)
	return Rect2()


## 가구 자리 가운데 x.
func furniture_x() -> float:
	return float(_slot_cfg("furniture").get("x", 38)) * _k()


## 캣타워 꼭대기 (고양이가 앉는 곳). 없으면 Vector2(-1, -1).
func perch_pos() -> Vector2:
	var it: Dictionary = decor.get("furniture", {})
	if not it.has("perch"):
		return Vector2(-1, -1)
	var r := item_rect("furniture")
	var p: Array = it["perch"]
	return r.position + Vector2(p[0], p[1]) * r.size


func _draw() -> void:
	var tint: Color = TINT.get(mode, Color.WHITE)
	var rooms: Dictionary = decor.get("theme", {}).get("rooms", {"day": "room_day", "eve": "room_eve", "night": "room_night"})
	var own := rooms.has(mode)
	var bg := tex("res://art/room/%s.png" % rooms.get(mode, rooms.get("day", "room_day")))
	if bg != null:
		draw_texture_rect(bg, room_rect(), false, Color.WHITE if own else tint)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#f6e3c8"))
	for slot in ORDER:
		var it: Dictionary = decor.get(slot, {})
		if not it.has("art"):
			continue
		var t := tex("res://art/decor/%s.png" % it["art"])
		if t != null:
			var r := item_rect(slot)
			if _wiggle.has(slot):
				var left: float = _wiggle[slot]
				var sq := sin(left * 25.0) * 0.12 * left
				r = Rect2(r.position.x - r.size.x * sq * 0.5, r.position.y + r.size.y * sq, r.size.x * (1.0 + sq), r.size.y * (1.0 - sq))
			draw_texture_rect(t, r, false, tint)
			if _glow.has(slot):
				for i in 6:
					var on: bool = sin(float(_glow[slot]) * 7.0 + i * 2.0) > 0.0
					draw_circle(r.position + Vector2(r.size.x * (i + 0.5) / 6.0, r.size.y * (0.45 + 0.2 * sin(i * 2.1))), 14.0 if on else 7.0, Color(1.0, 0.9, 0.5, 0.4 if on else 0.2))
	# 밤: 책상 스탠드 불빛
	if mode == "night":
		var d := item_rect("desk")
		if d.size.x > 0.0:
			var c := Vector2(d.position.x + d.size.x * 0.62, d.position.y + d.size.y * 0.2)
			for i in 4:
				draw_circle(c, 90.0 - i * 20.0, Color(1.0, 0.85, 0.45, 0.06))
	if show_slots:
		for id in ["pillow", "desk", "floor"]:
			_dashed(slot_rect(id), UiTheme.ORANGE if id == "pillow" else UiTheme.INK)
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.INK, false, 1.0)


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
