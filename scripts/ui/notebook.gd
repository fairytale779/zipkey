## 고양이 수첩 (§11-1), 탭 4개: 의뢰 기록(발자국 도장) / 집사 일기 / 보물 상자 완성도·칭호 / 동네 호감도·고양이 도감.
extends "res://scripts/ui/screen_base.gd"

const ItemArt := preload("res://scripts/art/item_art.gd")
const QuestUi := preload("res://scripts/ui/quest_ui.gd")
const Events := preload("res://scripts/core/events.gd")
const CatTitle := preload("res://scripts/core/cat_title.gd")
const TABS := ["quests", "diary", "treasure", "town"]

var tab := ""
var _list: VBoxContainer
var _scroll: ScrollContainer
var _chips := {}


func _ready() -> void:
	super._ready()
	var s: Dictionary = GameState.save
	if s.is_empty():
		GameState.goto("title")
		return
	add_header(GameState.t("notebook.header"))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	for id in TABS:
		var b := UiKit.toggle(GameState.t("notebook.tab." + id))
		b.custom_minimum_size = Vector2(0, 28)
		b.pressed.connect(func() -> void: show_tab(id))
		bar.add_child(b)
		_chips[id] = b
	root_box.add_child(bar)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	root_box.add_child(scroll)
	_list = list
	_scroll = scroll
	var back := UiKit.button(GameState.t("notebook.back"), 12)
	back.custom_minimum_size = Vector2(0, 32)
	back.pressed.connect(func() -> void: GameState.goto("home"))
	root_box.add_child(back)
	show_tab("quests")


func show_tab(id: String) -> void:
	tab = id
	UiKit.sync_chips(_chips, id)
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	var s: Dictionary = GameState.save
	match id:
		"quests":
			_build_quests(_list, s)
		"diary":
			_build_diary(_list, s)
		"treasure":
			_build_treasure(_list, s)
		"town":
			_build_town(_list, s)


func _build_quests(list: VBoxContainer, s: Dictionary) -> void:
	var qs: Dictionary = s.get("quests", {})
	# 재도전 중
	var active: Array = qs.get("active", [])
	if not active.is_empty():
		list.add_child(UiKit.tag(GameState.t("notebook.active"), 10))
		for q in active:
			list.add_child(QuestUi.card(q))

	# 의뢰 기록 (최근 날짜부터)
	var log: Array = qs.get("log", [])
	var stamps := log.filter(func(e: Dictionary) -> bool: return e.get("done", false)).size()
	var head := HBoxContainer.new()
	head.add_child(UiKit.tag(GameState.t("notebook.log"), 10))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	head.add_child(UiKit.label(GameState.t("notebook.count_fmt") % stamps, 10))
	list.add_child(head)
	var c := UiKit.card_box(2)
	if log.is_empty():
		c.box.add_child(UiKit.label(GameState.t("notebook.empty"), 10))
	var paw := ItemArt.render("paw")
	for i in range(log.size() - 1, -1, -1):
		var e: Dictionary = log[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var d := UiKit.label(GameState.t("notebook.day_fmt") % int(e["day"]), 10)
		d.custom_minimum_size = Vector2(40, 0)
		d.add_theme_color_override("font_color", UiKit.MUTED)
		row.add_child(d)
		var tl := UiKit.label("[%s] %s" % [GameState.t("quest.type." + str(e.get("type", "main"))), GameState.fill(str(e["title"]))], 10, HORIZONTAL_ALIGNMENT_LEFT)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.clip_text = true
		if not e.get("done", false):
			tl.add_theme_color_override("font_color", UiKit.MUTED)
		row.add_child(tl)
		if e.get("done", false):
			row.add_child(UiKit.image_rect(paw, 2))
		c.box.add_child(row)
	list.add_child(c.root)


## 집사 일기장 (최근 날부터).
func _build_diary(list: VBoxContainer, s: Dictionary) -> void:
	list.add_child(UiKit.tag(GameState.fill(GameState.t("notebook.diary")), 10))
	var diary: Array = s.get("diary", [])
	if diary.is_empty():
		list.add_child(UiKit.label(GameState.t("notebook.empty"), 10))
	for i in range(diary.size() - 1, -1, -1):
		var e: Dictionary = diary[i]
		var c := UiKit.card_box(2)
		var d := UiKit.label("%s · %s" % [GameState.t("notebook.day_fmt") % int(e["day"]), GameState.t("weather." + str(e.get("weather", "sunny")))], 10, HORIZONTAL_ALIGNMENT_LEFT)
		d.add_theme_color_override("font_color", UiKit.MUTED)
		c.box.add_child(d)
		c.box.add_child(UiKit.para(GameState.fill(str(e.get("text", ""))), 10))
		list.add_child(c.root)


## 보물 상자: 모은 보물과 완성도. 그 아래 칭호.
func _build_treasure(list: VBoxContainer, s: Dictionary) -> void:
	var owned: Array = s.get("collection", {}).get("treasures", [])
	var items: Array = GameState.day_data["items"]
	var p := Events.treasure_progress(items, owned)
	list.add_child(UiKit.tag(GameState.t("notebook.treasure"), 10))
	var pc := UiKit.card_box(4)
	pc.box.add_child(UiKit.label(GameState.t("notebook.treasure_fmt") % [p["have"], p["total"], p["percent"]], 12))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.value = p["percent"]
	bar.custom_minimum_size = Vector2(0, 10)
	bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.YELLOW, UiTheme.INK, 0, 0, 0, 0))
	pc.box.add_child(bar)
	list.add_child(pc.root)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 10)
	for i in items:
		if not i.get("treasure", false):
			continue
		var got: bool = owned.has(i["id"])
		var cell := VBoxContainer.new()
		cell.custom_minimum_size = Vector2(76, 0)
		var holder := CenterContainer.new()
		holder.custom_minimum_size = Vector2(0, 44)
		var img := UiKit.image_rect(ItemArt.render(str(i["id"])), 4)
		if not got:
			img.modulate = Color(0.1, 0.1, 0.12, 0.35)
		holder.add_child(img)
		cell.add_child(holder)
		cell.add_child(UiKit.label(str(i["name"]) if got else "???", 10))
		grid.add_child(cell)
	list.add_child(grid)
	var hint := UiKit.para(GameState.t("notebook.treasure_hint"), 10)
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	list.add_child(hint)
	var titles: Array = s.get("collection", {}).get("titles", [])
	if not titles.is_empty():
		list.add_child(UiKit.tag(GameState.t("notebook.titles"), 10))
		var tc := UiKit.card_box(2)
		for id in titles:
			tc.box.add_child(UiKit.label(str(CatTitle.find_by_id(GameState.cat_titles, str(id)).get("name", id)), 10))
		list.add_child(tc.root)


