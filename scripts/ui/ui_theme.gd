## 밝은 일지 톤 테마. 크림색 종이 + 진한 잉크 외곽선 + 노랑/민트 포인트.
## 픽셀 느낌을 위해 모든 StyleBox는 안티앨리어싱 없이, 아래쪽 테두리를 두껍게(눌리는 버튼 느낌).
extends RefCounted

const INK := Color("#2d2a3e")
const INK_SOFT := Color("#6b6578")
const PAPER := Color("#fbf5e9")
const PAPER_LINE := Color("#efe5d3")
const CARD := Color("#fffdf8")
const BUTTON := Color("#fffaf0")
const BUTTON_HOVER := Color("#fff1cf")
const BUTTON_PRESS := Color("#ffe39a")
const DISABLED := Color("#ece6da")
const YELLOW := Color("#ffcc4d")
const YELLOW_HOVER := Color("#ffd970")
const YELLOW_PRESS := Color("#f2b632")
const MINT := Color("#8edbc9")
const MINT_DARK := Color("#3aa58f")
const ORANGE := Color("#d9762b")
const WARN := Color("#d9534f")
const WALL := Color("#dff0f5")
const WALL_LINE := Color("#cbe4ec")
const FLOOR := Color("#f2d6ac")
const FLOOR_LINE := Color("#ddb985")
const SKY := Color("#a9def2")
const NIGHT := Color("#2b2f55")
const NIGHT_PANEL := Color("#3d4275")
const NIGHT_TEXT := Color("#eae6ff")
const GOOD := Color("#2f9a6a")
const BAD := Color("#d4553f")

## 스탯 바 색 (없는 id는 MINT).
const STAT_COLORS := {
	"mental": Color("#a98ef0"),
	"life": Color("#73c98a"),
	"social": Color("#62b6ec"),
	"love": Color("#f58fae"),
	"work": Color("#f5a54a"),
	"bond": Color("#e8c547"),
}

const JsonData := preload("res://scripts/core/json_data.gd")

static var _cached: Theme
static var _tiers = null  # Array[{upTo, font: Font, size}] — 비어 있으면 기본 폰트
static var _fonts := {}


static func get_theme() -> Theme:
	if _cached == null:
		_cached = build()
	return _cached


## 실행 인자 --<name>=<값> (비교 캡처용). 없으면 "".
static func _cmd_arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.trim_prefix("--%s=" % name)
	return ""


## 쓸 폰트 세트 id. data/ui.json의 font, 실행 인자 --ui-font=<id>가 있으면 그게 우선.
static func font_set_id() -> String:
	var arg := _cmd_arg("ui-font")
	return arg if arg != "" else str(JsonData.as_dict(JsonData.load_data("ui")).get("font", "default"))


static func _load_tiers() -> Array:
	if _tiers != null:
		return _tiers
	_tiers = []
	var ui := JsonData.as_dict(JsonData.load_data("ui"))
	var set_def: Dictionary = ui.get("fontSets", {}).get(font_set_id(), {})
	# 자간(원본 픽셀 단위)·세로 배율. --ui-spacing=, --ui-scale-y= 로 덮어쓸 수 있음.
	var spacing := float(set_def.get("spacingGlyph", 0))
	var scale_y := float(set_def.get("scaleY", 1.0))
	if _cmd_arg("ui-spacing") != "":
		spacing = _cmd_arg("ui-spacing").to_float()
	if _cmd_arg("ui-scale-y") != "":
		scale_y = _cmd_arg("ui-scale-y").to_float()
	# 줄 간격 가감(원본 픽셀 단위, 음수면 촘촘). --ui-line= 로 덮어쓸 수 있음.
	var line := float(set_def.get("lineSpacing", 0))
	if _cmd_arg("ui-line") != "":
		line = _cmd_arg("ui-line").to_float()
	for t in set_def.get("tiers", []):
		var path := str(t["file"])
		var size := int(t["size"])
		var mult := float(size) / float(t.get("px", size))
		var key := "%s@%d" % [path, size]
		if not _fonts.has(key):
			var base: FontFile = load(path)
			if base == null:
				push_error("폰트 로드 실패: " + path)
				continue
			base.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			base.hinting = TextServer.HINTING_NONE
			base.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			base.generate_mipmaps = false
			var v := FontVariation.new()
			v.base_font = base
			v.spacing_glyph = roundi(spacing * mult)
			v.variation_transform = Transform2D(Vector2(1, 0), Vector2(0, scale_y), Vector2.ZERO)
			# 납작해진 만큼 줄 높이도 줄임
			var shrink := roundi(size * (1.0 - scale_y)) - roundi(line * mult)
			v.spacing_top = -(shrink / 2)
			v.spacing_bottom = -(shrink - shrink / 2)
			_fonts[key] = v
		_tiers.append({"upTo": int(t["upTo"]), "font": _fonts[key], "size": size})
	return _tiers


## 요청한 글자 크기 → {font (null이면 테마 기본), size}. 픽셀 폰트는 정해진 크기로 맞춤.
static func text_style(requested: int) -> Dictionary:
	for t in _load_tiers():
		if requested <= t["upTo"]:
			return {"font": t["font"], "size": t["size"]}
	return {"font": null, "size": requested}


## 컨트롤 글자에 폰트·크기 적용. UI 코드는 font_size를 직접 넣지 말고 이걸 쓴다.
static func apply_text(c: Control, requested: int) -> void:
	var st := text_style(requested)
	if st["font"] != null:
		c.add_theme_font_override("font", st["font"])
	c.add_theme_font_size_override("font_size", st["size"])


