## 낮 탐색 (§6, 동네 터치 방식 — OPEN_QUESTIONS #28).
## 동네 지도에서 장소를 골라 이동(시간 소모) → 장소에서 뒤질 곳을 눌러 찾기.
## 시간은 계속 흐름. 큰 개가 나오면 "숨기!"를 제때 눌러야 물건을 안 뺏김.
## 14일차(daytime=delivery): USB를 물고 회사까지 제한 시간 안에 이동.
extends "res://scripts/ui/screen_base.gd"

const ItemArt := preload("res://scripts/art/item_art.gd")
const Spawns := preload("res://scripts/core/spawns.gd")
const Town := preload("res://scripts/core/town.gd")
const TownView := preload("res://scripts/explore/town_view.gd")
const GROUND := "@ground"  ## 바닥에 내려놓은 물건 자리 (spots 의 "장소.@ground")
const GROUND_X := [58.0, 110.0, 34.0, 84.0, 134.0, 12.0, 158.0]  ## 바닥 물건 놓는 순서 (논리 x)
const WeatherFx := preload("res://scripts/explore/weather_fx.gd")
const PlaceView := preload("res://scripts/explore/place_view.gd")
const Quests := preload("res://scripts/core/quests.gd")
const QuestUi := preload("res://scripts/ui/quest_ui.gd")

var run: RefCounted
var map: Dictionary
var time_left := 0.0
var time_max := 1.0
var finished := false
var mode := "explore"  ## "explore" | "delivery"
var rain := false
var weather := "sunny"
var _rested := false
var delivery_result := ""  ## "" | "success" | "fail"

var place_id := ""  ## 지금 있는 장소
var view := "place"  ## "town" | "place"
var busy := false  ## 이동·뒤지기 중
var closed: Array = []
var spots: Dictionary = {}  ## "장소.곳" → [{id, hidden, sniff}] (sniff: 킁킁 쓰기 전엔 못 주움)
var npc_id := ""  ## 이 장소에 나와 있는 NPC
var sniffed := false
var _sniff_t := 0.0
var _toast_t := 0.0
var _dog_t := -1.0  ## 개 반응 남은 시간 (음수 = 개 없음)
var _dialog_lines: Array = []
var _dialog_i := 0

var _town: Control
var _place: Control
var _cat: TextureRect
var _npc: TextureRect
var _fx: Control
var _marks: Control  ## 반짝이·바닥 물건 (의뢰 목록보다 위)
var _hud := {}


func _ready() -> void:
	super._ready()
	run = GameState.day_run
	if run == null:
		GameState.goto.call_deferred("home")
		return
	map = GameState.day_data["map"]
	mode = "delivery" if run.daytime() == "delivery" else "explore"
	weather = run.weather()
	rain = weather == "rain"
	closed = Town.closed_places(map, rain, mode == "delivery")
	time_left = run.explore_time()
	if mode == "delivery":
		var dcfg: Dictionary = GameState.day_data["minigames"]["delivery"]
		time_left = float(dcfg.get("timeSec", 60))
		run.carried = [str(dcfg.get("item", "usb"))]
	else:
		run.begin_explore()
	time_max = time_left
	_spawn_items()
	_build_ui()
	enter_place(str(map.get("start", "home")), false)
	if mode == "delivery":
		show_town()
		toast(GameState.t("explore.delivery_goal"), 2.5)
	elif weather in ["rain", "snow", "heat"]:
		toast(GameState.t("explore." + weather), 3.0)
	_update_hud()


# ---- 만들기 ----

func _spawn_items() -> void:
	if mode == "delivery":
		return
	var ids := Town.spot_ids(map)
	var bad := []
	for i in ids.size():
		if closed.has(str(ids[i]).get_slice(".", 0)):
			bad.append(i)
	# 의뢰 물건 먼저 (spot:any 는 열린 곳 중 아무 데나)
	var open_keys: Array = []
	for i in ids.size():
		var k: String = ids[i]
		var pl := k.get_slice(".", 0)
		if not bad.has(i) and pl != str(map.get("home", "home")) and Town.can_reach(_spot_of(k), 1):
			open_keys.append(k)
	for qs in Quests.spawns(run.quests):
		var key: String = qs["key"]
		if key == "any":
			var free := open_keys.filter(func(k: String) -> bool: return not spots.has(k))
			if free.is_empty():
				continue
			key = free[run.rng.randi() % free.size()]
		if closed.has(key.get_slice(".", 0)):
			continue
		if not spots.has(key):
			spots[key] = []
		spots[key].append({"id": str(qs["item"]), "hidden": bool(qs["sniff"]), "sniff": bool(qs["sniff"])})
		var idx := ids.find(key)
		if idx >= 0 and not bad.has(idx):
			bad.append(idx)
	var rules: Dictionary = GameState.day_data["spawns"]
	if rain:
		rules = rules.duplicate()
		rules["count"] = rules.get("rain", {}).get("count", rules.get("count", [6, 8]))
	# 이미 모은 보물은 또 안 나옴
	rules = rules.duplicate()
	rules["pool"] = rules.get("pool", []).filter(func(p: Dictionary) -> bool: return not (p.get("once", false) and run.treasures.has(str(p["item"]))))
	for s in Spawns.roll(rules, ids.size(), run.day, run.rng, ids, bad, run.flags):
		var key: String = ids[s["spawn"]]
		if not spots.has(key):
			spots[key] = []
		spots[key].append({"id": str(s["item"]), "hidden": bool(s["hidden"]), "sniff": false})


