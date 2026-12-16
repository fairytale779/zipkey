## 아침 컷씬 (§3-3): 집사 상태·오늘 사건 대사. 탭으로 넘김, 건너뛰기 가능.
extends "res://scripts/ui/screen_base.gd"

const Text := preload("res://scripts/core/text.gd")
const QuestUi := preload("res://scripts/ui/quest_ui.gd")

var lines: Array = []  ## [{who, text}]
var index := 0

var _speaker: Label
var _text: Label
var _goal: Label
var _hint: Label
var _choices: HBoxContainer
var _dlg: PanelContainer
var choice_pending := false  ## 선택 이벤트 대기 중이면 탭으로 못 넘김
var cards_shown := false  ## 대사 끝 → "오늘의 의뢰" 카드
var _room: Dictionary
var _cards: VBoxContainer


func _ready() -> void:
	super._ready()
	if GameState.day_run == null:
		GameState.goto("home")
		return
	lines = _build_lines()

	var skip := UiKit.button(GameState.t("morning.skip"), 8)
	skip.pressed.connect(skip_all)
	add_day_bar("morning", skip)
	_room = add_room("day", 300, 3)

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
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", 6)
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards.visible = false
	root_box.add_child(_cards)
	_show()
	Sound.play("morning")


func _build_lines() -> Array:
	var story: Dictionary = GameState.day_data.get("story", {})
	var day_def: Dictionary = GameState.day_run.day_def
	var out: Array = []
	var md: Dictionary = GameState.day_run.morning_deltas
	if not md.is_empty():
		var shown := deltas_text(md)
		if shown != "":
			out.append({"who": "narrator", "text": GameState.t("morning.event_fmt" if GameState.day_run.event.has("effects") else "morning.pending_fmt") % shown})
	out.append_array(day_def.get("morning", story.get("defaultMorning", [])))
	out.append_array(GameState.day_run.check_lines())
	var run: RefCounted = GameState.day_run
	if run.found_treasure != "":
		out.append({"who": "narrator", "text": GameState.t("morning.found_fmt") % str(run.item_def(run.found_treasure).get("name", ""))})
	elif run.found_coins > 0:
		out.append({"who": "narrator", "text": GameState.t("morning.found_coins_fmt") % run.found_coins})
	for q in GameState.day_run.quests:
		out.append_array(q.get("lines", {}).get("appear", []))
	var choice: Dictionary = day_def.get("choice", {})
	if not choice.is_empty():
		out.append({"who": "narrator", "text": str(choice.get("prompt", "")), "choice": true})
	return out


func _show() -> void:
	var qs: Array = GameState.day_run.quests
	_goal.text = GameState.t("morning.goal_fmt") % GameState.fill(str(qs[0]["title"])) if not qs.is_empty() else ""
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
		Sound.play("page")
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


## 대사가 끝나면 오늘의 의뢰 카드 → 출발.
func _go_day() -> void:
	if cards_shown or GameState.day_run.quests.is_empty():
		GameState.goto_daytime()
		return
	show_cards()


func show_cards() -> void:
	cards_shown = true
	_room["holder"].visible = false
	_dlg.visible = false
	_goal.visible = false
	var run: RefCounted = GameState.day_run
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var h := UiKit.tag(GameState.t("morning.quests"), 12)
	head.add_child(h)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	head.add_child(UiKit.label(GameState.t("weather." + run.weather()), 10))
	_cards.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for q in run.quests:
		list.add_child(QuestUi.card(q))
		for l in q.get("lines", {}).get("intro", []):
			var who := str(run.npc_def(str(l.get("npc", ""))).get("name", ""))
			var said := UiKit.para("%s: %s" % [who, GameState.fill(str(l["text"]))], 10)
			list.add_child(said)
	_cards.add_child(scroll)
	var hint := UiKit.label(GameState.t("morning.home_hint" if run.daytime() == "home" else "morning.quest_hint"), 10)
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	_cards.add_child(hint)
	var go := UiKit.primary_button(GameState.t("morning.play" if run.daytime() == "home" else "morning.go"), 12)
	go.custom_minimum_size = Vector2(0, 36)
	go.pressed.connect(func() -> void: GameState.goto_daytime())
	_cards.add_child(go)
	_cards.visible = true
