## 홈: 우리 집 방 + 이름 + 스탯. 여기서 하루를 시작함 (§3-3).
## 방이 화면 대부분을 차지함. 말풍선은 집사용·고양이용이 따로 있고 서로 반대쪽에 붙음.
## 고양이·집사를 누르면 반응, 가구를 누르면 고양이가 그리로 감 (대사·동작은 data/home.json furniture).
extends "res://scripts/ui/screen_base.gd"

const SettingsScreen := preload("res://scripts/ui/settings.gd")
const Shop := preload("res://scripts/core/shop.gd")
const Text := preload("res://scripts/core/text.gd")
const Options := preload("res://scripts/core/options.gd")
const CatTitle := preload("res://scripts/core/cat_title.gd")
const ButlerAppearance := preload("res://scripts/core/butler_appearance.gd")

var _room: Dictionary
var _bubbles := {}  ## "butler"|"cat" → Speech
var _cat_home := Vector2.ZERO  ## 고양이가 평소 있는 자리 (overlay 좌표)
var _cat_free := false  ## 줄(HBox)에서 빼내서 마음대로 움직일 수 있는지
var _cat_tw: Tween
var _last_tap_ms := 0
var acting := ""  ## 지금 상호작용 중인 가구 칸
var _heart: Label
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super._ready()
	var s := GameState.save
	if s.is_empty():
		GameState.goto("title")
		return
	_rng.randomize()
	var progress: Dictionary = s["progress"]
	var cat: Dictionary = s["cat"]
	var butler: Dictionary = s["butler"]

	# 맨 위: 날짜 · 코인 · 타이틀
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	var last: int = int(GameState.day_data.get("story", {}).get("lastDay", 14))
	top.add_child(UiKit.tag(GameState.t("home.daily_tag_fmt") % maxi(1, int(progress["day"]) - last) if GameState.chapter_done() else GameState.t("home.day_fmt") % [progress["chapter"], progress["day"]], 12))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	top.add_child(UiKit.tag(GameState.t("home.coins_fmt") % int(s.get("coins", 0)), 12))
	var set_b := UiKit.button(GameState.t("home.settings"), 10)
	set_b.pressed.connect(func() -> void:
		SettingsScreen.back_to = "home"
		GameState.goto("settings"))
	top.add_child(set_b)
	var back := UiKit.button(GameState.t("home.to_title"), 10)
	back.pressed.connect(func() -> void: GameState.goto("title"))
	top.add_child(back)
	root_box.add_child(top)

	# 방 (이름 간판 + 말풍선)
	_room = add_room(_mode(), 300, 3)
	var ov: Control = _room["overlay"]
	var plate := UiKit.header_pill(GameState.t("home.house_fmt") % cat["name"])
	ov.add_child(plate)
	plate.position = Vector2(8, 8)
	for who in ["butler", "cat"]:
		var b := Speech.new()
		b.setup(ButlerAppearance.display_name(butler, GameState.butler_options) if who == "butler" else str(cat["name"]),
			Color("#fffdf6") if who == "butler" else Color("#ffe9a8"))
		b.visible = false
		b.z_index = 2
		ov.add_child(b)
		_bubbles[who] = b
	_heart = UiKit.label("♥", 24)
	_heart.add_theme_color_override("font_color", Color("#ff7a9a"))
	_heart.modulate.a = 0.0
	ov.add_child(_heart)
	var tap := UiKit.caption(GameState.t("home.tap_hint"))
	ov.add_child(tap)
	for c in [_room["cat"], _room["butler"]]:
		c.mouse_filter = Control.MOUSE_FILTER_STOP
	_room["cat"].gui_input.connect(func(e: InputEvent) -> void:
		if _is_tap(e) and _tap_ok():
			tap_cat())
	_room["butler"].gui_input.connect(func(e: InputEvent) -> void:
		if _is_tap(e) and _tap_ok():
			tap_butler())
	_room["holder"].gui_input.connect(func(e: InputEvent) -> void:
		if _is_tap(e) and _tap_ok():
			tap_furniture(_room["room"].slot_at(e.position)))
	_room["holder"].resized.connect(func() -> void:
		tap.position = Vector2(8, _room["holder"].size.y - 22)
		_layout_bubbles.call_deferred())
	say("butler", _butler_line())
	_breathe(_room["cat"], 1.6)
	_breathe(_room["butler"], 2.2)
	sync_perch.call_deferred(_room)

	# 이름 + 스탯 (한 카드)
	var info := UiKit.card_box(3)
	var title := CatTitle.find_by_id(GameState.cat_titles, str(cat.get("title", "")))
	var personality := Options.find(GameState.personalities, cat.get("personality"))
	var job: Dictionary = GameState.jobs.get(butler.get("job", ""), {})
	var cat_line := UiKit.label("%s · %s · %s" % [cat["name"], title.get("name", ""), personality.get("name", "")], 12, HORIZONTAL_ALIGNMENT_LEFT)
	cat_line.add_theme_color_override("font_color", UiKit.ACCENT)
	info.box.add_child(cat_line)
	info.box.add_child(UiKit.label("%s · %s" % [ButlerAppearance.display_name(butler, GameState.butler_options), job.get("name", "")], 10, HORIZONTAL_ALIGNMENT_LEFT))
	var stats: Dictionary = s["stats"]
	for id in GameState.get_config("stats.order", []):
		info.box.add_child(UiKit.stat_row(str(id), GameState.t("stat." + str(id)), int(stats.get(id, 0))))
	root_box.add_child(info.root)

	# 버튼: 상점 · 수첩 · 꾸미기 / 하루 시작
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 4)
	var shop := _small_button(GameState.t("home.shop"), func() -> void: GameState.goto("shop"))
	shop.visible = Shop.is_open(s, GameState.day_data.get("shop", {}))
	btns.add_child(shop)
	btns.add_child(_small_button(GameState.t("home.notebook"), func() -> void: GameState.goto("notebook")))
	btns.add_child(_small_button(GameState.t("home.decorate"), func() -> void: GameState.goto("decorate")))
	root_box.add_child(btns)
	if GameState.chapter_done():
		# 일상 모드: 엔딩 다시 보기 + 오늘 남은 하루
		btns.add_child(_small_button(GameState.t("home.see_ending"), func() -> void: GameState.goto("ending")))
		var left := UiKit.caption(GameState.t("home.daily_left_fmt") % [GameState.plays_left_today(), int(GameState.get_config("daily.playsPerDay", 3))])
		root_box.add_child(left)
	var start := UiKit.primary_button(GameState.t("home.start_big"), 14)
	start.custom_minimum_size = Vector2(0, 40)
	start.pressed.connect(start_day)
	root_box.add_child(start)