func _spot_of(key: String) -> Dictionary:
	for s in Town.place(map, key.get_slice(".", 0)).get("spots", []):
		if s["id"] == key.get_slice(".", 1):
			return s
	return {}


func _build_ui() -> void:
	# 윗줄: 시간 · 코인 · 입 슬롯
	var top := UiKit.card_box(2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	top.box.add_child(row)
	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_theme_constant_override("separation", 1)
	row.add_child(tcol)
	var tl := UiKit.label("", 8, HORIZONTAL_ALIGNMENT_LEFT)
	tcol.add_child(tl)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = time_max
	bar.custom_minimum_size = Vector2(0, 6)
	bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.YELLOW, UiTheme.INK, 0, 0, 0, 0))
	tcol.add_child(bar)
	var coins := UiKit.label("", 8)
	row.add_child(coins)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 2)
	row.add_child(slots)
	var slot_icons: Array = []
	for i in run.mouth_slots():
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(26, 26)
		box.mouse_filter = Control.MOUSE_FILTER_STOP
		var slot_i: int = i
		box.gui_input.connect(func(e: InputEvent) -> void:
			if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
				drop_item(slot_i))
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		box.add_child(icon)
		slots.add_child(box)
		slot_icons.append(icon)
	root_box.add_child(top.root)

	# 장소 이름 + 목표
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	var where := UiKit.tag("", 10)
	info.add_child(where)
	var goal := UiKit.button("", 10)
	goal.flat = true
	goal.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	goal.clip_text = true
	goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal.add_theme_color_override("font_color", UiKit.ACCENT)
	goal.pressed.connect(show_quest_list)
	info.add_child(goal)
	root_box.add_child(info)

	# 가운데: 지도 / 장소
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.custom_minimum_size = Vector2(340, 460)
	root_box.add_child(holder)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(center)
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(340, 460)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(stack)
	var cat_img := CatArt.render(GameState.save["cat"], GameState.cat_options)

	_town = TownView.new()
	_town.weather = weather if weather in ["rain", "snow", "heat"] else "sunny"
	_town.hidden_places = [] if mode == "delivery" else Town.closed_places(map, false, false)
	_town.closed = closed.filter(func(p: String) -> bool: return not _town.hidden_places.has(p))
	_town.setup(map, cat_img)
	_town.place_tapped.connect(go_to)
	stack.add_child(_town)

	_place = PlaceView.new()
	_place.custom_minimum_size = Vector2(340, 460)
	_place.size = Vector2(340, 460)
	_place.spot_tapped.connect(search)
	_place.npc_tapped.connect(talk_npc)
	_place.ground_tapped.connect(pick_ground)
	stack.add_child(_place)
	# 날씨 효과: 장소 그림 위, 고양이·NPC 아래
	_fx = WeatherFx.new()
	_fx.custom_minimum_size = Vector2(340, 460)
	_fx.size = Vector2(340, 460)
	_place.add_child(_fx)
	_fx.weather = weather
	_npc = UiKit.image_rect(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8), 2)
	_npc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_npc.visible = false
	_place.add_child(_npc)
	_cat = UiKit.image_rect(cat_img, 2)
	_cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cat.pivot_offset = Vector2(cat_img.get_width(), cat_img.get_height() * 2)
	_place.add_child(_cat)
	var tag := UiKit.label("", 10)
	tag.theme_type_variation = "HeaderLabel"
	tag.name = "Tag"
	tag.position = Vector2(0, -18)
	_npc.add_child(tag)

	var toast_l := UiKit.label("", 10)
	toast_l.theme_type_variation = "HeaderLabel"
	toast_l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_l.offset_top = 96
	toast_l.visible = false
	toast_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(toast_l)
	var qp := PanelContainer.new()
	qp.add_theme_stylebox_override("panel", UiTheme.box(Color(1, 0.99, 0.95, 0.9), UiTheme.INK, 1, 2, 4, 5))
	qp.position = Vector2(4, 4)
	qp.mouse_filter = Control.MOUSE_FILTER_STOP
	qp.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			show_quest_list())
	var qbox := VBoxContainer.new()
	qbox.add_theme_constant_override("separation", 1)
	qbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qp.add_child(qbox)
	stack.add_child(qp)
	_marks = PlaceView.Marks.new()
	_marks.pv = _place
	stack.add_child(_marks)
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 큰 개 팝업
	var dog := PanelContainer.new()
	dog.theme_type_variation = "DialogPanel"
	dog.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dog.grow_vertical = Control.GROW_DIRECTION_BOTH
	dog.visible = false
	var dbox := VBoxContainer.new()
	dbox.alignment = BoxContainer.ALIGNMENT_CENTER
	dbox.add_theme_constant_override("separation", 6)
	dog.add_child(dbox)
	var dimg := UiKit.image_rect(ItemArt.render_dog(), 4)
	dimg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dbox.add_child(dimg)
	dbox.add_child(UiKit.label(GameState.t("explore.dog_appear"), 12))
	var dbar := ProgressBar.new()
	dbar.show_percentage = false
	dbar.custom_minimum_size = Vector2(0, 6)
	dbar.max_value = float(map.get("dogReactSec", 1.1))
	dbar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.BAD, UiTheme.INK, 0, 0, 0, 0))
	dbox.add_child(dbar)
	var hide_b := UiKit.primary_button(GameState.t("explore.hide"), 12)
	hide_b.custom_minimum_size = Vector2(160, 40)
	hide_b.pressed.connect(hide_from_dog)
	Sound.mute_button(hide_b)
	dbox.add_child(hide_b)
	holder.add_child(dog)

	# 대화 상자
	var dlg := PanelContainer.new()
	dlg.theme_type_variation = "DialogPanel"
	dlg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dlg.offset_top = -92
	dlg.visible = false
	dlg.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			advance_dialog())
	var tbox := VBoxContainer.new()
	tbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg.add_child(tbox)
	var dwho := UiKit.tag("", 10)
	dwho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tbox.add_child(dwho)
	var dtext := UiKit.para("", 10)
	dtext.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tbox.add_child(dtext)
	var dhint := UiKit.label(GameState.t("morning.tap"), 8, HORIZONTAL_ALIGNMENT_RIGHT)
	dhint.add_theme_color_override("font_color", UiKit.MUTED)
	dhint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tbox.add_child(dhint)
	holder.add_child(dlg)

	var hint := UiKit.label("", 8)
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	root_box.add_child(hint)

	# 아랫줄 버튼
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	var map_b := UiKit.button(GameState.t("explore.map"), 12)
	map_b.custom_minimum_size = Vector2(0, 32)
	map_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_b.pressed.connect(toggle_map)
	btns.add_child(map_b)
	var sniff := UiKit.button("", 12)
	sniff.custom_minimum_size = Vector2(0, 32)
	sniff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sniff.pressed.connect(sniff_now)
	Sound.mute_button(sniff)
	sniff.visible = mode == "explore"
	btns.add_child(sniff)
	var home := UiKit.primary_button(GameState.t("explore.home"), 12)
	home.custom_minimum_size = Vector2(0, 32)
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.pressed.connect(finish)
	home.visible = mode == "explore"
	btns.add_child(home)
	var result := UiKit.primary_button(GameState.t("explore.to_settlement"), 12)
	result.custom_minimum_size = Vector2(0, 32)
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.visible = false
	result.pressed.connect(func() -> void: GameState.goto("settlement"))
	btns.add_child(result)
	root_box.add_child(btns)

	_hud = {"time": tl, "bar": bar, "coins": coins, "slots": slot_icons, "where": where, "goal": goal, "qpanel": qp, "qbox": qbox,
		"toast": toast_l, "dog": dog, "dog_bar": dbar, "dialog": dlg, "dwho": dwho, "dtext": dtext,
		"hint": hint, "map": map_b, "sniff": sniff, "home": home, "result": result}


