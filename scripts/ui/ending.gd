## 챕터 1 엔딩 (§11). 저장된 엔딩 결과로 대사 → (보너스 장면) → 다음 챕터 예고.
extends "res://scripts/ui/screen_base.gd"

var lines: Array = []
var index := 0
var ending: Dictionary = {}

var _speaker: Label
var _text: Label
var _next: Button


func _ready() -> void:
	super._ready()
	if not GameState.chapter_done():
		GameState.goto("home")
		return
	var data: Dictionary = GameState.day_data.get("endings", {})
	var flags: Dictionary = GameState.save.get("flags", {})
	ending = GameState.ending_def()
	Sound.play("fanfare" if ending.get("id", "") == "pass" else "settle")
	var score := _score(data)
	add_header(GameState.t("ending.header"))
	add_room("day", 220, 3)
	var title := UiKit.label(str(ending.get("name", "")), 24)
	title.add_theme_color_override("font_color", UiKit.ACCENT)
	root_box.add_child(title)
	var sl := UiKit.label(GameState.t("ending.score_fmt") % score, 8)
	sl.add_theme_color_override("font_color", UiKit.MUTED)
	root_box.add_child(sl)

	lines = ending.get("lines", []).duplicate()
	if flags.get("ch1_bonus", false):
		lines.append({"who": "narrator", "text": "— " + GameState.t("ending.bonus") + " —"})
		lines.append_array(data.get("bonus", {}).get("lines", []))
	lines.append({"who": "narrator", "text": str(data.get("nextChapterTitle", ""))})
	lines.append({"who": "narrator", "text": str(data.get("comingSoon", ""))})

	for id in GameState.new_jobs:
		lines.append({"who": "narrator", "text": GameState.t("ending.job_unlocked_fmt") % GameState.jobs[id]["name"]})

	var dlg := PanelContainer.new()
	dlg.theme_type_variation = "DialogPanel"
	dlg.custom_minimum_size = Vector2(0, 90)
	var box := VBoxContainer.new()
	dlg.add_child(box)
	_speaker = UiKit.tag("", 10)
	box.add_child(_speaker)
	_text = UiKit.para("", 10)
	box.add_child(_text)
	root_box.add_child(dlg)
	_next = UiKit.primary_button(GameState.t("ending.next"), 12)
	_next.custom_minimum_size = Vector2(0, 32)
	_next.pressed.connect(advance)
	root_box.add_child(_next)
	_show()


func _score(data: Dictionary) -> int:
	return roundi(preload("res://scripts/core/story.gd").ending_score(GameState.save.get("stats", {}), GameState.save.get("flags", {}), data.get("score", {})))


func _show() -> void:
	var l: Dictionary = lines[index]
	var who := str(l.get("who", "narrator"))
	_speaker.visible = who != "narrator"
	_speaker.text = GameState.t("ending.clerk") if who == "clerk" else str(GameState.text_vars().get(who, ""))
	_text.text = GameState.fill(str(l.get("text", "")))
	_text.add_theme_color_override("font_color", UiKit.MUTED if who == "cat" else UiTheme.INK)
	if index == lines.size() - 1:
		_next.text = GameState.t("ending.home")


func advance() -> void:
	index += 1
	if index >= lines.size():
		GameState.goto("home")
	else:
		_show()
