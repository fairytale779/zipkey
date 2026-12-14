## 아침 컷씬 (§3-3): 집사 상태·오늘 사건 대사. 탭으로 넘김, 건너뛰기 가능.
extends "res://scripts/ui/screen_base.gd"

const Text := preload("res://scripts/core/text.gd")

var lines: Array = []  ## [{who, text}]
var index := 0

var _speaker: Label
var _text: Label
var _goal: Label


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
	var hint := UiKit.label(GameState.t("morning.tap"), 8, HORIZONTAL_ALIGNMENT_RIGHT)
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(hint)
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


func _on_dialog_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		advance()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("jump") or e.is_action_pressed("ui_accept"):
		advance()


## 다음 대사. 마지막이면 낮 탐험으로.
func advance() -> void:
	index += 1
	if index >= lines.size():
		GameState.goto("explore")
	else:
		_show()


func skip_all() -> void:
	index = lines.size()
	GameState.goto("explore")
