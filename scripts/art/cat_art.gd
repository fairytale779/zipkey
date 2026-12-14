## 플레이스홀더 고양이 픽셀아트 생성기. 실제 아트가 나오면 교체할 것.
## §5-1 렌더 순서: 베이스 → 무늬 → 흰 부위 → 눈·코 → 얼굴 마크 → 외곽선.
##
## 마스크는 왼쪽 절반(16칸)만 정의하고 좌우 대칭으로 펼친 뒤 꼬리를 덧붙임.
## 영역 문자: e 귀  i 귀 안쪽  h 머리  f 이마 줄기  m 주둥이·턱  y 눈  k 동공  n 코
##            b 몸통  c 가슴  l 배  p 앞발  t 꼬리  (오른쪽 눈은 Y)
extends RefCounted

const Options := preload("res://scripts/core/options.gd")

const W := 38
const H := 32
const OX := 1
const OY := 1
const MASK_W := 36
const MASK_H := 30

const OUTLINE := Color("#241e2a")
const INNER_EAR := Color("#e8a0a8")
const NOSE := Color("#e07f92")
const PUPIL := Color("#15121a")
const WHITE := Color("#f7f4ee")

const HEAD: Array[String] = [
	"................",
	"........e.......",
	"........ee......",
	"........eie.....",
	"........eiihhhhh",
	"........hhhhhhhf",
	"........hhhhhhff",
	"........hhhyyhff",
	"........hhhykhff",
	"........hhhhhmmm",
	"........hhhhmmmn",
	"........hhhhmmmm",
	".........hhhmmmm",
	"..........hhmmmm",
]

## 장모: 볼 털과 가슴 털.
const HEAD_LONG := {
	9: "......hhhhhhhmmm",
	10: ".....hhhhhhhmmmn",
	11: "......hhhhhhmmmm",
	12: ".....hhhhhhhmmmm",
	13: "......hhhhhhcccc",
}

const BODY := {
	"short_slim": [
		"...........bbccc",
		"..........bbbccc",
		"..........bbbccc",
		".........bbbbccc",
		".........bbbbbcl",
		".........bbbbbll",
		"........bbbbbbll",
		"........bbbbbbll",
		"........bbbbbbll",
		"........bbbbbbll",
		"........bbbbbbll",
		".......bbbbbbbll",
		".......bbbbbbbll",
		".......bbbbppbll",
		".......bbbbppbll",
		"........bbbpppbb",
	],
	"short_chubby": [
		".........bbbbccc",
		"........bbbbbccc",
		".......bbbbbbccc",
		"......bbbbbbbccc",
		".....bbbbbbbbbcl",
		".....bbbbbbbbbll",
		"....bbbbbbbbbbll",
		"....bbbbbbbbbbll",
		"....bbbbbbbbbbll",
		"....bbbbbbbbbbll",
		"....bbbbbbbbbbll",
		"....bbbbbbbbbbll",
		".....bbbbbbbbbll",
		".....bbbbbbppbll",
		"......bbbbbppbll",
		".......bbbbpppbb",
	],
}

## 장모 몸통 = 통통 몸통 + 털 뭉치.
const BODY_LONG_OVERRIDE := {
	22: "...bbbbbbbbbbbll",
	25: "...bbbbbbbbbbbll",
}

## [y, x 시작, 길이] — 오른쪽에서 위로 말려 올라간 꼬리.
const TAIL := [[16, 26, 1], [17, 26, 2], [18, 27, 2], [19, 27, 2], [20, 27, 2],
	[21, 27, 2], [22, 26, 2], [23, 25, 2], [24, 24, 2]]
const TAIL_OFFSET := {"short_slim": 0, "short_chubby": 4, "long": 4}

const WHITE_REGIONS := {"none": "", "socks": "p", "tuxedo": "cpm", "mitted": "cpml", "bicolor": "cpmlf"}

## 얼룩 [x, y, 반지름]
const COW_PATCHES := [[11, 6, 2.6], [22, 19, 3.2], [11, 24, 2.8], [29, 19, 2.2]]
const CALICO_A := [[20, 5, 2.8], [10, 20, 3.0], [30, 17, 2.5]]
const CALICO_B := [[10, 5, 2.2], [21, 25, 2.8], [16, 17, 2.0]]

const MARK_PIXELS := {
	"mustache_l": [[13, 11]],
	"mustache_r": [[18, 11]],
	"nose_dot": [[16, 9]],
	"chin_dot": [[15, 13]],
	"brow_dot": [[11, 6]],
	"forehead_heart": [[14, 4], [17, 4], [14, 5], [15, 5], [16, 5], [17, 5], [15, 6], [16, 6]],
}


