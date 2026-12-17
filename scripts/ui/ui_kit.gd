## 코드로 UI를 조립할 때 쓰는 공용 위젯 팩토리.
## 기준 해상도 360×640. 글자 크기: 본문 10, 작은 글씨 8, 제목 12.
extends RefCounted

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const PaperBg := preload("res://scripts/ui/paper_bg.gd")
const Stage := preload("res://scripts/ui/stage.gd")
const WebLineEdit := preload("res://scripts/ui/web_line_edit.gd")

const ACCENT := UiTheme.ORANGE
const WARN := UiTheme.WARN
const MUTED := UiTheme.INK_SOFT

## 옵션 줄 왼쪽 이름 칸 너비.
const ROW_LABEL_W := 46
## 선택지 칩·이름 칸 높이 (폰에서 손가락으로 누르기 좋게).
const CHIP_H := 24


static func label(text: String, font_size: int = 10, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	UiTheme.apply_text(l, font_size)
	return l


## 여러 줄로 감기는 왼쪽 정렬 글.
static func para(text: String, font_size: int = 10) -> Label:
	var l := label(text, font_size, HORIZONTAL_ALIGNMENT_LEFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, font_size: int = 10) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	UiTheme.apply_text(b, font_size)
	return b


static func primary_button(text: String, font_size: int = 10) -> Button:
	var b := button(text, font_size)
	b.theme_type_variation = "PrimaryButton"
	return b


## 켜고 끄는 칩 (선택지). icon이 있으면 앞에 작은 색 견본.
static func chip(text: String, icon: Texture2D = null) -> Button:
	var b := button(text, 10)
	b.theme_type_variation = "ToggleButton"
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, CHIP_H)
	if icon != null:
		b.icon = icon
		b.add_theme_constant_override("h_separation", 3)
	return b


static func toggle(text: String) -> Button:
	var b := chip(text)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


