## 설정 (M5): 소리 크기, 기록 상태, 언어, 버전. 타이틀·홈에서 열고 온 곳으로 돌아감.
extends "res://scripts/ui/screen_base.gd"

## 돌아갈 화면 (여는 쪽에서 정함).
static var back_to := "title"

var _chips := {}  ## "music"|"sfx" → {단계 id: 칩}
var _warn: Label


func _ready() -> void:
	super._ready()
	add_header(GameState.t("settings.header"))

	var sound := _section(GameState.t("settings.sound"))
	for key in ["music", "sfx"]:
		var k: String = key
		var r := UiKit.option_row(GameState.t("settings." + k), Sound.levels(), func(id: Variant) -> void: set_level(k, str(id)))
		sound.add_child(r["row"])
		_chips[k] = r["chips"]

	var rec := _section(GameState.t("settings.record"))
	var s := GameState.save if not GameState.save.is_empty() else {}
	if s.is_empty():
		rec.add_child(UiKit.para(GameState.t("settings.no_record"), 10))
	else:
		rec.add_child(UiKit.para(GameState.t("settings.record_fmt") % [s["cat"]["name"], int(s["progress"]["day"])], 12))
		rec.add_child(UiKit.caption(GameState.t("settings.saved_at_fmt") % saved_at(str(s.get("updatedAt", "")))))
	var local := UiKit.para(GameState.t("settings.local_only"), 10)
	local.add_theme_color_override("font_color", UiKit.WARN)
	rec.add_child(local)

	var etc := _section(GameState.t("settings.etc"))
	var lang := UiKit.option_row(GameState.t("settings.language"), [{"id": "ko", "name": GameState.t("settings.korean")}], func(_id: Variant) -> void: _sync())
	_chips["lang"] = lang["chips"]
	etc.add_child(lang["row"])
	etc.add_child(UiKit.caption(GameState.t("settings.version_fmt") % GameState.get_config("gameVersion", "?")))
	etc.add_child(UiKit.caption(GameState.t("settings.credit")))

	root_box.add_child(UiKit.spacer())
	_warn = UiKit.warn_label()
	root_box.add_child(_warn)
	var back := UiKit.primary_button(GameState.t("settings.back"), 12)
	back.custom_minimum_size = Vector2(0, 34)
	back.pressed.connect(func() -> void: GameState.goto(back_to))
	root_box.add_child(back)
	_sync()


func _section(title: String) -> VBoxContainer:
	var c := UiKit.card_box(8)
	c.box.add_child(UiKit.tag(title, 10))
	root_box.add_child(c.root)
	return c.box


func _sync() -> void:
	for k in ["music", "sfx"]:
		UiKit.sync_chips(_chips[k], Sound.settings[k])
	UiKit.sync_chips(_chips["lang"], "ko")


func set_level(key: String, id: String) -> void:
	_warn.text = "" if Sound.set_level(key, id) == OK else GameState.t("common.save_failed")
	_sync()


## "2026-12-16T14:20:05+09:00" → "2026-12-16 14:20"
static func saved_at(iso: String) -> String:
	return iso.substr(0, 16).replace("T", " ")