func _mode() -> String:
	return "day"


func _small_button(text: String, cb: Callable) -> Button:
	var b := UiKit.button(text, 12)
	b.custom_minimum_size = Vector2(0, 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	return b


func _is_tap(e: InputEvent) -> bool:
	return (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed)


func _lines() -> Dictionary:
	return GameState.day_data.get("home", {})


## 멘탈 구간별 집사 혼잣말.
func _butler_line() -> String:
	var bands: Dictionary = GameState.get_config("night.mentalBands", {})
	var m := int(GameState.save["stats"].get("mental", 50))
	var band := "low" if m <= int(bands.get("lowMax", 30)) else ("mid" if m <= int(bands.get("midMax", 60)) else "high")
	return Text.pick(_lines().get("butler", {}).get(band, [""]), _rng)


## who("butler"|"cat") 가 말함. keep 이면 상대 말풍선을 그대로 둠 (주고받는 대화).
func say(who: String, text: String, keep := false) -> void:
	var other := "cat" if who == "butler" else "butler"
	if not keep:
		_bubbles[other].visible = false
	var b: Speech = _bubbles[who]
	b.text.text = GameState.fill(text)
	b.visible = true
	_settle_bubbles()
	b.scale = Vector2(0.85, 0.85)
	create_tween().tween_property(b, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK)


## 글이 줄바꿈된 뒤에야 높이가 정해져서 두 프레임 더 맞춤.
func _settle_bubbles() -> void:
	_layout_bubbles()
	for i in 2:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		_layout_bubbles()


## 말풍선 자리: 왼쪽에 있는 쪽은 왼쪽 벽, 오른쪽에 있는 쪽은 오른쪽 벽에 붙임. 꼬리는 말하는 쪽 머리로.
func _layout_bubbles() -> void:
	if _bubbles.is_empty():
		return
	var ov: Control = _room["overlay"]
	var heads := {}
	for who in _bubbles:
		var c: Control = _room[who]
		heads[who] = c.global_position - ov.global_position + Vector2(c.size.x * 0.5, 0)
	for who in _bubbles:
		var b: Speech = _bubbles[who]
		var head: Vector2 = heads[who]
		var other: Vector2 = heads["cat" if who == "butler" else "butler"]
		var left: bool = head.x < other.x or (head.x == other.x and who == "butler")
		b.text.custom_minimum_size.x = floorf(ov.size.x * 0.5) - 26
		var sz := b.get_combined_minimum_size()
		b.size = sz
		var y := head.y - sz.y - 12
		var x := 6.0 if left else ov.size.x - sz.x - 6
		# 상대 몸(얼굴)을 가리면 상대 머리보다 위로
		var oc: Control = _room["cat" if who == "butler" else "butler"]
		if oc.modulate.a > 0.0 and Rect2(x, y, sz.x, sz.y).intersects(Rect2(other.x - oc.size.x * 0.5, other.y, oc.size.x, oc.size.y)):
			y = minf(y, other.y - sz.y - 12)
		if y < 36:
			# 캣타워 위처럼 머리 위 자리가 없으면 옆에
			y = clampf(head.y, 36, ov.size.y - sz.y - 6)
			x = head.x + 40 if left else head.x - 40 - sz.x
		b.position = Vector2(clampf(x, 6, ov.size.x - sz.x - 6), y).floor()
	# 높이가 겹치면 머리가 더 높은 쪽 말풍선을 위로 (자리가 없으면 낮은 쪽을 아래로)
	var up: Speech = _bubbles["cat"] if heads["cat"].y <= heads["butler"].y else _bubbles["butler"]
	var low: Speech = _bubbles["butler"] if up == _bubbles["cat"] else _bubbles["cat"]
	if up.visible and low.visible and Rect2(up.position, up.size).grow(3).intersects(Rect2(low.position, low.size)):
		up.position.y = maxf(36, low.position.y - up.size.y - 4)
		low.position.y = maxf(low.position.y, up.position.y + up.size.y + 4)
	for who in _bubbles:
		var b: Speech = _bubbles[who]
		b.tip = heads[who] + Vector2(0, -2) - b.position
		b.pivot_offset = Vector2(clampf(b.tip.x, 0, b.size.x), b.size.y)
		b.queue_redraw()


func tap_cat() -> void:
	var perch: bool = _room["room"].perch_pos().x >= 0
	var key := "perchTap" if perch and _rng.randf() < 0.5 else "catTap"
	say("cat", Text.pick(_lines().get(key, ["냥"]), _rng))
	_hop(_room["cat"])
	Sound.play("meow")
	var c: Control = _room["cat"]
	var ov: Control = _room["overlay"]
	_heart.position = c.global_position - ov.global_position + Vector2(c.size.x * 0.5 - 8, -6)
	_heart.modulate.a = 1.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_heart, "position:y", _heart.position.y - 26, 0.7)
	tw.tween_property(_heart, "modulate:a", 0.0, 0.7).set_delay(0.2)


