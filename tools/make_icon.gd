## 앱 아이콘을 첫 프리셋 고양이 얼굴로 만듦: <godot> --headless --path . -s res://tools/make_icon.gd → art/icon/*.png
extends SceneTree

const CatArt := preload("res://scripts/art/cat_art.gd")
const UiKit := preload("res://scripts/ui/ui_kit.gd")
const JsonData := preload("res://scripts/core/json_data.gd")
const BG := Color("#ffcc4d")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://art/icon")
	var opts: Dictionary = JsonData.as_dict(JsonData.load_data("cat_options"))
	var cat := UiKit.outlined(CatArt.render(opts["presets"][0]["cat"], opts))
	cat = cat.get_region(cat.get_used_rect())
	# 앱 서랍용(둥근 틀에 잘림): 가운데 66% 안에 들어가게
	_make(cat, 432, 0.56, Color(0, 0, 0, 0)).save_png("res://art/icon/adaptive_fg.png")
	_make(cat, 432, 0.0, BG).save_png("res://art/icon/adaptive_bg.png")
	_make(cat, 192, 0.8, BG).save_png("res://art/icon/icon_192.png")
	_make(cat, 512, 0.8, BG).save_png("res://art/icon/icon.png")
	quit()


func _make(cat: Image, size: int, fill: float, bg: Color) -> Image:
	var out := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	out.fill(bg)
	var k := int(size * fill / maxi(cat.get_width(), cat.get_height()))
	if k > 0:
		var c: Image = cat.duplicate()
		c.resize(cat.get_width() * k, cat.get_height() * k, Image.INTERPOLATE_NEAREST)
		out.blend_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), (Vector2i(size, size) - c.get_size()) / 2)
	return out
