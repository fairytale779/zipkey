## 고양이 수첩 (§11-1): 의뢰 기록(발자국 도장), 재도전 중인 의뢰, 동네 호감도, 고양이 도감.
extends "res://scripts/ui/screen_base.gd"

const ItemArt := preload("res://scripts/art/item_art.gd")
const QuestUi := preload("res://scripts/ui/quest_ui.gd")


func _ready() -> void:
	super._ready()
	var s: Dictionary = GameState.save
	if s.is_empty():
		GameState.goto("title")
		return
	add_header(GameState.t("notebook.header"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	root_box.add_child(scroll)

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

	var back := UiKit.button(GameState.t("notebook.back"), 12)
	back.custom_minimum_size = Vector2(0, 32)
	back.pressed.connect(func() -> void: GameState.goto("home"))
	root_box.add_child(back)


func _rep_row(name: String, v: int, mx: int) -> Control:
	var row := HBoxContainer.new()
	var l := UiKit.label(name, 10, HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var h := UiKit.label("♥".repeat(v) + "·".repeat(maxi(0, mx - v)), 10)
	h.add_theme_color_override("font_color", UiTheme.STAT_COLORS["love"].darkened(0.2))
	row.add_child(h)
	return row