func tap_butler() -> void:
	say("butler", Text.pick(_lines().get("butlerTap", ["응?"]), _rng))
	_hop(_room["butler"])
	Sound.play("hop")


## 터치가 마우스·터치 두 번으로 들어와도 한 번만.
func _tap_ok() -> bool:
	if Time.get_ticks_msec() - _last_tap_ms < 200:
		return false
	_last_tap_ms = Time.get_ticks_msec()
	return true


## 가구를 누름: 고양이가 가서 반응하고, 잠시 뒤 제자리로. slot = 꾸미기 칸 id.
func tap_furniture(slot: String) -> void:
	if slot == "":
		return
	var all: Dictionary = _lines().get("furniture", {})
	var item := str(_room["room"].decor.get(slot, {}).get("id", ""))
	var def: Dictionary = all.get(item, all.get(slot, {}))
	if def.is_empty():
		return
	acting = slot
	_free_cat()
	var cat: Control = _room["cat"]
	var target := _cat_target(slot, str(def.get("at", "front")))
	if _cat_tw != null:
		_cat_tw.kill()
	cat.modulate.a = 1.0
	cat.rotation = 0.0
	for b in _bubbles.values():
		b.visible = false
	(cat as TextureRect).flip_h = target.x > cat.position.x
	Sound.play("hop")
	_cat_tw = create_tween()
	# 폴짝 뛰어서 이동
	var from := cat.position
	_cat_tw.tween_method(func(f: float) -> void:
		cat.position = from.lerp(target, f) - Vector2(0, sin(f * PI) * 34.0), 0.0, 1.0, 0.35)
	_cat_tw.tween_callback(func() -> void: _react(slot, def))
	_cat_tw.tween_interval(float(_lines().get("furnitureSec", 4.0)))
	_cat_tw.tween_callback(func() -> void:
		cat.modulate.a = 1.0
		for b in _bubbles.values():
			b.visible = false)
	_cat_tw.tween_method(func(f: float) -> void:
		cat.position = target.lerp(_cat_home, f) - Vector2(0, sin(f * PI) * 24.0), 0.0, 1.0, 0.35)
	_cat_tw.tween_callback(func() -> void:
		acting = ""
		(cat as TextureRect).flip_h = false)