# ---- 진행 ----

func _process(delta: float) -> void:
	if run == null or _hud.is_empty():
		return
	_tick_effects(delta)
	if finished or not _dialog_lines.is_empty():
		return
	if _dog_t >= 0.0:
		_dog_t -= delta
		_hud["dog_bar"].value = maxf(_dog_t, 0.0)
		if _dog_t < 0.0:
			_dog_caught()
		return
	time_left -= delta * sun_drain()
	if mode == "explore" and time_left > 0.0 and Quests.late_visit_due(run.quests, place_id, time_left):
		_arrive(false)
	if time_left <= 0.0:
		time_left = 0.0
		if mode == "delivery":
			end_delivery(false)
		else:
			toast(GameState.t("explore.timeup"))
			Sound.play("fail")
			finish()
		return
	_update_hud()


func _tick_effects(delta: float) -> void:
	if _sniff_t > 0.0:
		_sniff_t -= delta
		if _sniff_t <= 0.0:
			_refresh_glints()
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_hud["toast"].visible = false


func _update_hud() -> void:
	if _hud.is_empty():
		return
	_hud["time"].text = GameState.t("explore.time_fmt") % ceili(time_left)
	_hud["bar"].value = time_left
	_hud["coins"].text = GameState.t("explore.coins_fmt") % run.coins_earned
	var icons: Array = _hud["slots"]
	for i in icons.size():
		var tr: TextureRect = icons[i]
		tr.texture = ImageTexture.create_from_image(ItemArt.render(run.carried[i])) if i < run.carried.size() else null
	_hud["sniff"].text = GameState.t("explore.sniff_fmt") % run.sniff_left
	_hud["sniff"].disabled = run.sniff_left <= 0
	_hud["where"].text = str(Town.place(map, place_id).get("name", ""))
	_hud["map"].text = GameState.t("explore.back_place" if view == "town" else "explore.map")
	var goal := ""
	if mode == "delivery":
		goal = GameState.t("explore.delivery_goal")
	else:
		var act := Quests.active(run.quests)
		if act.is_empty():
			goal = GameState.t("explore.all_done") if not run.quests.is_empty() else ""
		else:
			goal = GameState.t("explore.quests_fmt") % act.size()
	_hud["goal"].text = goal
	_update_quest_panel()
	_hud["hint"].text = GameState.t("explore.hint_town" if view == "town" else "explore.hint_place")


