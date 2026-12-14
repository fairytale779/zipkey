## 결산 (§10-1): 오늘 바뀐 스탯, 코인, 친밀도 한 줄 힌트. 확인 시 자동 저장 → 다음 날.
## 상점(§10-3)은 M3.
extends "res://scripts/ui/screen_base.gd"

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
	add_header(GameState.t("settlement.header_fmt") % run.day)
	add_room("night", 150, 2, false)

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
	root_box.add_child(c.root)

	root_box.add_child(UiKit.spacer())
	_warn = UiKit.warn_label()
	root_box.add_child(_warn)
	var ok := UiKit.primary_button(GameState.t("settlement.ok"), 12)
	ok.custom_minimum_size = Vector2(0, 32)
	ok.pressed.connect(confirm)
	root_box.add_child(ok)


## 저장하고 홈(다음 날)으로.
func confirm() -> bool:
	if GameState.finish_day() != OK:
		_warn.text = GameState.t("common.save_failed")
		return false
	GameState.goto("home")
	return true