func _react(slot: String, def: Dictionary) -> void:
	var talks: Array = def.get("talks", [])
	if not talks.is_empty():
		var talk: Array = talks[_rng.randi() % talks.size()]
		for i in talk.size():
			say(str(talk[i]["who"]), str(talk[i]["text"]), i > 0)
	var cat: Control = _room["cat"]
	_room["room"].wiggle(slot)
	match str(def.get("act", "")):
		"roll":
			Sound.play("purr")
			var tw := create_tween()
			for a in [0.5, -0.5, 0.35, 0.0]:
				tw.tween_property(cat, "rotation", a, 0.16)
		"hide":
			Sound.play("hide")
			cat.modulate.a = 0.0
		"glow":
			Sound.play("switch")
			_room["room"].glow(slot)
		"scratch":
			Sound.play("scratch")
			var tw := create_tween().set_loops(4)
			tw.tween_property(cat, "position:x", cat.position.x + 3, 0.06)
			tw.tween_property(cat, "position:x", cat.position.x, 0.06)
		_:
			_hop(cat)


## 고양이를 줄에서 빼내고 그 자리에 빈 칸을 둠 (집사가 안 밀리게).
func _free_cat() -> void:
	if _cat_free:
		return
	_cat_free = true
	var cat: Control = _room["cat"]
	var ov: Control = _room["overlay"]
	if cat.get_parent() != ov:
		var pos := cat.global_position - ov.global_position
		var row := cat.get_parent()
		var ghost := Control.new()
		ghost.custom_minimum_size = cat.custom_minimum_size
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cat.reparent(ov, false)
		row.add_child(ghost)
		cat.size = cat.custom_minimum_size
		cat.position = pos
		ov.move_child(cat, 0)
	_cat_home = cat.position