func toast(text: String, sec := 1.4) -> void:
	if _hud.is_empty():
		return
	_hud["toast"].text = text
	_hud["toast"].visible = true
	_toast_t = sec


func _item_name(id: String) -> String:
	return str(run.item_def(id).get("name", id))


# ---- 지도·이동 ----

func show_town() -> void:
	view = "town"
	_town.current = place_id
	_town.visible = true
	_place.visible = false
	_marks.visible = false
	_hud["qpanel"].mouse_filter = Control.MOUSE_FILTER_STOP
	_town.refresh()
	_update_hud()


func show_place() -> void:
	view = "place"
	_town.visible = false
	_place.visible = true
	_marks.visible = true
	_hud["qpanel"].mouse_filter = Control.MOUSE_FILTER_IGNORE  # 밑에 있는 곳도 누를 수 있게
	_fx.weather = weather
	_update_hud()


func toggle_map() -> void:
	if busy or _dog_t >= 0.0 or finished:
		return
	if view == "town":
		show_place()
	else:
		show_town()


## 지도에서 장소를 고름 → 바로 도착. 길에 걸리는 시간만큼 남은 시간이 줄어듦.
func go_to(id: String) -> void:
	if busy or finished or _dog_t >= 0.0:
		return
	if id == place_id:
		show_place()
		return
	if closed.has(id):
		toast(GameState.t("explore.closed_rain") if rain else GameState.t("explore.closed"))
		return
	var r := Town.route(map, place_id, id, closed)
	if r.is_empty():
		toast(GameState.t("explore.closed"))
		return
	Sound.play("step")
	var prev := place_id
	var spent := 0.0
	for step in r["path"]:
		spent += run.travel_sec(Town.link_sec(map, prev, step)) * float(wrule("travelMul", 1.0))
		prev = step
	time_left = maxf(0.0, time_left - spent)
	_town.cat_icon.position = _town.cat_pos_for(_town.node_pos(id))
	toast(GameState.t("explore.travel_fmt") % [str(Town.place(map, id).get("name", id)), ceili(spent)], 1.0)
	enter_place(id)


## 장소 도착. dog_roll 이면 큰 개가 나올 수도.
func enter_place(id: String, dog_roll := true) -> void:
	place_id = id
	_town.current = id
	var p := Town.place(map, id)
	_place.haze = float(map.get("placeHaze", 0.0))
	_place.weather = weather
	_place.show_place(p, float(map.get("groundY", 180)))
	_fx.light = _place.has_weather_art()
	_cat.position = _place.stand_pos("") - Vector2(_cat.custom_minimum_size.x / 2.0, _cat.custom_minimum_size.y)
	_cat.flip_h = true
	_show_npc()
	_refresh_glints()
	show_place()
	_weather_arrive(p)
	if mode == "delivery" and id == "company":
		if run.carried.has(str(GameState.day_data["minigames"]["delivery"].get("item", "usb"))):
			end_delivery(true)
		else:
			toast(GameState.t("explore.no_usb"))
		return
	if npc_id != "":
		toast(GameState.t("explore.npc_here_fmt") % str(run.npc_def(npc_id).get("name", "")), 1.6)
	if dog_roll and run.rng.randf() < _dog_chance(p):
		dog_appears()
		return
	_arrive(true)


## 오늘 날씨 규칙 값 (map.weather.<날씨>.<key>).
func wrule(key: String, fallback: Variant) -> Variant:
	return map.get("weather", {}).get(weather, {}).get(key, fallback)


## 폭염: 그늘 아닌 곳에서는 시간이 더 빨리 줄어듦.
func sun_drain() -> float:
	if weather != "heat" or view == "town" or Town.place(map, place_id).get("shade", false):
		return 1.0
	return float(wrule("sunDrainMul", 1.0))


## 장소 도착 시 날씨 안내: 폭염 쉼터·땡볕, 눈 발자국.
func _weather_arrive(p: Dictionary) -> void:
	if mode != "explore":
		return
	if weather == "heat":
		if str(p["id"]) == str(wrule("restPlace", "")) and not _rested:
			_rested = true
			var sec := float(wrule("restSec", 0))
			time_left = minf(time_max, time_left + sec)
			toast(GameState.t("explore.rest_fmt") % int(sec), 2.0)
		elif not p.get("shade", false):
			toast(GameState.t("explore.sunny_place"), 1.6)
	_place.footprints = footprint_spots() if wrule("footprints", false) else []
	if not _place.footprints.is_empty():
		toast(GameState.t("explore.footprints"), 1.6)
	_place.queue_redraw()


