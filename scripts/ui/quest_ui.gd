## 의뢰 표시 도우미: 짧은 한 줄, 카드, 완료 알림. 아침 카드·탐험·수첩·결산이 같이 씀.
extends RefCounted

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Quests := preload("res://scripts/core/quests.gd")
const CatArt := preload("res://scripts/art/cat_art.gd")
const ButlerArt := preload("res://scripts/art/butler_art.gd")

const TYPE_COLORS := {"main": "#ffd84d", "npc": "#9fe0c4", "board": "#f6c7a0", "wish": "#f5b8cf", "chain": "#b9c8f5", "rare": "#ffe9a8", "cat": "#f6c7a0", "daily": "#c9ecd9", "special": "#f5b8cf", "event": "#ffd84d"}


static func type_name(q: Dictionary) -> String:
	return GameState.t("quest.type." + str(q.get("type", "main")))


static func progress_text(q: Dictionary) -> String:
	var p := Quests.progress(q)
	if int(p[1]) <= 1:
		return ""
	return " %d/%d" % [p[0], p[1]]


## 탐험 윗줄: "★ 생선 물어 와 책상에 두기 0/1"
static func short_line(q: Dictionary) -> String:
	var mark := "★ " if q.get("type", "") == "main" else ""
	return mark + GameState.fill(str(q.get("title", ""))) + progress_text(q)


static func status_mark(q: Dictionary) -> String:
	var st: Dictionary = q["state"]
	if st["done"]:
		return GameState.t("quest.done_mark")
	if st["failed"]:
		return GameState.t("quest.failed_mark")
	return ""


## 의뢰 카드 한 장 (아침·수첩).
static func card(q: Dictionary, with_desc := true) -> Control:
	var c := UiKit.card_box(4)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	var tag := UiKit.tag(type_name(q), 10)
	tag.add_theme_stylebox_override("normal", UiTheme.box(Color(TYPE_COLORS.get(str(q.get("type", "")), "#ffd84d"))))
	top.add_child(tag)
	var title := UiKit.label(GameState.fill(str(q.get("title", ""))) + progress_text(q), 12, HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(title)
	var mark := status_mark(q)
	if mark != "":
		var ml := UiKit.label(mark, 12)
		ml.add_theme_color_override("font_color", UiTheme.GOOD if q["state"]["done"] else UiTheme.BAD)
		top.add_child(ml)
	if q.get("retry", false):
		var rl := UiKit.label(GameState.t("quest.retry"), 10)
		rl.add_theme_color_override("font_color", UiTheme.BAD)
		top.add_child(rl)
	c.box.add_child(top)
	if with_desc:
		var d := UiKit.para(GameState.fill(str(q.get("desc", ""))), 10)
		d.add_theme_color_override("font_color", UiKit.MUTED)
		c.box.add_child(d)
	return c.root


## 완료 알림 한 줄 + 보상.
static func news_line(q: Dictionary, deltas_text: Callable) -> String:
	var g: Dictionary = q.get("gained", {})
	var parts: Array = []
	var d: String = deltas_text.call(g.get("deltas", {}))
	if d != "":
		parts.append(d)
	if int(g.get("coins", 0)) > 0:
		parts.append(GameState.t("quest.coins_fmt") % int(g["coins"]))
	var tail := " (%s)" % " · ".join(parts) if not parts.is_empty() else ""
	return GameState.t("quest.done_fmt") % GameState.fill(str(q.get("title", ""))) + tail


## NPC 그림 (고양이는 고양이 그림, 사람은 집사 그림).
static func npc_image(def: Dictionary) -> Image:
	if str(def.get("kind", "cat")) == "person":
		return ButlerArt.render(def.get("look", {}), GameState.butler_options)
	return CatArt.render(def.get("look", {}), GameState.cat_options)
