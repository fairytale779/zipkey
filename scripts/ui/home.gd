## 홈: 우리 집 방 + 이름 + 스탯. 여기서 하루를 시작함 (§3-3).
extends "res://scripts/ui/screen_base.gd"

const Shop := preload("res://scripts/core/shop.gd")

const Options := preload("res://scripts/core/options.gd")
const CatTitle := preload("res://scripts/core/cat_title.gd")
const ButlerAppearance := preload("res://scripts/core/butler_appearance.gd")


func _ready() -> void:
	super._ready()
	var s := GameState.save
	if s.is_empty():
		GameState.goto("title")
		return
	var progress: Dictionary = s["progress"]
	var cat: Dictionary = s["cat"]
	var butler: Dictionary = s["butler"]

	var top := HBoxContainer.new()
	top.add_child(UiKit.tag(GameState.t("home.chapter_done") if GameState.chapter_done() else GameState.t("home.day_fmt") % [progress["chapter"], progress["day"]]))
	var coins := UiKit.label(GameState.t("home.coins_fmt") % int(s.get("coins", 0)), 10, HORIZONTAL_ALIGNMENT_RIGHT)
	coins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(coins)
	root_box.add_child(top)

	add_room("day", 230, 3)

	var who := UiKit.card_box(2)
	var title := CatTitle.find_by_id(GameState.cat_titles, str(cat.get("title", "")))
	var personality := Options.find(GameState.personalities, cat.get("personality"))
	var cat_line := UiKit.label("%s · %s · %s" % [cat["name"], title.get("name", ""), personality.get("name", "")], 10, HORIZONTAL_ALIGNMENT_LEFT)
	cat_line.add_theme_color_override("font_color", UiKit.ACCENT)
	who.box.add_child(cat_line)
	var job: Dictionary = GameState.jobs.get(butler.get("job", ""), {})
	who.box.add_child(UiKit.label("%s · %s" % [ButlerAppearance.display_name(butler, GameState.butler_options), job.get("name", "")], 10, HORIZONTAL_ALIGNMENT_LEFT))
	root_box.add_child(who.root)

	var st := UiKit.card_box(4)
	var stats: Dictionary = s["stats"]
	for id in GameState.get_config("stats.order", []):
		st.box.add_child(UiKit.stat_row(str(id), GameState.t("stat." + str(id)), int(stats.get(id, 0))))
	root_box.add_child(st.root)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	var shop := UiKit.button(GameState.t("home.shop"), 12)
	shop.custom_minimum_size = Vector2(90, 32)
	shop.pressed.connect(func() -> void: GameState.goto("shop"))
	shop.visible = Shop.is_open(s, GameState.day_data.get("shop", {}))
	btns.add_child(shop)
	var book := UiKit.button(GameState.t("home.notebook"), 12)
	book.custom_minimum_size = Vector2(70, 32)
	book.pressed.connect(func() -> void: GameState.goto("notebook"))
	btns.add_child(book)
	if GameState.chapter_done():
		var ending: Dictionary = {}
		for e in GameState.day_data.get("endings", {}).get("endings", []):
			if e["id"] == s["flags"]["ch1_ending"]:
				ending = e
		var see := UiKit.primary_button(GameState.t("home.ending_fmt") % ending.get("name", ""), 12)
		see.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		see.pressed.connect(func() -> void: GameState.goto("ending"))
		btns.add_child(see)
	else:
		var start := UiKit.primary_button(GameState.t("home.start_day"), 12)
		start.custom_minimum_size = Vector2(0, 32)
		start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		start.pressed.connect(start_day)
		btns.add_child(start)
	root_box.add_child(btns)
	var back := UiKit.button(GameState.t("home.to_title"))
	back.custom_minimum_size = Vector2(0, 24)
	back.pressed.connect(func() -> void: GameState.goto("title"))
	root_box.add_child(back)


func start_day() -> void:
	GameState.start_day()
	GameState.goto("morning")
