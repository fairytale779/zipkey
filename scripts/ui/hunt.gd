## 타이밍 미니게임: 사냥 놀이(6일차), 월요병 퇴치(랜덤 의뢰). 설정은 data/minigames.json.
## 깃털(또는 발)이 좌우로 오감 → 초록 칸에 있을 때 버튼. rounds 번 중 need 번 맞히면 성공.
extends "res://scripts/ui/screen_base.gd"

const ItemArt := preload("res://scripts/art/item_art.gd")

## 막대 그림 (깃털 위치·초록 칸).
class Track extends Control:
	var marker := 0.0  ## 0~1
	var zone_from := 0.4
	var zone_w := 0.2
	var flash := Color(0, 0, 0, 0)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color("#fff6dc"))
		draw_rect(Rect2(zone_from * w, 0, zone_w * w, h), Color("#9fe0c4"))
		if flash.a > 0.0:
			draw_rect(Rect2(0, 0, w, h), flash)
		draw_rect(Rect2(0, 0, w, h), UiTheme.INK, false, 2.0)
		var x := marker * w
		draw_rect(Rect2(x - 3, -6, 6, h + 12), UiTheme.INK)
		draw_rect(Rect2(x - 1, -4, 2, h + 8), UiTheme.YELLOW)


var id := ""
var cfg: Dictionary
var round_i := 0
var hits := 0
var done := false
var _dir := 1.0
var _pause := 0.0
var _track: Track
var _count: Label
var _feedback: Label
var _btn: Button
var _title: Label


func _ready() -> void:
	super._ready()
	var run: RefCounted = GameState.day_run
	if run == null:
		GameState.goto("home")
		return
	id = run.next_minigame()
	cfg = GameState.day_data["minigames"].get(id, {})
	if cfg.is_empty():
		GameState.goto_daytime()
		return
	add_day_bar("morning")
	add_room("day", 200, 3)
	var c := UiKit.card_box(4)
	_title = UiKit.tag(str(cfg.get("title", "")), 12)
	c.box.add_child(_title)
	c.box.add_child(UiKit.para(GameState.fill(str(cfg.get("desc", ""))), 10))
	root_box.add_child(c.root)
	_count = UiKit.label("", 10)
	_count.add_theme_color_override("font_color", UiKit.MUTED)
	root_box.add_child(_count)
	_track = Track.new()
	_track.custom_minimum_size = Vector2(0, 36)
	root_box.add_child(_track)
	_feedback = UiKit.label("", 12)
	root_box.add_child(_feedback)
	_btn = UiKit.primary_button(str(cfg.get("button", "!")), 24)
	_btn.custom_minimum_size = Vector2(0, 56)
	_btn.pressed.connect(press)
	Sound.mute_button(_btn)
	root_box.add_child(_btn)
	_new_round()


func _new_round() -> void:
	var zw := float(cfg.get("zone", 56)) / 320.0
	_track.zone_w = zw
	_track.zone_from = GameState.day_run.rng.randf_range(0.05, 0.95 - zw)
	_track.marker = 0.0
	_dir = 1.0
	_count.text = GameState.t("hunt.round_fmt") % [round_i + 1, int(cfg.get("rounds", 5)), hits]
	_track.queue_redraw()


func _process(delta: float) -> void:
	if done or _track == null:
		return
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			_track.flash = Color(0, 0, 0, 0)
			_new_round()
		return
	_track.marker += _dir * delta * float(cfg.get("speed", 240)) / 320.0
	if _track.marker >= 1.0:
		_track.marker = 1.0
		_dir = -1.0
	elif _track.marker <= 0.0:
		_track.marker = 0.0
		_dir = 1.0
	_track.queue_redraw()


func in_zone() -> bool:
	return _track.marker >= _track.zone_from and _track.marker <= _track.zone_from + _track.zone_w


## 버튼. 반환 맞혔는지.
func press() -> bool:
	if done or _pause > 0.0:
		return false
	var ok := in_zone()
	Sound.play("good" if ok else "bad")
	if ok:
		hits += 1
	_feedback.text = str(cfg.get("hit" if ok else "miss", ""))
	_feedback.add_theme_color_override("font_color", UiTheme.GOOD if ok else UiTheme.BAD)
	_track.flash = Color(UiTheme.GOOD, 0.35) if ok else Color(UiTheme.BAD, 0.25)
	_track.queue_redraw()
	round_i += 1
	if round_i >= int(cfg.get("rounds", 5)):
		_finish()
	else:
		_pause = 0.5
	return ok


func _finish() -> void:
	done = true
	var r: Dictionary = GameState.day_run.apply_timing(id, hits, cfg)
	_count.text = GameState.t("hunt.result_fmt") % hits
	var text := GameState.fill(str(r["line"]))
	if deltas_text(r["deltas"]) != "":
		text += "\n" + deltas_text(r["deltas"])
	for q in GameState.day_run.pop_quest_news():
		Sound.play("quest")
		text += "\n" + preload("res://scripts/ui/quest_ui.gd").news_line(q, deltas_text)
	_feedback.text = text
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_btn.text = GameState.t("hunt.next")
	UiTheme.apply_text(_btn, 12)
	_btn.pressed.disconnect(press)
	_btn.pressed.connect(func() -> void: GameState.goto_daytime())
