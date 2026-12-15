## 홈: 우리 집 방 + 이름 + 스탯. 여기서 하루를 시작함 (§3-3).
## 방이 화면 대부분을 차지하고, 집사가 말풍선으로 혼잣말. 고양이·집사를 누르면 반응.
extends "res://scripts/ui/screen_base.gd"

const Shop := preload("res://scripts/core/shop.gd")
const Text := preload("res://scripts/core/text.gd")
const Options := preload("res://scripts/core/options.gd")
const CatTitle := preload("res://scripts/core/cat_title.gd")
const ButlerAppearance := preload("res://scripts/core/butler_appearance.gd")

var _room: Dictionary
var _bubble: PanelContainer
var _bubble_text: Label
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
	_bubble = PanelContainer.new()
	_bubble.add_theme_stylebox_override("panel", UiTheme.box(Color("#fffdf6"), UiTheme.INK, 1, 2, 6, 8))
	_bubble_text = UiKit.para("", 12)
	_bubble_text.custom_minimum_size = Vector2(150, 0)
	_bubble.add_child(_bubble_text)
	ov.add_child(_bubble)
	_heart = UiKit.label("♥", 24)
	_heart.add_theme_color_override("font_color", Color("#ff7a9a"))
	_heart.modulate.a = 0.0
	ov.add_child(_heart)
	var tap := UiKit.caption(GameState.t("home.tap_hint"))
	ov.add_child(tap)
	for c in [_room["cat"], _room["butler"]]:
		c.mouse_filter = Control.MOUSE_FILTER_STOP
	_room["cat"].gui_input.connect(func(e: InputEvent) -> void:
		if _is_tap(e):
			tap_cat())
	_room["butler"].gui_input.connect(func(e: InputEvent) -> void:
		if _is_tap(e):
			tap_butler())
	_room["holder"].resized.connect(func() -> void:
		tap.position = Vector2(8, _room["holder"].size.y - 22)
		_layout_bubble())
	say(_butler_line())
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


func say(text: String) -> void:
	_bubble_text.text = GameState.fill(text)
	_bubble.reset_size()
	_layout_bubble()
	_bubble.scale = Vector2(0.85, 0.85)
	create_tween().tween_property(_bubble, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK)


## 말풍선은 집사 머리 위.
func _layout_bubble() -> void:
	if _bubble == null:
		return
	var b: Control = _room["butler"]
	var ov: Control = _room["overlay"]
	var head := b.global_position - ov.global_position + Vector2(b.size.x * 0.5, 0)
	var w := _bubble.get_combined_minimum_size()
	_bubble.size = w
	_bubble.pivot_offset = Vector2(w.x * 0.5, w.y)
	_bubble.position = Vector2(clampf(head.x - w.x * 0.5, 4, ov.size.x - w.x - 4), maxf(40, head.y - w.y - 6)).floor()


func tap_cat() -> void:
	var perch: bool = _room["room"].perch_pos().x >= 0
	var key := "perchTap" if perch and _rng.randf() < 0.5 else "catTap"
	say(Text.pick(_lines().get(key, ["냥"]), _rng))
	_hop(_room["cat"])
	var c: Control = _room["cat"]
	var ov: Control = _room["overlay"]
	_heart.position = c.global_position - ov.global_position + Vector2(c.size.x * 0.5 - 8, -6)
	_heart.modulate.a = 1.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_heart, "position:y", _heart.position.y - 26, 0.7)
	tw.tween_property(_heart, "modulate:a", 0.0, 0.7).set_delay(0.2)


func tap_butler() -> void:
	say(Text.pick(_lines().get("butlerTap", ["응?"]), _rng))
	_hop(_room["butler"])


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
