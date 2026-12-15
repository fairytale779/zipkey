extends "res://tests/test_case.gd"

const JsonData := preload("res://scripts/core/json_data.gd")
const CatArt := preload("res://scripts/art/cat_art.gd")
const ButlerArt := preload("res://scripts/art/butler_art.gd")

var cat_opts: Dictionary = JsonData.load_data("cat_options")
var butler_opts: Dictionary = JsonData.load_data("butler_options")


func _cat(overrides: Dictionary = {}) -> Dictionary:
	var c := {"body": "short_slim", "pattern": "solid", "color": "black", "white": "none", "eye": "yellow", "marks": []}
	c.merge(overrides, true)
	return c


func test_mask_halves_are_16_wide() -> void:
	for r in CatArt.HEAD:
		assert_eq(r.length(), 16, "고양이 머리 " + r)
	for y in CatArt.HEAD_LONG:
		assert_eq(CatArt.HEAD_LONG[y].length(), 16, "장모 머리 %d" % y)
	for body in CatArt.BODY:
		for r in CatArt.BODY[body]:
			assert_eq(r.length(), 16, "%s 몸통 %s" % [body, r])
	for r in ButlerArt.BASE:
		assert_eq(r.length(), 16, "집사 " + r)
	for hair in ButlerArt.HAIR_IDS:
		var rows := ButlerArt.hair_rows(hair)
		for y in rows:
			assert_eq(rows[y].length(), 16, "헤어 %s %d" % [hair, y])


func test_cat_masks_fit_canvas() -> void:
	for body in ["short_slim", "short_chubby", "long"]:
		var m := CatArt.build_mask(body)
		assert_eq(m.size(), CatArt.MASK_H, body + " 높이")
		for r in m:
			assert_eq(r.length(), CatArt.MASK_W, body + " 폭")


func test_every_cat_option_renders() -> void:
	var layers: Dictionary = cat_opts["layers"]
	for layer in layers:
		for o in layers[layer]["options"]:
			var img := CatArt.render(_cat({layer: o["id"]}), cat_opts)
			assert_eq(img.get_size(), Vector2i(CatArt.W, CatArt.H), "%s=%s 크기" % [layer, o["id"]])
	assert_eq(CatArt.render(_cat(), cat_opts).get_pixel(0, 0).a, 0.0, "모서리는 투명")


func test_outline_surrounds_cat() -> void:
	var img := CatArt.render(_cat({"color": "white"}), cat_opts)
	var outline := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).is_equal_approx(CatArt.OUTLINE):
				outline += 1
	assert_true(outline > 40, "외곽선 픽셀 %d개" % outline)


func test_calico_ignores_fur_color() -> void:
	var a := CatArt.render(_cat({"pattern": "calico", "color": "black"}), cat_opts)
	var b := CatArt.render(_cat({"pattern": "calico", "color": "cream"}), cat_opts)
	assert_eq(a.get_data(), b.get_data(), "삼색은 털색 무관")


func test_marks_change_pixels_with_contrast() -> void:
	var plain := CatArt.render(_cat({"color": "white"}), cat_opts)
	var marked := CatArt.render(_cat({"color": "white", "marks": ["mustache_r"]}), cat_opts)
	var p := Vector2i(18 + CatArt.OX, 11 + CatArt.OY)
	assert_true(plain.get_pixelv(p) != marked.get_pixelv(p), "마크 위치가 바뀜")
	assert_true(marked.get_pixelv(p).get_luminance() < 0.3, "흰 털 위 마크는 어두움")
	var dark := CatArt.render(_cat({"color": "black", "marks": ["mustache_r"]}), cat_opts)
	assert_true(dark.get_pixelv(p).get_luminance() > 0.7, "검은 털 위 마크는 밝음")


func test_odd_eyes_differ() -> void:
	var img := CatArt.render(_cat({"eye": "odd"}), cat_opts)
	var left := img.get_pixel(11 + CatArt.OX, 7 + CatArt.OY)
	var right := img.get_pixel(31 - 11 + CatArt.OX, 7 + CatArt.OY)
	assert_true(not left.is_equal_approx(right), "오드아이 좌우 색 다름")


func test_every_butler_option_renders() -> void:
	var base := {"hair": "short", "hairColor": "black", "skin": 0, "outfitColor": "gray", "accessories": []}
	var layers: Dictionary = butler_opts["layers"]
	for layer in layers:
		for o in layers[layer]["options"]:
			var b := base.duplicate()
			b[layer] = o["id"]
			assert_eq(ButlerArt.render(b, butler_opts).get_size(), Vector2i(ButlerArt.W, ButlerArt.H), "%s=%s" % [layer, o["id"]])
	var with_acc := base.duplicate()
	with_acc["accessories"] = ["glasses", "earphones"]
	assert_true(ButlerArt.render(with_acc, butler_opts).get_data() != ButlerArt.render(base, butler_opts).get_data(), "액세서리 반영")


## 장소 그림: 날씨 그림이 있으면 그걸, 없으면 맑은 날 그림.
func test_place_weather_art() -> void:
	var PV := preload("res://scripts/explore/place_view.gd")
	assert_eq(PV.art_path("res://art/bg/town.png", "rain"), "res://art/bg/town_rain.png")
	assert_eq(PV.art_path("res://art/bg/town.png", "cloudy"), "res://art/bg/town.png")
	assert_eq(PV.art_path("res://art/bg/alley.png", "sunny"), "res://art/bg/alley.png")
	assert_eq(PV.art_path("", "rain"), "")
	assert_eq(PV.art_path("res://art/bg/board.png", "snow"), "res://art/bg/board_snow.png")


## weatherRects 는 그 장소의 뒤질 곳을 빠짐없이 담고, 그 날씨 그림이 실제로 있어야 함.
func test_weather_rects_complete() -> void:
	var PV := preload("res://scripts/explore/place_view.gd")
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/ch1_town.json"))
	for p in map["places"]:
		for w in p.get("weatherRects", {}):
			assert_true(PV.art_path(p["art"]["file"], w) != p["art"]["file"], "날씨 그림 없음: %s %s" % [p["id"], w])
			for s in p["spots"]:
				assert_true(p["weatherRects"][w].has(s["id"]), "자리 빠짐: %s %s %s" % [p["id"], w, s["id"]])