## 눈: 이 장소에서 숨은(킁킁 필요) 물건이 있는 자리들.
func footprint_spots() -> Array:
	var out := []
	for s in Town.place(map, place_id).get("spots", []):
		for it in spots.get("%s.%s" % [place_id, s["id"]], []):
			if it.get("hidden", false) or it.get("sniff", false):
				out.append(str(s["id"]))
				break
	return out


## 큰 개 확률: 장소 기본값 → 비 오면 + → 배달 날 최소값 → 골목 안전 플래그면 0 → 몰래 통과 의뢰면 그 값.
func _dog_chance(p: Dictionary) -> float:
	var id := str(p["id"])
	var chance := float(p.get("dog", 0.0))
	if id != str(map.get("home", "home")) and chance > 0.0:
		chance += float(wrule("dogBonus", 0.0))
	if mode == "delivery" and id != str(map.get("home", "home")):
		chance = maxf(chance, float(map.get("deliveryDogChance", 0.4)))
	if p.has("safeFlag") and run.flags.get(str(p["safeFlag"]), false):
		chance = 0.0
	if mode == "explore":
		var forced := Quests.dog_chance_at(run.quests, id)
		if forced >= 0.0:
			chance = forced
	return chance


## 장소에 무사히(또는 들켜서) 도착 → 배달·방문·몰래 통과 의뢰 확인.
func _arrive(safe: bool) -> void:
	if mode != "explore":
		return
	run.arrive(place_id, safe, time_left)
	_show_news()
	_update_hud()


## 이 장소의 의뢰 NPC 를 세움 (없으면 숨김).
func _show_npc() -> void:
	var ids: Array = Quests.npcs_at(run.quests, place_id) if mode == "explore" else []
	npc_id = str(ids[0]) if not ids.is_empty() else ""
	_npc.visible = npc_id != ""
	_place.npc_rect = Rect2()
	if npc_id == "":
		return
	var def: Dictionary = run.npc_def(npc_id)
	var img := QuestUi.npc_image(def)
	var sc := 1.0 if def.get("small", false) else 2.0
	_npc.texture = ImageTexture.create_from_image(img)
	_npc.custom_minimum_size = Vector2(img.get_width(), img.get_height()) * sc
	_npc.size = _npc.custom_minimum_size
	_npc.flip_h = def.get("kind", "cat") == "cat"
	(_npc.get_node("Tag") as Label).text = str(def.get("name", ""))
	var p := Town.place(map, place_id)
	var np: Array = p.get("npc", [140, float(p.get("floorY", map.get("groundY", 180)))])
	var foot := Vector2(np[0], np[1])
	_npc.position = foot * 2.0 - Vector2(_npc.size.x / 2.0, _npc.size.y)
	_place.npc_rect = Rect2(_npc.position / 2.0, _npc.size / 2.0).grow(4)


# ---- 뒤지기 ----

func _spot_def(spot_id: String) -> Dictionary:
	for s in Town.place(map, place_id).get("spots", []):
		if s["id"] == spot_id:
			return s
	return {}


## 뒤질 곳 누르기: 걸어가서 잠깐 뒤적 → 나온 것 줍기.
func search(spot_id: String) -> String:
	if busy or finished or _dog_t >= 0.0 or not _dialog_lines.is_empty():
		return ""
	if spot_id == GROUND:
		return pick_ground(0)
	var s := _spot_def(spot_id)
	if s.is_empty():
		return ""
	if not Town.can_reach(s, run.jump_level()):
		toast(GameState.t("explore.too_high"))
		Sound.play("empty")
		return "high"
	busy = true
	Sound.play("rustle")
	var target: Vector2 = _place.stand_pos(spot_id) - Vector2(_cat.custom_minimum_size.x / 2.0, _cat.custom_minimum_size.y)
	_cat.flip_h = target.x > _cat.position.x
	_cat.position = target
	time_left = maxf(0.0, time_left - float(map.get("searchSec", 0.8)))
	var tw := create_tween()
	tw.tween_property(_cat, "rotation_degrees", 8.0, 0.06)
	tw.tween_property(_cat, "rotation_degrees", -8.0, 0.1)
	tw.tween_property(_cat, "rotation_degrees", 0.0, 0.06)
	await tw.finished
	busy = false
	if finished:
		return ""
	return _take(spot_id, s)


