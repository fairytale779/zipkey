## 저녁 배치 (§8): 물어 온 아이템을 집 안 슬롯 3곳에 놓음 → 집사 귀가 → 발견·유도 판정.
## 끌어다 놓기, 또는 아이템을 눌러 고른 뒤 슬롯 누르기.
extends "res://scripts/ui/screen_base.gd"

const QuestUi := preload("res://scripts/ui/quest_ui.gd")

const ItemArt := preload("res://scripts/art/item_art.gd")
const Text := preload("res://scripts/core/text.gd")


## 슬롯 칸: 끌어다 놓기 받기 + 누르기.
class SlotDrop extends Panel:
	var slot_id := ""
	var on_drop: Callable
	var on_tap: Callable

	func _can_drop_data(_pos: Vector2, d: Variant) -> bool:
		return d is Dictionary and d.has("item")

	func _drop_data(_pos: Vector2, d: Variant) -> void:
		on_drop.call(slot_id, str(d["item"]))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			on_tap.call(slot_id)


## 쟁반의 아이템 버튼: 끌기 시작하면 아이템 id 를 넘김.
class ItemChip extends Button:
	var item_id := ""

	func _get_drag_data(_pos: Vector2) -> Variant:
		var p := TextureRect.new()
		p.texture = icon
		p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.scale = Vector2(2, 2)
		set_drag_preview(p)
		return {"item": item_id}


var run: RefCounted
var selected := ""
var results: Array = []
var _lines: Array = []
var _line_i := 0
var _quest_from := 0  ## 이 줄부터는 의뢰 완료 소식

var _room: Dictionary
var _slots := {}
var _tray: HFlowContainer
var _tray_empty: Label
var _go: Button
var _dialog: PanelContainer
var _dialog_text: Label


func _ready() -> void:
	super._ready()
	run = GameState.day_run
	if run == null:
		GameState.goto("home")
		return
	add_day_bar("evening")
	var hint := UiKit.para(GameState.t("evening.hint"), 8)
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	root_box.add_child(hint)

	_room = add_room("eve", 300, 3)
	_room.butler.visible = false
	_room.room.show_slots = true
	_room.holder.resized.connect(_layout_slots)
	for slot in GameState.day_data["slots"]:
		var sd := SlotDrop.new()
		sd.slot_id = str(slot["id"])
		sd.on_drop = place
		sd.on_tap = _tap_slot
		sd.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
		sd.add_child(box)
		var lbl := UiKit.label(GameState.t("evening.slot_fmt") % [slot["name"], roundi(float(slot["findChance"]) * 100)], 8)
		lbl.theme_type_variation = "TagLabel"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_room.overlay.add_child(sd)
		_room.overlay.add_child(lbl)
		_slots[sd.slot_id] = {"drop": sd, "icon": icon, "label": lbl}
	_room.overlay.mouse_filter = Control.MOUSE_FILTER_PASS

	var tray := UiKit.card_box(4)
	tray.box.add_child(UiKit.caption(GameState.t("evening.tray")))
	_tray = HFlowContainer.new()
	_tray.add_theme_constant_override("h_separation", 4)
	_tray.add_theme_constant_override("v_separation", 4)
	tray.box.add_child(_tray)
	_tray_empty = UiKit.label(GameState.t("evening.tray_empty"), 10, HORIZONTAL_ALIGNMENT_LEFT)
	_tray_empty.add_theme_color_override("font_color", UiKit.MUTED)
	tray.box.add_child(_tray_empty)
	root_box.add_child(tray.root)

	_dialog = PanelContainer.new()
	_dialog.theme_type_variation = "DialogPanel"
	_dialog.custom_minimum_size = Vector2(0, 64)
	_dialog.visible = false
	_dialog_text = UiKit.para("", 10)
	_dialog.add_child(_dialog_text)
	root_box.add_child(_dialog)

	_go = UiKit.primary_button(GameState.t("evening.go"), 12)
	_go.custom_minimum_size = Vector2(0, 30)
	_go.pressed.connect(_on_go)
	Sound.mute_button(_go)
	root_box.add_child(_go)
	_refresh()