## 가구마다 고양이가 설 자리 (왼쪽 위 좌표). at: on(위에 올라감) | front(바닥, 앞) | perch(캣타워 꼭대기)
func _cat_target(slot: String, at: String) -> Vector2:
	var room: Control = _room["room"]
	var cat: Control = _room["cat"]
	var r: Rect2 = room.tap_rect(slot)
	var feet := Vector2(r.get_center().x, room.floor_y() + 24)
	match at:
		"on":
			var sr: Rect2 = room.slot_rect("pillow" if slot == "bed" else "desk")
			feet = Vector2(sr.get_center().x + 4, sr.end.y + 4)
		"perch":
			if room.perch_pos().x >= 0:
				feet = room.perch_pos() + Vector2(0, 4)
	var pos := feet - Vector2(cat.size.x * 0.5, cat.size.y)
	pos.x = clampf(pos.x, 2.0, room.size.x - cat.size.x - 2.0)
	return pos.floor()


## 숨 쉬듯 살짝 커졌다 작아짐 (발밑 기준).
func _breathe(c: Control, period: float) -> void:
	c.resized.connect(func() -> void: c.pivot_offset = Vector2(c.size.x * 0.5, c.size.y))
	var tw := c.create_tween().set_loops()
	tw.tween_property(c, "scale", Vector2(1.0, 1.04), period * 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale", Vector2.ONE, period * 0.5).set_trans(Tween.TRANS_SINE)


func _hop(c: Control) -> void:
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2(1.12, 0.9), 0.06)
	tw.tween_property(c, "scale", Vector2(0.94, 1.12), 0.08)
	tw.tween_property(c, "scale", Vector2.ONE, 0.1)


## 일상 모드에서 오늘 판을 다 썼으면 잠든 화면으로.
func start_day() -> void:
	if not GameState.can_play_today():
		GameState.goto("sleep")
		return
	GameState.start_day()
	GameState.goto("morning")


## 말풍선: 이름 + 말, 말하는 쪽으로 꼬리.
class Speech extends PanelContainer:
	var text: Label
	var tip := Vector2.ZERO  ## 꼬리 끝 (로컬 좌표)
	var _fill := Color.WHITE

	func setup(who: String, fill: Color) -> void:
		_fill = fill
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := UiTheme.box(fill, UiTheme.INK, 1, 2, 5, 7)
		sb.content_margin_bottom = 9
		add_theme_stylebox_override("panel", sb)
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 1)
		add_child(box)
		var n := UiKit.label(who, 10, HORIZONTAL_ALIGNMENT_LEFT)
		n.add_theme_color_override("font_color", UiKit.ACCENT)
		box.add_child(n)
		text = UiKit.para("", 12)
		box.add_child(text)

	func _draw() -> void:
		if tip.y > size.y:
			var x := clampf(tip.x, 12, size.x - 12)
			var end := Vector2(clampf(tip.x, x - 10, x + 10), minf(tip.y, size.y + 12))
			_tail(Vector2(x - 6, size.y - 2), Vector2(x + 6, size.y - 2), end)
		else:
			var right := tip.x > size.x * 0.5
			var x := size.x - 2 if right else 2.0
			var y := clampf(tip.y + 14, 12, size.y - 12)
			_tail(Vector2(x, y - 6), Vector2(x, y + 6), Vector2(x + (10 if right else -10), y))

	func _tail(a: Vector2, b: Vector2, end: Vector2) -> void:
		draw_colored_polygon(PackedVector2Array([a, b, end]), _fill)
		draw_line(a, end, UiTheme.INK, 1.0)
		draw_line(b, end, UiTheme.INK, 1.0)
