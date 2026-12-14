## 플레이스홀더 아이템·개 픽셀아트. 실제 아트가 나오면 교체할 것 (render 시그니처 유지).
extends RefCounted

const CatArt := preload("res://scripts/art/cat_art.gd")

const OUTLINE := Color("#241e2a")

## 아이템 그림: 글자 → 색. 바깥 1px 외곽선은 자동.
const ICONS := {
	"fish": [[
		"..........",
		"...bbbb..b",
		".bbbbbbbbb",
		"bbwbbbbbb.",
		"bbbbbbbbb.",
		".lllllllbb",
		"...llll..l",
		"..........",
	], {"b": "#6fa3c7", "w": "#ffffff", "l": "#cfe6f2"}],
	"coin": [[
		"..yyyy..",
		".yywwyy.",
		"yywyyyyy",
		"yywyyydy",
		"yyyyyydy",
		"yyyyddyy",
		".yydddy.",
		"..yyyy..",
	], {"y": "#ffd95e", "w": "#fff6c4", "d": "#e0a72e"}],
	"flyer_job": [[
		"wwwwwww",
		"wrrrrrw",
		"wwwwwww",
		"wgggggw",
		"wgggwww",
		"wwwwwww",
		"wggggww",
		"wwwwwww",
	], {"w": "#fffdf6", "r": "#ff5d47", "g": "#b7aea3"}],
	"coupon": [[
		"pppppppppp",
		"pwwwpwwwwp",
		"pw%wpwwwwp",
		"pwwwpwggwp",
		"pwwwpwwwwp",
		"pppppppppp",
	], {"p": "#f58fae", "w": "#fffdf6", "%": "#d9534f", "g": "#6b6578"}],
	"flyer_gym": [[
		"wwwwwww",
		"wbbbbbw",
		"wwwwwww",
		"wkwwwkw",
		"wkkkkkw",
		"wkwwwkw",
		"wwwwwww",
		"wgggggw",
	], {"w": "#fffdf6", "b": "#62b6ec", "k": "#2d2a3e", "g": "#b7aea3"}],
	"hairtie": [[
		"..pppp..",
		".p....p.",
		"p......p",
		"p......p",
		".p....p.",
		"..pppp..",
	], {"p": "#f08bb0"}],
	"bottlecap": [[
		".rrrrrr.",
		"rrwwrrrr",
		"rwrrrrrr",
		"rrrrrrrr",
		"drdrdrdr",
		".d.d.d.d",
	], {"r": "#d9534f", "w": "#ffb3a8", "d": "#9e3a36"}],
	"bug": [[
		"k......k",
		".k....k.",
		"..gggg..",
		".gGgGgg.",
		"kgggggGk",
		".gGgggg.",
		"k.gggg.k",
	], {"g": "#5a8a5c", "G": "#87b86a", "k": "#2d2a3e"}],
	"usb": [[
		".ssss.",
		".sggs.",
		".ssss.",
		"bbbbbb",
		"bbwbbb",
		"bbbbbb",
		"bbbbbb",
		".bbbb.",
	], {"s": "#c9c9d1", "g": "#6b6578", "b": "#4b7bd6", "w": "#a9c4f5"}],
}

const DOG := [
	"............ee....",
	"...........eeee...",
	"..........dddddd..",
	".........dddkddd..",
	".........ddddddnn.",
	"t.......ddddddddn.",
	"tt..dddddddddd....",
	".tdddddddddddd....",
	"..dddddddddddd....",
	"..ddlllllllldd....",
	"..dd.dd...dd.dd...",
	"..dd.dd...dd.dd...",
]
const DOG_COLORS := {"d": "#c98b52", "e": "#8a5a3b", "k": "#15121a", "n": "#2d2a3e", "l": "#e3b789", "t": "#c98b52"}


static func render(id: String) -> Image:
	var def: Array = ICONS.get(id, [["mmmm", "mmmm", "mmmm", "mmmm"], {"m": "#ff00ff"}])
	return _paint(def[0], def[1])


static func render_dog() -> Image:
	return _paint(DOG, DOG_COLORS)


static func _paint(rows: Array, colors: Dictionary) -> Image:
	var w := 0
	for r in rows:
		w = maxi(w, str(r).length())
	var img := Image.create_empty(w + 2, rows.size() + 2, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row := str(rows[y])
		for x in row.length():
			var ch := row[x]
			if colors.has(ch):
				img.set_pixel(x + 1, y + 1, Color(colors[ch]))
	CatArt.draw_outline(img, OUTLINE)
	return img
