## 화면 공통 뼈대: 일지 종이 배경 + 여백 + 세로 박스(root_box).
extends Control

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const RoomView := preload("res://scripts/ui/room_view.gd")
const CatArt := preload("res://scripts/art/cat_art.gd")
const ButlerArt := preload("res://scripts/art/butler_art.gd")
const Decor := preload("res://scripts/core/decor.gd")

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
## scale: 집사 배율. 고양이는 한 단계 작게 (집사만 해 보이지 않게).
func add_room(mode: String, min_height: int, scale: int = 3, expand := true) -> Dictionary:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, min_height)
	if expand:
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var room: Control = RoomView.new()
	room.mode = mode
	room.decor = Decor.resolved(GameState.save, GameState.day_data.get("decor", {}))
	holder.add_child(room)
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shadows := FeetShadows.new()
	holder.add_child(shadows)
	shadows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	var butler := UiKit.image_rect(UiKit.outlined(ButlerArt.render(s.get("butler", {}), GameState.butler_options, GameState.butler_looks())), scale)
	var cat := UiKit.image_rect(UiKit.outlined(CatArt.render(s.get("cat", {}), GameState.cat_options)), maxi(1, scale - 1))
	for c in [butler, cat]:
		c.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(c)
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.resized.connect(func() -> void:
		feet.add_theme_constant_override("margin_bottom", int(holder.size.y - room.floor_y() - 14)))
	shadows.targets = [butler, cat]
	root_box.add_child(holder)
	return {"holder": holder, "room": room, "butler": butler, "cat": cat, "overlay": overlay}


## 캣타워가 놓여 있으면 고양이를 꼭대기에 앉힘 (홈·꾸미기 화면). room_parts = add_room 반환값.
func sync_perch(room_parts: Dictionary) -> void:
	var room: Control = room_parts["room"]
	var cat: TextureRect = room_parts["cat"]
	var row: Control = room_parts["butler"].get_parent()
	var perch: Vector2 = room.perch_pos()
	if perch.x < 0:
		if cat.get_parent() != row:
			cat.reparent(row, false)
		return
	if cat.get_parent() != room_parts["overlay"]:
		cat.reparent(room_parts["overlay"], false)
	cat.size = cat.custom_minimum_size
	var pos := (perch - Vector2(cat.size.x * 0.5, cat.size.y - 4)).floor()
	pos.x = clampf(pos.x, 2.0, room.size.x - cat.size.x - 2.0)
	cat.position = pos


## 캐릭터 발밑 그림자 (방 그림 위, 캐릭터 아래).
class FeetShadows extends Control:
	var targets: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for t in targets:
			var c: Control = t
			if not is_instance_valid(c) or not c.is_visible_in_tree():
				continue
			var r := Rect2(c.global_position - global_position, c.size)
			var cx := r.position.x + r.size.x * 0.5
			var pts := PackedVector2Array()
			for i in 20:
				var a := TAU * i / 20.0
				pts.append(Vector2(cx + cos(a) * r.size.x * 0.36, r.end.y - 5 + sin(a) * 5))
			draw_colored_polygon(pts, Color(0.18, 0.12, 0.1, 0.22))
