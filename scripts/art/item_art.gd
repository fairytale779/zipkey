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
	"paw": [[
		"..k..k..",
		".kkk.kkk",
		".kkk.kkk",
		"........",
		"..kkkk..",
		".kkkkkk.",
		".kkkkkk.",
		"..kk.kk.",
	], {"k": "#c98b52"}],
	"key": [[
		".yyy....",
		"y...y...",
		"y...yyyyy",
		"y...y.y.y",
		".yyy..y..",
	], {"y": "#e0b23a"}],
	"glove": [[
		".r.r.r..",
		".r.r.r..",
		".rrrrr.r",
		".rrrrrrr",
		".rrrrrr.",
		".rrrrr..",
		".wwwww..",
	], {"r": "#d9534f", "w": "#fffdf6"}],
	"earphone": [[
		"..kkkk..",
		".k....k.",
		"k......k",
		"k......k",
		"ww....ww",
		"ww....ww",
	], {"k": "#2d2a3e", "w": "#f2f2f5"}],
	"kid_shoe": [[
		"...pp...",
		"..pppp..",
		"..pwpp..",
		".pppppp.",
		"pppppppp",
		"wwwwwwww",
	], {"p": "#f58fae", "w": "#fffdf6"}],
	"kongi": [[
		"o.....o.",
		"oo...oo.",
		"ooooooo.",
		"oeooeoo.",
		"ooonooo.",
		".ooooo.o",
		".wwwwwoo",
		".w.w.w..",
	], {"o": "#f2d7a6", "e": "#4b7bd6", "n": "#f08bb0", "w": "#fffdf6"}],
	"treasure_box": [[
		"bbbbbbbb",
		"byyyyyyb",
		"bbbbbbbb",
		"bbbybbbb",
		"bbbybbbb",
		"bbbbbbbb",
	], {"b": "#9b6a3c", "y": "#ffd95e"}],
	"parcel_box": [[
		"cccccccc",
		"cccttccc",
		"cccttccc",
		"cccccccc",
		"cccccccc",
		"cccccccc",
	], {"c": "#d6a86a", "t": "#8a6a3c"}],
	"pizza_box": [[
		"wwwwwwww",
		"wrrrrrrw",
		"wryyyyrw",
		"wryryyrw",
		"wryyyyrw",
		"wrrrrrrw",
		"wwwwwwww",
	], {"w": "#f1e3c6", "r": "#d9583f", "y": "#ffcf5a"}],
	"sock": [[
		"..ww....",
		"..ww....",
		"..bb....",
		"..ww....",
		"..wwww..",
		"..wwwww.",
		"...wwww.",
	], {"w": "#fdf6ea", "b": "#6f9fd8"}],
	"letter": [[
		"wwwwwwww",
		"wwwwwwww",
		"wrwwwwrw",
		"wwrwwrww",
		"wwwrrwww",
		"wwwwwwww",
	], {"w": "#fffaf0", "r": "#e58aa6"}],
	"ribbon": [[
		"rr....rr",
		"rrr..rrr",
		".rrddrr.",
		"..rddr..",
		".rrddrr.",
		"rrr..rrr",
		"r......r",
	], {"r": "#f06a8a", "d": "#c94a6c"}],
	"old_collar": [[
		"..rrrr..",
		".r....r.",
		"r......r",
		"r......r",
		".r....r.",
		"..ryyr..",
		"...yy...",
	], {"r": "#a1573f", "y": "#e0b23a"}],
	"watering_can": [[
		"..bbb...",
		".b...b..",
		"bbbbbb.b",
		"bbbbbbbb",
		"bbbbbb..",
		"bbbbbb..",
		".bbbb...",
	], {"b": "#5fa8a0"}],
	"kitten": [[
		"c....c..",
		"cc..cc..",
		"cccccc..",
		"cecccec.",
		"ccnccc..",
		".cccccc.",
		".cwwccc.",
		".c.cc.c.",
	], {"c": "#f3c98b", "e": "#3d7a4a", "n": "#f08bb0", "w": "#fffdf6"}],
	"bell": [[
		"...yy...",
		"..yyyy..",
		"..ywyy..",
		".yywyyy.",
		".yyyyyy.",
		"yyyyyyyy",
		"...oo...",
	], {"y": "#ffd95e", "w": "#fff6c4", "o": "#b8862b"}],
	"umbrella": [[
		"..bbbb..",
		".bbbbbb.",
		"bbbbbbbb",
		"....k...",
		"....k...",
		"..k.k...",
		"...k....",
	], {"b": "#5b8ccf", "k": "#2d2a3e"}],
	"tangerine": [[
		"...gg...",
		"..oooo..",
		".oooooo.",
		".oowooo.",
		".oooooo.",
		"..oooo..",
	], {"o": "#f39a2e", "g": "#5a8a5c", "w": "#ffd08a"}],
	"clover": [[
		".gg.gg..",
		"gggggg..",
		".gggg...",
		"gggggg..",
		".gg.gg..",
		"...d....",
		"...d....",
	], {"g": "#4fae5a", "d": "#3a7a40"}],
	"flyer_suit": [[
		"wwwwwww",
		"www.www",
		"wwnnnww",
		"wwwnwww",
		"wwnnnww",
		"wwwnwww",
		"wwwwwww",
	], {"w": "#fffdf6", "n": "#34406b"}],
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