func _layout_slots() -> void:
	for id in _slots:
		var r: Rect2 = _room.room.slot_rect(id)
		var s: Dictionary = _slots[id]
		s.drop.position = r.position
		s.drop.size = r.size
		s.label.position = r.position + Vector2(0, -14)
		s.label.reset_size()


func _refresh() -> void:
	for c in _tray.get_children():
		c.queue_free()
	for id in run.carried:
		var b := ItemChip.new()
		b.item_id = id
		b.text = str(run.item_def(id).get("name", id))
		b.icon = ImageTexture.create_from_image(ItemArt.render(id))
		b.toggle_mode = true
		b.theme_type_variation = "ToggleButton"
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = not run.placeable(id) or not results.is_empty()
		b.set_pressed_no_signal(id == selected)
		UiTheme.apply_text(b, 10)
		b.pressed.connect(func() -> void: _select(id))
		_tray.add_child(b)
	_tray_empty.visible = run.carried.is_empty()
	for id in _slots:
		var item: String = run.placed.get(id, "")
		var icon: TextureRect = _slots[id].icon
		if item == "":
			icon.texture = null
		else:
			var img := ItemArt.render(item)
			img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
			icon.texture = ImageTexture.create_from_image(img)


func _select(id: String) -> void:
	selected = "" if selected == id else id
	_refresh()


func _tap_slot(slot_id: String) -> void:
	if not results.is_empty():
		return
	if selected != "":
		place(slot_id, selected)
	elif run.placed.has(slot_id):
		run.unplace(slot_id)
		_refresh()


# ---- 조작 (E2E 테스트에서도 호출) ----

func place(slot_id: String, item_id: String) -> bool:
	if not results.is_empty():
		return false
	var ok: bool = run.place(slot_id, item_id)
	Sound.play("place" if ok else "bad")
	selected = ""
	_refresh()
	return ok


## 집사 귀가 → 판정 → 결과 대사.
func come_home() -> Array:
	if not results.is_empty():
		return results
	results = run.resolve_evening()
	Sound.play("door")
	_room.butler.visible = true
	_room.room.show_slots = false
	for id in _slots:
		_slots[id].label.visible = false
	_lines = _result_lines(results)
	_quest_from = _lines.size()
	for q in run.pop_quest_news():
		_lines.append(QuestUi.news_line(q, deltas_text))
	_line_i = 0
	_dialog.visible = true
	_go.text = GameState.t("morning.tap")
	_refresh()
	_show_line()
	return results


func _result_lines(res: Array) -> Array:
	if res.is_empty():
		return [GameState.fill(GameState.t("evening.nothing"))]
	var out := []
	for r in res:
		var slot := _slot_def(r["slot"])
		var def: Dictionary = run.item_def(r["item"])
		var vars := {"item": def.get("name", r["item"])}
		var line := ""
		if not r["found"]:
			line = str(slot.get("missLine", ""))
		elif r.get("repeat", false):
			line = GameState.t("evening.already")
		else:
			line = Text.pick(def.get("lines", {}).get("success" if r["success"] else "fail", []), run.rng)
		line = GameState.fill(line, vars)
		var d := deltas_text(r["deltas"])
		if d != "":
			line += "\n(%s)" % d
		out.append("[%s] %s" % [slot.get("name", ""), line])
	return out


func _show_line() -> void:
	_dialog_text.text = _lines[_line_i] if _line_i < _lines.size() else ""
	if _line_i >= _lines.size() - 1:
		_go.text = GameState.t("evening.to_night")


func _on_go() -> void:
	if results.is_empty() and _lines.is_empty():
		come_home()
		return
	if _line_i < _lines.size() - 1:
		_line_i += 1
		_show_line()
		Sound.play("quest" if _line_i >= _quest_from else ("good" if results[_line_i].get("success", false) else "page"))
		return
	to_night()


func to_night() -> void:
	if results.is_empty() and _lines.is_empty():
		come_home()
	Sound.play("confirm")
	GameState.goto("night")


func _slot_def(id: String) -> Dictionary:
	for s in GameState.day_data["slots"]:
		if s["id"] == id:
			return s
	return {}
