## 결산 (§10-1): 오늘 바뀐 스탯, 코인, 친밀도 한 줄 힌트. 확인 시 자동 저장 → 다음 날.
## 상점(§10-3)은 홈에서 연다 (코인이 저장된 뒤 쓰도록). 챕터 마지막 날이면 엔딩으로.
extends "res://scripts/ui/screen_base.gd"

const QuestUi := preload("res://scripts/ui/quest_ui.gd")

var run: RefCounted
var summary: Dictionary = {}
var _warn: Label


func _ready() -> void:
	super._ready()
	run = GameState.day_run
	if run == null:
		GameState.goto("home")
		return
	summary = run.settlement()
	Sound.play("settle")
	add_header(GameState.t("settlement.header_fmt") % run.day)
	add_room("night", 166, 3, false)

	var c := UiKit.card_box(6)
	var deltas: Dictionary = summary["deltas"]
	for id in GameState.get_config("stats.order", []):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var bar := UiKit.stat_row(str(id), GameState.t("stat." + str(id)), int(run.stats.get(id, 0)))
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(bar)
		var d := int(deltas.get(id, 0))
		var dl := UiKit.label(UiKit.delta_text(d) if d != 0 else "-", 10, HORIZONTAL_ALIGNMENT_RIGHT)
		dl.custom_minimum_size = Vector2(28, 0)
		dl.add_theme_color_override("font_color", UiKit.delta_color(d))
		row.add_child(dl)
		c.box.add_child(row)
	c.box.add_child(HSeparator.new())
	var coins := int(summary["coins"])
	var cl := UiKit.label(GameState.t("settlement.coins_fmt") % [UiKit.delta_text(coins), int(GameState.save.get("coins", 0)) + coins], 10, HORIZONTAL_ALIGNMENT_LEFT)
	c.box.add_child(cl)
	var hint := UiKit.label("♥ " + GameState.fill(run.bond_hint()), 10, HORIZONTAL_ALIGNMENT_LEFT)
	hint.add_theme_color_override("font_color", UiTheme.STAT_COLORS["love"].darkened(0.2))
	c.box.add_child(hint)
	if run.repeat_day:
		var rl := UiKit.para(GameState.t("settlement.retry") % run.day, 10)
		rl.add_theme_color_override("font_color", UiTheme.BAD)
		c.box.add_child(rl)
	root_box.add_child(c.root)

	var diary: String = run.diary_line()
	if diary != "":
		var dc := UiKit.card_box(3)
		dc.box.add_child(UiKit.tag(GameState.fill(GameState.t("settlement.diary")), 10))
		dc.box.add_child(UiKit.para("“" + GameState.fill(diary) + "”", 10))
		root_box.add_child(dc.root)

	var report: Array = run.quest_report()
	if not report.is_empty():
		var qc := UiKit.card_box(3)
		qc.box.add_child(UiKit.tag(GameState.t("settlement.quests"), 10))
		for r in report:
			var q: Dictionary = r["q"]
			var mark := GameState.t("quest.done_mark")
			var col := UiTheme.GOOD
			if not r["done"]:
				var retry: bool = q.get("type", "") == "main" and q.get("onFail", {}).get("retry", false) and int(q.get("retries", 0)) < int(GameState.get_config("quests.retryMax", 1))
				mark = GameState.t("quest.retry_tomorrow" if retry else "quest.failed_mark")
				col = UiTheme.BAD
			var row := HBoxContainer.new()
			var tl := UiKit.label("[%s] %s" % [QuestUi.type_name(q), GameState.fill(str(q["title"]))], 10, HORIZONTAL_ALIGNMENT_LEFT)
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tl.clip_text = true
			row.add_child(tl)
			var ml := UiKit.label(mark, 10)
			ml.add_theme_color_override("font_color", col)
			row.add_child(ml)
			qc.box.add_child(row)
		root_box.add_child(qc.root)

	root_box.add_child(UiKit.spacer())
	_warn = UiKit.warn_label()
	root_box.add_child(_warn)
	var ok := UiKit.primary_button(GameState.t("settlement.to_ending" if run.is_chapter_end() else "settlement.ok"), 12)
	ok.custom_minimum_size = Vector2(0, 32)
	ok.pressed.connect(confirm)
	root_box.add_child(ok)


## 저장하고 홈(다음 날)으로.
func confirm() -> bool:
	var chapter_end: bool = run.is_chapter_end()
	if GameState.finish_day() != OK:
		_warn.text = GameState.t("common.save_failed")
		return false
	if chapter_end:
		GameState.record_ending()
		GameState.goto("ending")
		return true
	GameState.goto("home")
	return true
