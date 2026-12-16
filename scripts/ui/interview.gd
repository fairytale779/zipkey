## 12일차 면접 연습 미니게임 (§11). 집사가 답변 후보를 하나씩 말함.
## 좋은 답변이 나올 때 "냥!"을 누르면 정답. 틀린 답에 누르면 오답. 두 바퀴 돌도록 못 누르면 놓침(오답).
extends "res://scripts/ui/screen_base.gd"

var cfg: Dictionary
var q_index := 0
var a_index := 0
var shown_count := 0
var correct := 0
var wrong := 0
var done := false
var _t := 0.0
var _feedback_t := 0.0

var _qlabel: Label
var _count: Label
var _answer: Label
var _feedback: Label
var _meow: Button
var _room: Dictionary


func _ready() -> void:
	super._ready()
	if GameState.day_run == null:
		GameState.goto("home")
		return
	cfg = GameState.day_data["minigames"]["interview"]
	add_day_bar("morning")
	_room = add_room("day", 200, 3)
	_count = UiKit.label("", 8, HORIZONTAL_ALIGNMENT_LEFT)
	_count.add_theme_color_override("font_color", UiKit.MUTED)
	root_box.add_child(_count)
	var qc := UiKit.card_box(6)
	_qlabel = UiKit.para("", 10)
	qc.box.add_child(_qlabel)
	root_box.add_child(qc.root)

	var dlg := PanelContainer.new()
	dlg.theme_type_variation = "DialogPanel"
	dlg.custom_minimum_size = Vector2(0, 70)
	var box := VBoxContainer.new()
	dlg.add_child(box)
	box.add_child(UiKit.tag(str(GameState.text_vars()["butler"]), 10))
	_answer = UiKit.para("", 10)
	box.add_child(_answer)
	root_box.add_child(dlg)

	_feedback = UiKit.label("", 10)
	root_box.add_child(_feedback)
	_meow = UiKit.primary_button(GameState.t("interview.meow"), 24)
	_meow.custom_minimum_size = Vector2(0, 56)
	_meow.pressed.connect(meow)
	Sound.mute_button(_meow)
	root_box.add_child(_meow)
	_show_question()


func _questions() -> Array:
	return cfg.get("questions", [])


func _show_question() -> void:
	var qs := _questions()
	if q_index >= qs.size():
		_finish()
		return
	a_index = 0
	shown_count = 0
	_t = 0.0
	_count.text = GameState.t("interview.q_fmt") % [q_index + 1, qs.size()]
	_qlabel.text = "Q. " + str(qs[q_index]["q"])
	_show_answer()


func _show_answer() -> void:
	var answers: Array = _questions()[q_index]["answers"]
	_answer.text = "“" + str(answers[a_index]["text"]) + "”"


func _process(delta: float) -> void:
	if done:
		return
	if _feedback_t > 0.0:
		_feedback_t -= delta
		if _feedback_t <= 0.0:
			_feedback.text = ""
	_t += delta
	if _t >= float(cfg.get("showSec", 1.8)):
		_t = 0.0
		next_answer()


## 다음 답변 후보로. 두 바퀴 돌면 놓친 것으로 처리.
func next_answer() -> void:
	var answers: Array = _questions()[q_index]["answers"]
	shown_count += 1
	if shown_count >= answers.size() * int(cfg.get("rounds", 2)):
		wrong += 1
		Sound.play("bad")
		_flash(GameState.t("interview.miss"), UiTheme.BAD)
		q_index += 1
		_show_question()
		return
	a_index = (a_index + 1) % answers.size()
	_show_answer()


## "냥!" 버튼.
func meow() -> bool:
	if done:
		return false
	var good: bool = _questions()[q_index]["answers"][a_index].get("good", false)
	Sound.play("meow")
	Sound.play("good" if good else "bad")
	if good:
		correct += 1
		_flash(GameState.t("interview.good"), UiTheme.GOOD)
	else:
		wrong += 1
		_flash(GameState.t("interview.bad"), UiTheme.BAD)
	q_index += 1
	_show_question()
	return good


## E2E·테스트용: 지금 보이는 답이 좋은 답인지.
func current_is_good() -> bool:
	return not done and _questions()[q_index]["answers"][a_index].get("good", false)


func _flash(text: String, color: Color) -> void:
	_feedback.text = text
	_feedback.add_theme_color_override("font_color", color)
	_feedback_t = 1.2


func _finish() -> void:
	done = true
	var r: Dictionary = GameState.day_run.apply_interview(correct, wrong, cfg)
	_count.text = GameState.t("interview.done")
	_qlabel.text = GameState.t("interview.result_fmt") % correct
	_answer.text = deltas_text(r["deltas"])
	_meow.text = GameState.t("interview.next")
	_meow.pressed.disconnect(meow)
	_meow.pressed.connect(func() -> void: GameState.goto_daytime())
