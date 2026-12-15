## 원본 그림(art/bg/src/*.webp)을 게임용 PNG 로 바꿈.
##   <godot> --headless --path . -s res://tools/import_art.gd
## - 동네·장소 (941x1672) → art/bg/<이름>.png (340x604)
## - room_*.webp (빈 방, 정사각형) → art/room/<이름>.png (640x640)
## - decor_<칸>.webp (마젠타 배경 시트) → 마젠타를 지우고 가로로 하나씩 잘라 art/decor/<칸>_<번호>.png
##   크기는 data/decor.json 의 w 의 2배 폭 (화면에서 줄여 그림).
## 원본은 가짜 픽셀아트라서 Lanczos 로 줄임 (부록 A-2: 나중에 픽셀 툴로 정리할 것).
extends SceneTree

const W := 340
const H := 604
const ROOM := 640


func _init() -> void:
	var decor_w := _decor_widths()
	var src := ProjectSettings.globalize_path("res://art/bg/src")
	for d in ["res://art/room", "res://art/decor"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	for f in DirAccess.get_files_at(src):
		if not f.ends_with(".webp"):
			continue
		var img := Image.load_from_file(src.path_join(f))
		if img == null:
			printerr("못 읽음: " + f)
			continue
		img.convert(Image.FORMAT_RGBA8)
		var base := f.get_basename()
		if base.begins_with("room_"):
			img.resize(ROOM, ROOM, Image.INTERPOLATE_LANCZOS)
			_save(img, "res://art/room/%s.png" % base)
		elif base.begins_with("decor_"):
			var sheet := base.trim_prefix("decor_")
			var parts := split_sheet(img)
			for i in parts.size():
				var key := "%s_%d" % [sheet, i]
				var p: Image = parts[i]
				var tw := int(decor_w.get(key, 120)) * 2
				if tw < p.get_width():
					p.resize(tw, maxi(1, roundi(float(p.get_height()) * tw / p.get_width())), Image.INTERPOLATE_LANCZOS)
				_save(p, "res://art/decor/%s.png" % key)
		else:
			img.resize(W, H, Image.INTERPOLATE_LANCZOS)
			_save(img, "res://art/bg/%s.png" % base)
	quit()


func _save(img: Image, path: String) -> void:
	img.save_png(ProjectSettings.globalize_path(path))
	print("→ %s (%dx%d)" % [path, img.get_width(), img.get_height()])


## 칸 시트 이름_번호 → 그림 폭 (커튼은 창문 폭에 맞추니 넉넉히).
func _decor_widths() -> Dictionary:
	var out := {}
	var f := FileAccess.open("res://data/decor.json", FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text())
	for it in d.get("items", []):
		if it.has("art"):
			out[str(it["art"])] = int(it.get("w", 200))
	return out


static func is_key(c: Color) -> bool:
	var lo := minf(c.r, c.b)
	return lo > 0.45 and c.g < lo * 0.62


## 마젠타를 투명으로 바꾸고, 빈 세로줄로 나뉜 덩어리를 왼쪽부터 잘라 돌려줌.
static func split_sheet(img: Image) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var cols := PackedInt32Array()
	cols.resize(w)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if is_key(c):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				cols[x] += 1
	# 덩어리 찾기 (작은 얼룩은 버림)
	var runs := []
	var start := -1
	for x in w + 1:
		var on := x < w and cols[x] >= 3
		if on and start < 0:
			start = x
		elif not on and start >= 0:
			if x - start >= 12:
				runs.append([start, x])
			start = -1
	var out := []
	for r in runs:
		var x0: int = r[0]
		var x1: int = r[1]
		var y0 := h
		var y1 := 0
		for y in h:
			for x in range(x0, x1):
				if img.get_pixel(x, y).a > 0.5:
					y0 = mini(y0, y)
					y1 = maxi(y1, y)
					break
		var part := img.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0 + 1))
		_despill(part)
		out.append(part)
	return out


## 가장자리에 남은 분홍 기운 빼기.
static func _despill(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var lo := minf(c.r, c.b)
			if c.g < lo * 0.8 and lo > 0.4:
				var edge := false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var p: Vector2i = Vector2i(x, y) + d
					if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height() or img.get_pixelv(p).a < 0.5:
						edge = true
				if edge:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