func _take(spot_id: String, s: Dictionary) -> String:
	var key := "%s.%s" % [place_id, spot_id]
	var list: Array = spots.get(key, [])
	if list.is_empty():
		_place.searched[spot_id] = true
		_place.queue_redraw()
		toast(GameState.t("explore.nothing_fmt") % s.get("name", ""))
		Sound.play("empty")
		return "empty"
	var idx := -1
	for i in list.size():
		if list[i].get("sniff", false):
			continue
		# 의뢰 물건이 있으면 그것부터
		if idx < 0 or (_wanted(list[i]["id"]) and not _wanted(list[idx]["id"])):
			idx = i
	if idx < 0:
		_place.searched[spot_id] = true
		_place.queue_redraw()
		toast(GameState.t("explore.smell_only"), 1.8)
		return "smell"
	var it: Dictionary = list[idx]
	var r: String = run.pick(it["id"], place_id)
	match r:
		"coin":
			toast(GameState.t("explore.coin"))
			Sound.play("coin")
		"carried":
			toast(GameState.t("explore.got_fmt") % _item_name(it["id"]))
			Sound.play("pickup")
		_:
			Sound.play("bad")
			toast(GameState.t("explore.full"), 2.2)
			return r
	list.remove_at(idx)
	_refresh_glints()
	_update_hud()
	_show_news()
	return r


## 진행 중인 의뢰에 필요한 물건인지.
func _wanted(id: String) -> bool:
	return Quests.active(run.quests).any(func(q: Dictionary) -> bool: return str(q["goal"].get("item", "")) == id)


func _refresh_glints() -> void:
	_place.ground = spots.get("%s.%s" % [place_id, GROUND], [])
	var g := {}
	var sniffing := _sniff_t > 0.0
	for s in Town.place(map, place_id).get("spots", []):
		for it in spots.get("%s.%s" % [place_id, s["id"]], []):
			if sniffing or not it["hidden"]:
				g[s["id"]] = true
	_place.glint = g
	_place.queue_redraw()
	var sp := {}
	if sniffing:
		for key in spots:
			if not spots[key].is_empty():
				sp[str(key).get_slice(".", 0)] = true
	_town.sparkle = sp
	_town.queue_redraw()


## 냄새 맡기: 숨은 물건까지 잠깐 반짝 (지도에도 표시).
func sniff_now() -> void:
	if not run.use_sniff():
		return
	Sound.play("sniff")
	_sniff_t = float(run.cfg("explore.sniffShowSec", 5))
	sniffed = true
	var found := false
	for k in spots:
		for it in spots[k]:
			if it.get("sniff", false):
				it["sniff"] = false
				it["hidden"] = false
				found = true
				_place.searched.erase(str(k).get_slice(".", 1))
	if found:
		toast(GameState.t("explore.sniff_found"), 2.0)
	_refresh_glints()
	toast(GameState.t("explore.sniffing"))
	_update_hud()


# ---- 큰 개 ----

func dog_appears() -> void:
	Sound.play("bark")
	_dog_t = float(map.get("dogReactSec", 1.1))
	_hud["dog"].visible = true
	_hud["dog_bar"].value = _dog_t


## "숨기!" 제때 누름.
func hide_from_dog() -> void:
	if _dog_t < 0.0:
		return
	_dog_t = -1.0
	_hud["dog"].visible = false
	toast(GameState.t("explore.dog_hidden"))
	Sound.play("hide")
	_arrive(true)


## 못 숨음 → 들키면 물건 하나 떨어뜨림 (이 장소 아무 곳에 떨어짐, 다시 주울 수 있음).
func _dog_caught() -> void:
	_dog_t = -1.0
	_hud["dog"].visible = false
	if not run.dog_detects():
		toast(GameState.t("explore.dog_missed"))
		_arrive(true)
		return
	Sound.play("bark")
	if run.carried.is_empty():
		toast(GameState.t("explore.dog_bark"))
		_arrive(false)
		return
	var r: Dictionary = run.drop_at(run.rng.randi() % run.carried.size())
	_put_here(r)
	_update_hud()
	toast(GameState.t("explore.dropped_fmt") % _item_name(r["id"]), 2.0)
	_arrive(false)


## 입 칸을 누르면 그 물건을 이 장소에 내려놓음 (다시 주울 수 있음).
var _last_drop_ms := -1000


func drop_item(i: int) -> bool:
	if busy or finished or mode == "delivery" or i >= run.carried.size():
		return false
	# 마우스·터치가 같이 들어와도 한 번만
	if Time.get_ticks_msec() - _last_drop_ms < 250:
		return false
	_last_drop_ms = Time.get_ticks_msec()
	var r: Dictionary = run.drop_at(i)
	if r.is_empty():
		return false
	_put_here(r)
	_update_hud()
	Sound.play("drop")
	if r["returned"]:
		toast(GameState.t("explore.returned_fmt") % _item_name(r["id"]), 2.0)
	else:
		toast(GameState.t("explore.put_down_fmt") % _item_name(r["id"]), 2.0)
	return true


