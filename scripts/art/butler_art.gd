## 플레이스홀더 집사 픽셀아트 생성기 (§5-4). 실제 아트가 나오면 교체할 것.
## 왼쪽 절반만 정의하고 대칭으로 펼침. 영역 문자:
##   s 피부  y 눈  w 입  o 옷  a 손  P 바지  k 신발  H 머리카락
extends RefCounted

const Options := preload("res://scripts/core/options.gd")
const CatArt := preload("res://scripts/art/cat_art.gd")

const W := 34
const H := 38
const OX := 1
const OY := 1

const OUTLINE := Color("#241e2a")
const EYE := Color("#2a2228")
const MOUTH := Color("#b0605a")
const PANTS := Color("#3b3f58")
const SHOES := Color("#2a2a2e")

const BASE: Array[String] = [
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	"..........ssssss",
	".........sssssss",
	"........ssssssss",
	"........ssssssss",
	"........sssyssss",
	"........sssyssss",
	"........ssssssss",
	"........ssssssss",
	".........ssssssw",
	"..........ssssss",
	"............ssss",
	".........ooooooo",
	".......ooooooooo",
	"......oooooooooo",
	"......oooooooooo",
	"......oooooooooo",
	"......oooooooooo",
	"......oooooooooo",
	"......oooooooooo",
	"......oooooooooo",
	"......oooooooooo",
	"......oooooooooo",
	"......oooooooooo",
	"......oooooooooo",
	"......aaoooooooo",
	"......aaoooooooo",
	"........PPPPPPPP",
	"........PPPPPP..",
	"........PPPPPP..",
	"........kkkkkk..",
]

const HAIR_IDS: Array[String] = ["short", "bob", "long", "ponytail", "bun"]

## 비대칭 부분 [y, x 시작, 길이] (전체 좌표).
const HAIR_EXTRA := {
	"ponytail": [[6, 24, 2], [7, 24, 3], [8, 25, 3], [9, 25, 3], [10, 26, 2], [11, 26, 2],
		[12, 26, 2], [13, 26, 2], [14, 25, 2]],
	"bun": [[1, 14, 4], [2, 13, 6], [3, 13, 6], [4, 14, 4]],
}

## 왼쪽 좌표만 적고 대칭 복사.
const ACCESSORIES := {
	"glasses": {"color": "#2a2630", "px": [[9, 9], [10, 9], [11, 9], [12, 9], [13, 9], [9, 10], [13, 10],
		[9, 11], [13, 11], [9, 12], [10, 12], [11, 12], [12, 12], [13, 12], [14, 10], [15, 10]]},
	"earphones": {"color": "#f4f4f4", "px": [[7, 11], [7, 12]]},
	"blush": {"color": "#f08a8a", "px": [[9, 13], [10, 13]]},
	"freckles": {"color": "#9a5a3a", "px": [[9, 12], [11, 13]]},
}


## 헤어별 덮어쓸 줄 {y: 왼쪽 절반 문자열}. '.'은 아래를 그대로 둠.
static func hair_rows(hair: String) -> Dictionary:
	var rows := {5: "..........HHHHHH", 6: "........HHHHHHHH", 7: "........HHHHHHHH"}
	match hair:
		"bob":
			rows[8] = ".......HHHH....."
			for y in range(9, 14):
				rows[y] = ".......HH......."
			rows[14] = ".......HHH......"
		"long":
			rows[8] = ".......HHHH....."
			for y in range(9, 16):
				rows[y] = ".......HH......."
			for y in range(16, 24):
				rows[y] = ".....HHHH......."
		_:  # short, ponytail, bun
			rows[8] = "........HHH....."
			rows[9] = "........H......."
	return rows


static func build_mask(hair: String) -> Array[String]:
	var half: Array[String] = []
	for r in BASE:
		half.append(r)
	var overlay := hair_rows(hair)
	for y in overlay:
		var src: String = overlay[y]
		var row := half[y]
		var merged := ""
		for x in 16:
			merged += row[x] if src[x] == "." else src[x]
		half[y] = merged

	var rows: Array[String] = []
	for left in half:
		rows.append(left + left.reverse())
	for run in HAIR_EXTRA.get(hair, []):
		var y: int = run[0]
		var row := rows[y]
		for x in range(run[1], run[1] + run[2]):
			row = row.substr(0, x) + "H" + row.substr(x + 1)
		rows[y] = row
	return rows


## looks: 상태 외형 (§4-4, core/butler_looks.gd) "tired" | "scruffy" | "blush" | "suit"
static func render(butler: Dictionary, options: Dictionary, looks: Array = []) -> Image:
	var layers: Dictionary = options.get("layers", {})
	var hair_c := _rgb(layers, "hairColor", butler.get("hairColor"))
	var skin_c := _rgb(layers, "skin", butler.get("skin"))
	var outfit_c := SUIT if looks.has("suit") else _rgb(layers, "outfitColor", butler.get("outfitColor"))
	var colors := {"s": skin_c, "a": skin_c, "H": hair_c, "o": outfit_c, "y": EYE, "w": MOUTH, "P": PANTS, "k": SHOES}

	var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
	var mask := build_mask(str(butler.get("hair", "short")))
	for y in mask.size():
		var row := mask[y]
		for x in row.length():
			var ch := row[x]
			if colors.has(ch):
				img.set_pixel(x + OX, y + OY, colors[ch])

	for acc in butler.get("accessories", []):
		var def: Dictionary = ACCESSORIES.get(acc, {})
		if def.is_empty():
			continue
		var c := Color(def["color"])
		for p in def["px"]:
			img.set_pixel(p[0] + OX, p[1] + OY, c)
			img.set_pixel(31 - p[0] + OX, p[1] + OY, c)

	_apply_looks(img, looks, skin_c, hair_c)
	CatArt.draw_outline(img, OUTLINE)
	return img


const SUIT := Color("#33395a")
const LOOKS_PX := {
	# 다크서클 + 처진 입꼬리 + 삐친 머리
	"tired": [["#7d6a8a", [[10, 12], [11, 12], [12, 12]]], ["#b0605a", [[14, 15]]], ["hair", [[12, 4], [13, 3], [9, 5]]]],
	# 수염 자국 + 옷 얼룩
	"scruffy": [["#6b6470", [[12, 15], [14, 16], [13, 16], [11, 14]]], ["#c9b27a", [[10, 24], [11, 24], [11, 25]]]],
	"blush": [["#f08a8a", [[9, 13], [10, 13]]]],
	# 흰 셔츠 V + 넥타이 (가운데 줄은 대칭 복사 안 함)
	"suit": [["#f4f4f4", [[14, 17], [15, 17], [15, 18], [14, 18], [15, 19]]], ["#d0614c", [[15, 18], [15, 19], [15, 20], [15, 21], [15, 22]]]],
}


static func _apply_looks(img: Image, looks: Array, skin_c: Color, hair_c: Color) -> void:
	for look in looks:
		for group in LOOKS_PX.get(look, []):
			var c: Color = hair_c if group[0] == "hair" else Color(group[0])
			for p in group[1]:
				img.set_pixel(p[0] + OX, p[1] + OY, c)
				img.set_pixel(31 - p[0] + OX, p[1] + OY, c)


static func _rgb(layers: Dictionary, layer: String, id: Variant) -> Color:
	var o := Options.find(Options.layer_options(layers, layer), id)
	return Color(o.get("rgb", "#ff00ff"))