func _build_town(list: VBoxContainer, s: Dictionary) -> void:
	# 동네 호감도
	list.add_child(UiKit.tag(GameState.t("notebook.rep"), 10))
	var rc := UiKit.card_box(2)
	var rep: Dictionary = s.get("npcRep", {})
	var rep_max := int(GameState.get_config("quests.repMax", 5))
	var any := false
	for n in GameState.day_data.get("npcs", []):
		if not rep.has(n["id"]):
			continue
		any = true
		rc.box.add_child(_rep_row(str(n["name"]), int(rep[n["id"]]), rep_max))
	if rep.has("town"):
		any = true
		rc.box.add_child(_rep_row(GameState.t("notebook.town"), int(rep["town"]), rep_max))
	if not any:
		rc.box.add_child(UiKit.label(GameState.t("notebook.empty"), 10))
	list.add_child(rc.root)

	# 고양이 도감
	list.add_child(UiKit.tag(GameState.t("notebook.cats"), 10))
	var cats: Array = s.get("collection", {}).get("cats", [])
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for n in GameState.day_data.get("npcs", []):
		if n.get("kind", "cat") != "cat":
			continue
		var cell := VBoxContainer.new()
		cell.custom_minimum_size = Vector2(76, 0)
		var got: bool = cats.has(n["id"])
		var img := UiKit.image_rect(QuestUi.npc_image(n), 1)
		img.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if not got:
			img.modulate = Color(0.1, 0.1, 0.12, 0.35)
		cell.add_child(img)
		cell.add_child(UiKit.label(str(n["name"]) if got else "???", 10))
		grid.add_child(cell)
	list.add_child(grid)


func _rep_row(name: String, v: int, mx: int) -> Control:
	var row := HBoxContainer.new()
	var l := UiKit.label(name, 10, HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var h := UiKit.label("♥".repeat(v) + "·".repeat(maxi(0, mx - v)), 10)
	h.add_theme_color_override("font_color", UiTheme.STAT_COLORS["love"].darkened(0.2))
	row.add_child(h)
	return row