## 내려놓은(개한테 뺏긴) 물건을 이 장소 바닥에 보이게 둠. 의뢰인에게 돌아간 물건은 안 둠.
## 뒤질 곳과 섞이지 않아서, 눌러서 원하는 것만 다시 주울 수 있음.
func _put_here(r: Dictionary) -> void:
	if r.get("returned", false):
		return
	var key := "%s.%s" % [place_id, GROUND]
	if not spots.has(key):
		spots[key] = []
	var list: Array = spots[key]
	var free := GROUND_X.filter(func(x: float) -> bool:
		if _place.npc_rect.has_area() and x > _place.npc_rect.position.x - 10 and x < _place.npc_rect.end.x + 10:
			return false
		return not list.any(func(it: Dictionary) -> bool: return float(it["x"]) == x))
	list.append({"id": r["id"], "hidden": false, "x": free[0] if not free.is_empty() else run.rng.randf_range(12.0, 158.0)})
	_refresh_glints()


## 바닥에 내려놓은 i번째 물건 다시 물기. 반환 search 와 같음.
func pick_ground(i: int) -> String:
	if busy or finished or _dog_t >= 0.0 or not _dialog_lines.is_empty():
		return ""
	if Time.get_ticks_msec() - _last_drop_ms < 250:  # 마우스·터치 겹침
		return ""
	var list: Array = spots.get("%s.%s" % [place_id, GROUND], [])
	if i < 0 or i >= list.size():
		return ""
	_last_drop_ms = Time.get_ticks_msec()
	var it: Dictionary = list[i]
	var r: String = run.pick(it["id"], place_id)
	if r == "full":
		toast(GameState.t("explore.full"), 2.2)
		return r
	list.remove_at(i)
	var x := float(it["x"]) * 2.0 - _cat.custom_minimum_size.x / 2.0
	_cat.flip_h = x > _cat.position.x
	_cat.position.x = x
	Sound.play("pickup")
	toast(GameState.t("explore.got_fmt") % _item_name(it["id"]))
	_refresh_glints()
	_update_hud()
	_show_news()
	return r


# ---- 의뢰 냥이 ----

## NPC 누르기: 의뢰 완료 / 물건 받기 / 의뢰 설명. 반환 "done" | "gave" | "talk" | ""
func talk_npc() -> String:
	if busy or not _dialog_lines.is_empty() or npc_id == "" or _dog_t >= 0.0:
		return ""
	var r: Dictionary = run.talk(npc_id)
	var lines: Array = r["lines"].duplicate()
	var news: Array = run.pop_quest_news()
	Sound.play("quest" if not news.is_empty() else ("meow" if run.npc_def(npc_id).get("kind", "cat") == "cat" else "page"))
	for q in news:
		lines.append({"who": "narrator", "text": QuestUi.news_line(q, deltas_text)})
	if r["full"]:
		toast(GameState.t("explore.full"), 2.2)
	show_dialog(lines)
	_update_hud()
	if not r["completed"].is_empty():
		return "done"
	return "gave" if not r["gave"].is_empty() else "talk"


## 방금 끝난 의뢰를 알림 + 완료 대사.
func _show_news() -> void:
	var news: Array = run.pop_quest_news()
	if news.is_empty():
		return
	Sound.play("quest")
	var lines: Array = []
	for q in news:
		lines.append_array(q.get("lines", {}).get("done", []))
		lines.append({"who": "narrator", "text": QuestUi.news_line(q, deltas_text)})
	toast(GameState.t("quest.done_fmt") % GameState.fill(str(news[0].get("title", ""))), 2.0)
	if _dialog_lines.is_empty():
		show_dialog(lines)
	else:
		_dialog_lines.append_array(lines)


