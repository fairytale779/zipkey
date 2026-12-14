## 아침 컷씬 (§3-3): 집사 상태·오늘 사건 대사. 탭으로 넘김, 건너뛰기 가능.
extends "res://scripts/ui/screen_base.gd"

const Text := preload("res://scripts/core/text.gd")

var lines: Array = []  ## [{who, text}]
var index := 0

var _speaker: Label
var _text: Label
var _goal: Label
var _hint: Label
var _choices: HBoxContainer
var _dlg: PanelContainer
var choice_pending := false  ## 선택 이벤트 대기 중이면 탭으로 못 넘김


func _ready() -> void:
	super._ready()
	if GameState.day_run == null:
		GameState.goto("home")
		return
	lines = _build_lines()

	var skip := UiKit.button(GameState.t("morning.skip"), 8)
	skip.pressed.connect(skip_all)
	add_day_bar("morning", skip)
	add_room("day", 300, 3)

	_goal = UiKit.para("", 10)
	_goal.add_theme_color_override("font_color", UiKit.ACCENT)
	root_box.add_child(_goal)

	var dlg := PanelContainer.new()
	dlg.theme_type_variation = "DialogPanel"
	dlg.custom_minimum_size = Vector2(0, 96)
	dlg.gui_input.connect(_on_dialog_input)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dlg.add_child(box)
	_speaker = UiKit.tag("", 10)
	_speaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_speaker)
	_text = UiKit.para("", 10)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_text)
	_hint = UiKit.label(GameState.t("morning.tap"), 8, HORIZONTAL_ALIGNMENT_RIGHT)
	_hint.add_theme_color_override("font_color", UiKit.MUTED)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_hint)
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 6)
	_choices.visible = false
	box.add_child(_choices)
	_dlg = dlg
	root_box.add_child(dlg)
	_show()


func _build_lines() -> Array:
	var story: Dictionary = GameState.day_data.get("story", {})
	var day := str(GameState.save["progress"]["day"])
	var day_def: Dictionary = story.get("days", {}).get(day, {})
	var out: Array = []
	var md: Dictionary = GameState.day_run.morning_deltas
	if not md.is_empty():
		var shown := deltas_text(md)
		if shown != "":
			out.append({"who": "narrator", "text": GameState.t("morning.pending_fmt") % shown})
	out.append_array(day_def.get("morning", story.get("defaultMorning", [])))
	out.append_array(GameState.day_run.check_lines())
	var choice: Dictionary = day_def.get("choice", {})
	if not choice.is_empty():
		out.append({"who": "narrator", "text": str(choice.get("prompt", "")), "choice": true})
	return out


func _show() -> void:
	var day_def: Dictionary = GameState.day_data.get("story", {}).get("days", {}).get(str(GameState.save["progress"]["day"]), {})
	var goal := str(day_def.get("goal", ""))
	_goal.text = GameState.t("morning.goal_fmt") % GameState.fill(goal) if goal != "" else ""
	if index >= lines.size():
		return
	var l: Dictionary = lines[index]
	var who := str(l.get("who", "narrator"))
	var vars := GameState.text_vars()
	_speaker.visible = who != "narrator"
	_speaker.text = str(vars["butler"]) if who == "butler" else str(vars["cat"])
	_text.text = GameState.fill(str(l.get("text", "")))
	_text.add_theme_color_override("font_color", UiKit.MUTED if who == "cat" else UiTheme.INK)
	choice_pending = l.get("choice", false) and GameState.day_run.choice_made == ""
	_hint.visible = not choice_pending
	_choices.visible = choice_pending
	if choice_pending:
		for c in _choices.get_children():
			c.queue_free()
		for o in GameState.day_run.day_def.get("choice", {}).get("options", []):
			var b := UiKit.button(str(o["label"]), 10)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(choose.bind(str(o["id"])))
			_choices.add_child(b)


## 선택 이벤트 고르기 → 결과 대사를 다음 줄로 끼워 넣음.
func choose(option_id: String) -> void:
	var r: Dictionary = GameState.day_run.choose(option_id)
	if r.is_empty():
		return
	var after: Array = [{"who": "narrator", "text": str(r["line"])}]
	var shown := deltas_text(r["deltas"])
	if shown != "":
		after.append({"who": "narrator", "text": shown})
	for i in after.size():
		lines.insert(index + 1 + i, after[i])
	choice_pending = false
	advance()


func _on_dialog_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		advance()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("jump") or e.is_action_pressed("ui_accept"):
		advance()


## 다음 대사. 마지막이면 낮 탐험으로.
func advance() -> void:
	if choice_pending:
		return
	index += 1
	if index >= lines.size():
		_go_day()
	else:
		_show()


## 건너뛰기. 선택 이벤트가 남았으면 거기서 멈춤.
func skip_all() -> void:
	for i in range(index, lines.size()):
		if lines[i].get("choice", false) and GameState.day_run.choice_made == "":
			index = i
			_show()
			return
	index = lines.size()
	_go_day()


func _go_day() -> void:
	GameState.goto("interview" if GameState.day_run.daytime() == "interview" else "explore")
