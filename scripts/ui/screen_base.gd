## 화면 공통 뼈대: 일지 종이 배경 + 여백 + 세로 박스(root_box).
extends Control

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const RoomView := preload("res://scripts/ui/room_view.gd")
const CatArt := preload("res://scripts/art/cat_art.gd")
const ButlerArt := preload("res://scripts/art/butler_art.gd")

var root_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.get_theme()
	var bg: Control = UiKit.PaperBg.new()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_box = VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 6)
	margin.add_child(root_box)


## 화면 제목 (가운데 잉크색 알약).
func add_header(text: String) -> Label:
	var l := UiKit.header_pill(text)
	root_box.add_child(l)
	return l


## 하단 [왼쪽(보조)] [오른쪽(주요)] 버튼 줄.
func add_bottom_buttons(left_text: String, left_cb: Callable, right_text: String, right_cb: Callable) -> Dictionary:
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 4)
	var left := UiKit.button(left_text)
	var right := UiKit.primary_button(right_text)
	for b in [left, right]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 28)
		bottom.add_child(b)
	left.pressed.connect(left_cb)
	right.pressed.connect(right_cb)
	root_box.add_child(bottom)
	return {"left": left, "right": right}


## "1일차 · 아침" 꼬리표 줄. 오른쪽 끝에 붙일 컨트롤(extra)을 넘길 수 있음.
func add_day_bar(phase_key: String, extra: Control = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	var day := int(GameState.save.get("progress", {}).get("day", 1))
	row.add_child(UiKit.tag(GameState.t("day.tag_fmt") % [day, GameState.t("phase." + phase_key)]))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	if extra != null:
		row.add_child(extra)
	root_box.add_child(row)
	return row


## { mental: 4, work: -3 } → "멘탈 +4 · 작업 진척 -3". 숨김 스탯(친밀도)은 빼고.
static func deltas_text(deltas: Dictionary) -> String:
	var hidden: Array = GameState.get_config("stats.hidden", [])
	var parts := []
	for k in deltas:
		if int(deltas[k]) != 0 and not hidden.has(k):
			parts.append("%s %s" % [GameState.t("stat." + str(k)), UiKit.delta_text(int(deltas[k]))])
	return " · ".join(parts)


## 집사 방 + 집사·고양이. 반환 {holder, room, butler, cat, overlay}.
## overlay 는 방 위에 자유 배치용 Control (말풍선·슬롯 등).
func add_room(mode: String, min_height: int, scale: int = 2, expand := true) -> Dictionary:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, min_height)
	if expand:
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var room: Control = RoomView.new()
	room.mode = mode
	holder.add_child(room)
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var feet := MarginContainer.new()
	holder.add_child(feet)
	feet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	feet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feet.add_child(row)
	var s := GameState.save
	var butler := UiKit.image_rect(ButlerArt.render(s.get("butler", {}), GameState.butler_options, GameState.butler_looks()), scale)
	var cat := UiKit.image_rect(CatArt.render(s.get("cat", {}), GameState.cat_options), scale)
	for c in [butler, cat]:
		c.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(c)
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.resized.connect(func() -> void:
		feet.add_theme_constant_override("margin_bottom", int(holder.size.y - room.floor_y() - 14)))
	root_box.add_child(holder)
	return {"holder": holder, "room": room, "butler": butler, "cat": cat, "overlay": overlay}