## 위 목표 줄 누르기: 오늘 의뢰 전부 보기.
## 장소 그림 위 의뢰 목록: 의뢰마다 한 줄 + 갈 곳. 지도에는 ★(메인)·!(나머지) 표시.
func _update_quest_panel() -> void:
	var box: VBoxContainer = _hud["qbox"]
	for c in box.get_children():
		c.queue_free()
	var marks := {}
	var act: Array = Quests.active(run.quests) if mode == "explore" else []
	for q in act:
		var main: bool = q.get("type", "") == "main"
		var where: Array = quest_places(q)
		for pl in where:
			if main or not marks.has(pl):
				marks[pl] = "main" if main else "sub"
		var names: Array = where.map(func(pl: String) -> String: return str(Town.place(map, pl).get("name", pl)))
		var hint := ""
		if not names.is_empty():
			hint = GameState.t("explore.quest_where_fmt") % ", ".join(names.slice(0, 2))
		elif str(q["goal"]["kind"]) in ["care", "stay", "choice"] or str(q["goal"].get("deliverTo", "")).begins_with("slot:"):
			hint = GameState.t("explore.quest_later")
		var l := UiKit.label(QuestUi.short_line(q) + hint, 10, HORIZONTAL_ALIGNMENT_LEFT)
		l.add_theme_color_override("font_color", UiKit.ACCENT if main else UiTheme.INK)
		l.custom_minimum_size = Vector2(0, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	_hud["qpanel"].visible = not act.is_empty()
	# 지도에서는 위쪽 핀(옥상)을 가리지 않게 가운데로
	_hud["qpanel"].position = Vector2(4, 56 if view == "town" else 4)
	_hud["qpanel"].reset_size()
	_town.quest_marks = marks
	_town.queue_redraw()


## 이 의뢰로 가야 할 장소들 (모으기: 물건 있는 곳 → 다 모으면 배달할 곳).
func quest_places(q: Dictionary) -> Array:
	var g: Dictionary = q["goal"]
	var kind := str(g["kind"])
	var item := str(g.get("item", ""))
	var dest := str(g.get("deliverTo", ""))
	var out: Array = []
	var have: bool = item != "" and run.carried.count(item) >= Quests.need(q)
	if kind in ["fetch", "find", "deliver"] and not have:
		if g.has("giveFrom") and not q["state"]["given"]:
			out.append(_npc_place(str(g["giveFrom"])))
		else:
			for k in spots:
				for it in spots[k]:
					if it["id"] == item and not out.has(k.get_slice(".", 0)):
						out.append(k.get_slice(".", 0))
	elif have or kind in ["talk", "lure", "visit", "sneak"]:
		if dest.begins_with("place:"):
			out.append(dest.trim_prefix("place:"))
		elif dest.begins_with("npc:"):
			out.append(_npc_place(dest.trim_prefix("npc:")))
		elif dest.begins_with("slot:"):
			out.append(str(map.get("home", "home")))
		elif kind in ["talk", "lure"]:
			out.append(_npc_place(str(g.get("npc", ""))))
		elif kind in ["visit", "sneak"]:
			out.append(str(g.get("place", "")))
	return out.filter(func(pl: String) -> bool: return pl != "")


func _npc_place(npc: String) -> String:
	for q in Quests.active(run.quests):
		for n in q.get("npcs", []):
			if n["id"] == npc:
				return str(n["place"])
	return ""


func show_quest_list() -> void:
	if not _dialog_lines.is_empty() or mode != "explore":
		return
	var lines: Array = []
	for q in run.quests:
		var mark := QuestUi.status_mark(q)
		lines.append({"who": "narrator", "text": "[%s] %s%s %s\n%s" % [QuestUi.type_name(q), GameState.fill(str(q["title"])), QuestUi.progress_text(q), mark, GameState.fill(str(q.get("desc", "")))]})
	if not lines.is_empty():
		show_dialog(lines)


func show_dialog(lines: Array) -> void:
	_dialog_lines = lines.duplicate()
	_dialog_i = 0
	_render_dialog()


func advance_dialog() -> void:
	_dialog_i += 1
	Sound.play("page")
	_render_dialog()


func _render_dialog() -> void:
	if _dialog_i >= _dialog_lines.size():
		_dialog_lines = []
		_hud["dialog"].visible = false
		return
	var l: Dictionary = _dialog_lines[_dialog_i]
	var who := str(l.get("who", "narrator"))
	_hud["dialog"].visible = true
	_hud["dwho"].visible = who != "narrator"
	_hud["dwho"].text = str(run.npc_def(str(l.get("npc", ""))).get("name", "")) if who == "npc" else str(GameState.text_vars().get(who, ""))
	_hud["dtext"].text = GameState.fill(str(l.get("text", "")))


func _unhandled_input(e: InputEvent) -> void:
	if not _dialog_lines.is_empty() and (e.is_action_pressed("ui_accept") or e.is_action_pressed("jump")):
		advance_dialog()
		get_viewport().set_input_as_handled()


# ---- 끝 ----

## USB 배달 끝 (14일차). 결과 적용 후 결산 버튼.
func end_delivery(success: bool) -> void:
	if finished:
		return
	finished = true
	delivery_result = "success" if success else "fail"
	Sound.play("fanfare" if success else "fail")
	var r: Dictionary = run.apply_delivery(success, GameState.day_data["minigames"]["delivery"])
	_update_hud()
	toast(GameState.t("explore.delivered" if success else "explore.delivery_fail"), 999.0)
	_dialog_lines = [{"who": "narrator", "text": r["line"]}]
	_dialog_i = 0
	_render_dialog()
	_hud["map"].visible = false
	_hud["result"].visible = true


## 귀가 → 저녁 배치.
func finish() -> void:
	if finished:
		return
	finished = true
	GameState.goto("evening")


# ---- E2E 용 ----

## 맵에 있는 아이템 목록.
func item_ids() -> Array:
	var out := []
	for k in spots:
		for it in spots[k]:
			out.append(it["id"])
	return out


## 아이템이 있는 곳 ("장소.곳"). 없으면 "".
func where_is(id: String) -> String:
	for k in spots:
		for it in spots[k]:
			if it["id"] == id:
				return k
	return ""


## 아이템 줍기를 바로 실행. 맵에 있으면 그 자리에서, 없으면 run 에 바로 넣음.
func debug_pick(id: String) -> String:
	var k := where_is(id)
	if k == "":
		return run.pick(id)
	var prev := place_id
	place_id = k.get_slice(".", 0)
	var r := _take(k.get_slice(".", 1), {"name": ""})
	place_id = prev
	return r