## 색 견본 아이콘 (잉크 테두리 정사각형).
static func swatch(c: Color, size_px: int = 8) -> ImageTexture:
	var img := Image.create_empty(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(UiTheme.INK)
	img.fill_rect(Rect2i(1, 1, size_px - 2, size_px - 2), c)
	return ImageTexture.create_from_image(img)


## [이름] [칩 칩 칩 …] 한 줄. 칩이 넘치면 다음 줄로 감김.
## options: [{id, name, rgb?/rgbLeft?}]. 반환 {row, chips: {id: Button}}.
static func option_row(title: String, options: Array, on_pick: Callable, use_swatch := false) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var name_l := label(title, 8, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.custom_minimum_size = Vector2(ROW_LABEL_W, CHIP_H)
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	name_l.add_theme_color_override("font_color", MUTED)
	row.add_child(name_l)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 3)
	flow.add_theme_constant_override("v_separation", 3)
	row.add_child(flow)
	var chips := {}
	for o in options:
		var id: Variant = o.get("id")
		var icon: Texture2D = null
		if use_swatch:
			var rgb := str(o.get("rgb", o.get("rgbLeft", "")))
			if rgb != "":
				icon = swatch(Color(rgb))
		var b := chip(str(o.get("short", o.get("name", ""))), icon)
		b.pressed.connect(func() -> void: on_pick.call(id))
		flow.add_child(b)
		chips[id] = b
	return {"row": row, "chips": chips, "label": name_l}


## 자물쇠 그림 (잠긴 항목 앞에).
static func lock_icon() -> Texture2D:
	var rows := ["..kkkkk..", ".kk...kk.", ".k.....k.", ".k.....k.", "kkkkkkkkk", "kyyyyyyyk", "kyyykyyyk", "kyyykyyyk", "kyyyyyyyk", "kkkkkkkkk"]
	var img := Image.create_empty(9, 10, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in 9:
			if rows[y][x] != ".":
				img.set_pixel(x, y, UiTheme.INK if rows[y][x] == "k" else UiTheme.YELLOW)
	return ImageTexture.create_from_image(img)


## 선택 상태 맞추기. selected는 값 하나 또는 배열.
static func sync_chips(chips: Dictionary, selected: Variant) -> void:
	for id in chips:
		var on: bool = selected.has(id) if selected is Array else id == selected
		chips[id].set_pressed_no_signal(on)


static func name_row(title: String, max_len: int, placeholder: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var name_l := label(title, 8, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.custom_minimum_size = Vector2(ROW_LABEL_W, 0)
	name_l.add_theme_color_override("font_color", MUTED)
	var edit := LineEdit.new()
	edit.max_length = max_len
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.custom_minimum_size = Vector2(0, CHIP_H)
	UiTheme.apply_text(edit, 10)
	edit.add_child(WebLineEdit.new())  # 웹에선 진짜 입력칸을 겹침 (폰 키보드·한글)
	row.add_child(name_l)
	row.add_child(edit)
	return {"row": row, "edit": edit}


## 픽셀 스프라이트 미리보기 (정수 배율).
static func sprite(img_size: Vector2i, scale: int) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.custom_minimum_size = Vector2(img_size * scale)
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return t


## 픽셀 그림 둘레에 흰 테두리를 1px 둘러서 배경에서 도드라지게 함 (그림이 1px씩 커짐).
static func outlined(img: Image, color: Color = Color("#fffdf6")) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var out := Image.create(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(1, 1))
	var src := out.duplicate()
	for y in h + 2:
		for x in w + 2:
			if src.get_pixel(x, y).a > 0.1:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var px: Vector2i = Vector2i(x, y) + d
				if px.x >= 0 and px.y >= 0 and px.x < w + 2 and px.y < h + 2 and src.get_pixelv(px).a > 0.5:
					out.set_pixel(x, y, color)
					break
	return out


static func image_rect(img: Image, scale: int) -> TextureRect:
	var t := sprite(Vector2i(img.get_width(), img.get_height()), scale)
	t.texture = ImageTexture.create_from_image(img)
	return t


## 카드 안에 든 세로 스크롤 목록. root를 화면에 붙이고 list에 행을 넣는다.
static func scroll_list() -> Dictionary:
	var c := card()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)
	return {"root": c, "scroll": scroll, "list": list}


## 흰 카드 패널.
static func card() -> PanelContainer:
	return PanelContainer.new()


## 카드 + 안쪽 세로 박스. 반환 {root, box}.
static func card_box(separation: int = 3) -> Dictionary:
	var c := card()
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", separation)
	c.add_child(b)
	return {"root": c, "box": b}


## 노란 꼬리표 라벨 (예: '1장 · 1일차').
static func tag(text: String, font_size: int = 10) -> Label:
	var l := label(text, font_size)
	l.theme_type_variation = "TagLabel"
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return l


## 화면 제목 알약.
static func header_pill(text: String) -> Label:
	var l := label(text, 12)
	l.theme_type_variation = "HeaderLabel"
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


## 작은 회색 소제목.
static func caption(text: String) -> Label:
	var l := label(text, 8, HORIZONTAL_ALIGNMENT_LEFT)
	l.add_theme_color_override("font_color", MUTED)
	return l


## 벽+바닥 방. 스프라이트들을 가운데·바닥 정렬로 세운다.
static func stage(sprites: Array, height: int, separation: int = 10) -> MarginContainer:
	var st: MarginContainer = Stage.new()
	st.custom_minimum_size = Vector2(0, height)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", separation)
	for sp in sprites:
		sp.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(sp)
	st.add_child(row)
	return st


## 이름 + 색 막대 + 수치 한 줄.
static func stat_row(id: String, title: String, value: int, max_value: int = 100, font_color: Color = UiTheme.INK) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var name_l := label(title, 8, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.custom_minimum_size = Vector2(40, 0)
	name_l.add_theme_color_override("font_color", font_color)
	var bar := ProgressBar.new()
	bar.max_value = max_value
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.stat_color(id), UiTheme.INK, 0, 0, 0, 0))
	var val := label(str(value), 8, HORIZONTAL_ALIGNMENT_RIGHT)
	val.custom_minimum_size = Vector2(18, 0)
	val.add_theme_color_override("font_color", font_color)
	for c in [name_l, bar, val]:
		row.add_child(c)
	return row


## 바뀐 값 표시용 "+3" / "-2" 글자색.
static func delta_text(d: int) -> String:
	return "+%d" % d if d > 0 else str(d)


static func delta_color(d: int) -> Color:
	return UiTheme.GOOD if d > 0 else (UiTheme.BAD if d < 0 else MUTED)


static func warn_label() -> Label:
	var l := label("", 8)
	l.add_theme_color_override("font_color", WARN)
	return l


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c