static func build_mask(body: String) -> Array[String]:
	var is_long := body == "long"
	var half: Array[String] = []
	for r in HEAD:
		half.append(r)
	if is_long:
		for y in HEAD_LONG:
			half[y] = HEAD_LONG[y]
	var body_rows: Array = BODY.get("short_chubby" if is_long else body, BODY["short_slim"])
	for i in body_rows.size():
		var y := HEAD.size() + i
		half.append(BODY_LONG_OVERRIDE[y] if is_long and BODY_LONG_OVERRIDE.has(y) else body_rows[i])
	while half.size() < MASK_H:
		half.append("................")

	var rows: Array[String] = []
	for left in half:
		var right := ""
		for x in range(15, -1, -1):
			right += "Y" if left[x] == "y" else left[x]
		rows.append(left + right + ".".repeat(MASK_W - 32))

	var off: int = TAIL_OFFSET.get(body, 0)
	var extra := 1 if is_long else 0
	for run in TAIL:
		var y: int = run[0]
		var row := rows[y]
		for x in range(run[1] + off, run[1] + off + run[2] + extra):
			row = row.substr(0, x) + "t" + row.substr(x + 1)
		rows[y] = row
	return rows


static func render(cat: Dictionary, options: Dictionary) -> Image:
	var pal := _palette(cat, options)
	var mask := build_mask(str(cat.get("body", "short_slim")))
	var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	for y in mask.size():
		var row := mask[y]
		for x in row.length():
			var ch := row[x]
			if ch != ".":
				img.set_pixel(x + OX, y + OY, _region_color(ch, x, y, cat, pal))
	_draw_marks(img, cat)
	_draw_outline(img)
	return img


static func _palette(cat: Dictionary, options: Dictionary) -> Dictionary:
	var layers: Dictionary = options.get("layers", {})
	var colors := {}
	for o in Options.layer_options(layers, "color"):
		colors[o["id"]] = Color(o["rgb"])
	var pattern := Options.find(Options.layer_options(layers, "pattern"), cat.get("pattern"))
	var patch: Array = pattern.get("patchColors", ["cheese", "black"])
	var eye := Options.find(Options.layer_options(layers, "eye"), cat.get("eye"))
	var eye_rgb: String = eye.get("rgb", "#e8c547")
	return {
		"fur": colors.get(cat.get("color"), Color.GRAY),
		"patchA": colors.get(patch[0], Color.ORANGE),
		"patchB": colors.get(patch[1], Color.BLACK),
		"pointBody": colors.get(pattern.get("bodyColor", ""), WHITE),
		"eyeL": Color(eye.get("rgbLeft", eye_rgb)),
		"eyeR": Color(eye.get("rgbRight", eye_rgb)),
	}


static func _region_color(ch: String, x: int, y: int, cat: Dictionary, pal: Dictionary) -> Color:
	match ch:
		"i": return INNER_EAR
		"y": return pal["eyeL"]
		"Y": return pal["eyeR"]
		"k": return PUPIL
		"n": return NOSE
	var whites: String = WHITE_REGIONS.get(cat.get("white", "none"), "")
	if whites.contains(ch):
		return WHITE
	var fur: Color = pal["fur"]
	match cat.get("pattern"):
		"tabby":
			if "hbtl".contains(ch) and y % 3 == 0:
				return fur.darkened(0.35)
		"cow":
			return fur if _in_patches(x, y, COW_PATCHES) else WHITE
		"calico":
			if _in_patches(x, y, CALICO_A):
				return pal["patchA"]
			if _in_patches(x, y, CALICO_B):
				return pal["patchB"]
			return WHITE
		"point":
			var is_point := "etpfm".contains(ch) or (ch == "h" and y >= 6 and absf(x - 15.5) <= 5.5)
			return fur if is_point else pal["pointBody"]
	return fur


static func _in_patches(x: int, y: int, patches: Array) -> bool:
	for p in patches:
		if Vector2(x, y).distance_to(Vector2(p[0], p[1])) <= p[2]:
			return true
	return false


## 마크 색: 아래 픽셀이 밝으면 검정, 어두우면 흰색.
static func _draw_marks(img: Image, cat: Dictionary) -> void:
	for m in cat.get("marks", []):
		for p in MARK_PIXELS.get(m, []):
			var pos := Vector2i(p[0] + OX, p[1] + OY)
			var under := img.get_pixelv(pos)
			if under.a > 0.0:
				img.set_pixelv(pos, PUPIL if under.get_luminance() > 0.5 else WHITE)


static func _draw_outline(img: Image) -> void:
	draw_outline(img, OUTLINE)


## 비어 있는 픽셀 중 상하좌우에 채워진 픽셀이 있으면 외곽선. 집사 렌더러와 공용.
static func draw_outline(img: Image, color: Color) -> void:
	var src: Image = img.duplicate()
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and src.get_pixelv(n).a > 0.0:
					img.set_pixel(x, y, color)
					break
