## 밤 케어 (§9): 행동력만큼 집사에게 케어 행동. 하단 시트 2열 버튼.
extends "res://scripts/ui/screen_base.gd"

const QuestUi := preload("res://scripts/ui/quest_ui.gd")

const ItemArt := preload("res://scripts/art/item_art.gd")
const Text := preload("res://scripts/core/text.gd")

var run: RefCounted
var last_result: Dictionary = {}
var slept := false

var _stats_box: GridContainer
var _bubble: Label
var _ap: Label
var _buttons := {}
var _gift_row: HFlowContainer
var _sleep: Button


func _ready() -> void:
	super._ready()
	run = GameState.day_run
	if run == null:
		GameState.goto("home")
		return
	_night_bg()
	add_day_bar("night")

	var sp := PanelContainer.new()
	sp.theme_type_variation = "NightPanel"
	_stats_box = GridContainer.new()
	_stats_box.columns = 2
	_stats_box.add_theme_constant_override("h_separation", 10)
	_stats_box.add_theme_constant_override("v_separation", 3)
	sp.add_child(_stats_box)
	root_box.add_child(sp)

	var room := add_room("night", 220, 3)
	var bub := PanelContainer.new()
	bub.theme_type_variation = "DialogPanel"
	bub.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bub.offset_left = 8
	bub.offset_right = -8
	bub.offset_top = 8
	bub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble = UiKit.para("", 10)
	bub.add_child(_bubble)
	room.overlay.add_child(bub)

	var sheet := PanelContainer.new()
	sheet.theme_type_variation = "NightPanel"
	var sb := VBoxContainer.new()
	sb.add_theme_constant_override("separation", 5)
	sheet.add_child(sb)
	_ap = UiKit.label("", 10, HORIZONTAL_ALIGNMENT_LEFT)
	_ap.add_theme_color_override("font_color", UiTheme.NIGHT_TEXT)
	sb.add_child(_ap)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	for a in GameState.day_data["actions"]:
		var id := str(a["id"])
		var b := UiKit.button(str(a["name"]), 10)
		b.theme_type_variation = "NightButton"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 24)
		b.pressed.connect(func() -> void: _on_action(id))
		if a.get("judge") != "item":
			Sound.mute_button(b)
		grid.add_child(b)
		_buttons[id] = b
	sb.add_child(grid)
	_gift_row = HFlowContainer.new()
	_gift_row.add_theme_constant_override("h_separation", 4)
	_gift_row.visible = false
	sb.add_child(_gift_row)
	root_box.add_child(sheet)

	_sleep = UiKit.primary_button(GameState.t("night.sleep"), 12)
	_sleep.custom_minimum_size = Vector2(0, 30)
	_sleep.pressed.connect(_on_sleep)
	Sound.mute_button(_sleep)
	root_box.add_child(_sleep)

	_bubble.text = GameState.fill(GameState.t("night.intro"))
	_refresh()


func _refresh() -> void:
	for c in _stats_box.get_children():
		c.queue_free()
	for id in GameState.get_config("stats.order", []):
		var r := UiKit.stat_row(str(id), GameState.t("stat." + str(id)), int(run.stats.get(id, 0)), 100, UiTheme.NIGHT_TEXT)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stats_box.add_child(r)
	var dots := ""
	for i in run.night_ap_max():
		dots += "●" if i < run.ap_left() else "○"
	_ap.text = GameState.t("night.ap_fmt") % dots
	for id in _buttons:
		_buttons[id].disabled = slept or not run.action_available(id)


func _on_action(id: String) -> void:
	if run.action_def(id).get("judge") == "item":
		_show_gift_picker()
		return
	do_action(id)


func _show_gift_picker() -> void:
	for c in _gift_row.get_children():
		c.queue_free()
	var cap := UiKit.label(GameState.t("night.pick_gift"), 8)
	cap.add_theme_color_override("font_color", UiTheme.NIGHT_TEXT)
	_gift_row.add_child(cap)
	for item in run.gift_items():
		var b := UiKit.button(str(run.item_def(item).get("name", item)), 10)
		b.icon = ImageTexture.create_from_image(ItemArt.render(item))
		b.pressed.connect(func() -> void: do_action("gift", item))
		Sound.mute_button(b)
		_gift_row.add_child(b)
	_gift_row.visible = true


# ---- 조작 (E2E 테스트에서도 호출) ----

func do_action(id: String, item_id: String = "") -> Dictionary:
	var r: Dictionary = run.do_action(id, item_id)
	if r.is_empty():
		return r
	last_result = r
	Sound.play_action(id)
	_gift_row.visible = false
	var line := ""
	if r.get("item", "") != "":
		var def: Dictionary = run.item_def(r["item"])
		line = Text.pick(def.get("lines", {}).get("success", []), run.rng)
		line = GameState.fill(line, {"item": def.get("name", "")})
	else:
		line = GameState.fill(Text.reaction(GameState.day_data["reactions"], id, r["success"], r["band"], run.rng))
	var d := deltas_text(r["deltas"])
	var nd := deltas_text(r.get("next_day", {}))
	if nd != "":
		d = (d + " · " if d != "" else "") + "%s %s" % [GameState.t("phase.morning"), nd]
	_bubble.text = line + ("\n(%s)" % d if d != "" else "")
	for q in run.pop_quest_news():
		Sound.play("quest")
		_bubble.text += "\n" + QuestUi.news_line(q, deltas_text)
	_refresh()
	return r


func _on_sleep() -> void:
	if slept:
		GameState.goto("settlement")
		return
	sleep()


## 잠들기 (남은 행동력은 버림). 자동 우다다 등 밤 끝 이벤트.
func sleep() -> Dictionary:
	if slept:
		return run.night_extra
	slept = true
	var e: Dictionary = run.end_night()
	Sound.play("step" if e.get("autoZoomies", false) else "sleep")
	if e.get("autoZoomies", false):
		var lines: Array = GameState.day_data["reactions"].get("autoZoomies", [])
		_bubble.text = GameState.fill(Text.pick(lines, run.rng)) + "\n(%s)" % deltas_text(e.get("deltas", {}))
	_sleep.text = GameState.t("night.to_result")
	_refresh()
	return e


## 밤 배경색: 종이 대신 남색.
func _night_bg() -> void:
	var bg := ColorRect.new()
	bg.color = UiTheme.NIGHT.darkened(0.25)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	move_child(bg, 1)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
