## 일상 모드 하루 제한 (§3-1): "집사가 잠들었어요. 내일 다시 와요" + 자정까지 남은 시간.
extends "res://scripts/ui/screen_base.gd"

const Daily := preload("res://scripts/core/daily.gd")

var _left: Label
var _t := 0.0


func _ready() -> void:
	super._ready()
	if GameState.save.is_empty():
		GameState.goto("title")
		return
	add_header(GameState.t("sleep.header"))
	var room := add_room("night", 300, 3)
	var zz := UiKit.label("Zzz", 24)
	zz.add_theme_color_override("font_color", UiTheme.NIGHT_TEXT)
	room["overlay"].add_child(zz)
	room["holder"].resized.connect(func() -> void:
		var b: Control = room["butler"]
		zz.position = b.global_position - room["overlay"].global_position + Vector2(b.size.x * 0.6, -10))
	var tw := zz.create_tween().set_loops()
	tw.tween_property(zz, "modulate:a", 0.3, 1.0)
	tw.tween_property(zz, "modulate:a", 1.0, 1.0)
	var card := UiKit.card_box(4)
	var title := UiKit.para(GameState.fill(GameState.t("sleep.title")), 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.box.add_child(title)
	card.box.add_child(UiKit.label(GameState.fill(GameState.t("sleep.cat")), 12))
	_left = UiKit.label("", 12)
	_left.add_theme_color_override("font_color", UiKit.ACCENT)
	card.box.add_child(_left)
	root_box.add_child(card.root)
	var back := UiKit.primary_button(GameState.t("sleep.back"), 14)
	back.custom_minimum_size = Vector2(0, 40)
	back.pressed.connect(func() -> void: GameState.goto("home"))
	root_box.add_child(back)
	_update()


func _process(delta: float) -> void:
	_t += delta
	if _t >= 1.0:
		_t = 0.0
		_update()
		# 자정이 지나면 다시 할 수 있음
		if GameState.can_play_today():
			GameState.goto("home")


func left_seconds() -> int:
	return Daily.seconds_to_midnight(Time.get_time_dict_from_system())


func _update() -> void:
	var s := left_seconds()
	_left.text = GameState.t("sleep.left_fmt") % [s / 3600, (s / 60) % 60, s % 60]