static func box(bg: Color, border: Color = INK, top: int = 1, bottom: int = 2, radius: int = 3, margin_h: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = 1
	s.border_width_right = 1
	s.border_width_top = top
	s.border_width_bottom = bottom
	s.set_corner_radius_all(radius)
	s.anti_aliasing = false
	s.content_margin_left = margin_h
	s.content_margin_right = margin_h
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


static func stat_color(id: String) -> Color:
	return STAT_COLORS.get(id, MINT)


static func build() -> Theme:
	var t := Theme.new()
	var base := text_style(10)
	if base["font"] != null:
		t.default_font = base["font"]
	t.default_font_size = base["size"]

	# 글자
	t.set_color("font_color", "Label", INK)

	# 기본 버튼: 크림 바탕
	_button_styles(t, "Button", BUTTON, BUTTON_HOVER, BUTTON_PRESS)
	# 주요 버튼(다음·시작): 노랑
	t.set_type_variation("PrimaryButton", "Button")
	_button_styles(t, "PrimaryButton", YELLOW, YELLOW_HOVER, YELLOW_PRESS)
	# 토글 켜짐: 민트
	t.set_stylebox("pressed", "ToggleButton", box(MINT, INK, 2, 1))
	t.set_stylebox("hover_pressed", "ToggleButton", box(MINT, INK, 2, 1))
	t.set_type_variation("ToggleButton", "Button")
	for state in ["normal", "hover", "disabled", "focus"]:
		t.set_stylebox(state, "ToggleButton", t.get_stylebox(state, "Button"))

	# 입력칸
	var le := box(Color.WHITE, INK, 1, 1, 1, 3)
	t.set_stylebox("normal", "LineEdit", le)
	var le_focus := box(Color.WHITE, MINT_DARK, 1, 1, 1, 3)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_stylebox("read_only", "LineEdit", box(DISABLED, INK_SOFT, 1, 1, 1, 3))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(INK_SOFT, 0.7))
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", Color(MINT, 0.6))
	t.set_color("font_selected_color", "LineEdit", INK)

	# 카드 (PanelContainer 기본)
	var card := box(CARD, INK, 1, 2, 4)
	card.content_margin_left = 8
	card.content_margin_right = 8
	card.content_margin_top = 6
	card.content_margin_bottom = 6
	t.set_stylebox("panel", "PanelContainer", card)
	# 작은 꼬리표 (예: '1장 · 1일차')
	t.set_type_variation("TagLabel", "Label")
	var tag := box(YELLOW, INK, 1, 1, 3, 5)
	t.set_stylebox("normal", "TagLabel", tag)
	t.set_color("font_color", "TagLabel", INK)
	# 화면 제목 알약 (잉크 바탕 + 크림 글자)
	t.set_type_variation("HeaderLabel", "Label")
	var head := box(INK, INK, 1, 1, 4, 10)
	head.content_margin_top = 3
	head.content_margin_bottom = 3
	t.set_stylebox("normal", "HeaderLabel", head)
	t.set_color("font_color", "HeaderLabel", CARD)
	# 밤 화면 패널·버튼
	t.set_type_variation("NightPanel", "PanelContainer")
	var np := box(NIGHT, INK, 1, 2, 4)
	np.content_margin_left = 8
	np.content_margin_right = 8
	np.content_margin_top = 6
	np.content_margin_bottom = 6
	t.set_stylebox("panel", "NightPanel", np)
	t.set_type_variation("NightButton", "Button")
	_button_styles(t, "NightButton", NIGHT_PANEL, NIGHT_PANEL.lightened(0.12), YELLOW)
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(c, "NightButton", NIGHT_TEXT)
	t.set_stylebox("disabled", "NightButton", box(NIGHT.lightened(0.05), INK, 1, 1))
	t.set_color("font_disabled_color", "NightButton", Color(NIGHT_TEXT, 0.35))
	# 대사 상자
	t.set_type_variation("DialogPanel", "PanelContainer")
	var dp := box(CARD, INK, 2, 3, 4)
	dp.content_margin_left = 10
	dp.content_margin_right = 10
	dp.content_margin_top = 8
	dp.content_margin_bottom = 8
	t.set_stylebox("panel", "DialogPanel", dp)

	# 스탯 바
	t.set_stylebox("background", "ProgressBar", box(PAPER_LINE, INK, 1, 1, 1, 0))
	var fill := box(MINT, INK, 0, 0, 0, 0)
	t.set_stylebox("fill", "ProgressBar", fill)

	# 스크롤
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	var track := StyleBoxFlat.new()
	track.bg_color = PAPER_LINE
	track.content_margin_left = 2
	track.content_margin_right = 1
	t.set_stylebox("scroll", "VScrollBar", track)
	var grab := StyleBoxFlat.new()
	grab.bg_color = INK_SOFT
	grab.anti_aliasing = false
	t.set_stylebox("grabber", "VScrollBar", grab)
	var grab_hi := grab.duplicate()
	grab_hi.bg_color = INK
	t.set_stylebox("grabber_highlight", "VScrollBar", grab_hi)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab_hi)
	return t


static func _button_styles(t: Theme, type: String, normal: Color, hover: Color, press: Color) -> void:
	t.set_stylebox("normal", type, box(normal))
	t.set_stylebox("hover", type, box(hover))
	# 눌림: 위 테두리를 두껍게 해서 글자가 1px 내려감
	t.set_stylebox("pressed", type, box(press, INK, 2, 1))
	t.set_stylebox("hover_pressed", type, box(press, INK, 2, 1))
	t.set_stylebox("disabled", type, box(DISABLED, INK_SOFT, 1, 1))
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, type, INK)
	t.set_color("font_disabled_color", type, Color(INK_SOFT, 0.8))
