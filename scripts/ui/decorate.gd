## 집 꾸미기: 위에 방 미리보기, 아래에 칸(벽지·바닥·가구…) 고르고 사기·놓기.
extends "res://scripts/ui/screen_base.gd"

var slot := "wallpaper"
var _room: Dictionary
var _coins: Label
var _tabs: Dictionary = {}
var _list: VBoxContainer
var _toast: Label


func _ready() -> void:
	super._ready()
	if GameState.save.is_empty():
		GameState.goto("title")
		return
	var top := HBoxContainer.new()
	top.add_child(UiKit.header_pill(GameState.t("decor.header")))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	_coins = UiKit.tag("", 12)
	top.add_child(_coins)
	root_box.add_child(top)

	_room = add_room("day", 250, 2, false)
	_toast = UiKit.label("", 12)
	_toast.add_theme_color_override("font_color", UiKit.ACCENT)
	root_box.add_child(_toast)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 3)
	flow.add_theme_constant_override("v_separation", 3)
	for sl in _decor().get("slots", []):
		var id := str(sl["id"])
		var b := UiKit.chip(str(sl["name"]))
		b.toggle_mode = true
		b.pressed.connect(func() -> void: show_slot(id))
		flow.add_child(b)
		_tabs[id] = b
	root_box.add_child(flow)

	var sc := UiKit.scroll_list()
	sc["root"].size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list = sc["list"]
	root_box.add_child(sc["root"])
	var hint := UiKit.caption(GameState.t("decor.hint"))
	root_box.add_child(hint)
	var back := UiKit.primary_button(GameState.t("decor.back"), 12)
	back.custom_minimum_size = Vector2(0, 34)
	back.pressed.connect(func() -> void: GameState.goto("home"))
	root_box.add_child(back)
	show_slot(slot)


func _decor() -> Dictionary:
	return GameState.day_data.get("decor", {})


func show_slot(id: String) -> void:
	slot = id
	for k in _tabs:
		_tabs[k].button_pressed = k == id
	_refresh()


func _refresh() -> void:
	var s := GameState.save
	var d := _decor()
	_coins.text = GameState.t("decor.coins_fmt") % int(s.get("coins", 0))
	_room["room"].decor = Decor.resolved(s, d)
	sync_perch.call_deferred(_room)
	for c in _list.get_children():
		c.queue_free()
	var now: Dictionary = Decor.placed(s, d)
	for it in Decor.items_for(d, slot):
		var id := str(it["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var nm := UiKit.label(str(it["name"]), 12, HORIZONTAL_ALIGNMENT_LEFT)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		var b: Button
		if now.get(slot, "") == id:
			b = UiKit.button(GameState.t("decor.placed"), 12)
			b.disabled = true
		elif Decor.is_owned(s, d, id):
			b = UiKit.button(GameState.t("decor.place"), 12)
			b.pressed.connect(func() -> void: place(id))
		else:
			b = UiKit.primary_button(GameState.t("decor.buy_fmt") % int(it.get("price", 0)), 12)
			b.pressed.connect(func() -> void: buy(id))
		b.custom_minimum_size = Vector2(80, 28)
		row.add_child(b)
		var card := UiKit.card_box(0)
		card.box.add_child(row)
		_list.add_child(card.root)


func place(id: String) -> bool:
	var ok := Decor.place(GameState.save, _decor(), id)
	if ok:
		GameState.save_game()
		_refresh()
	return ok


func buy(id: String) -> bool:
	var it := Decor.item(_decor(), id)
	if not Decor.buy(GameState.save, _decor(), id):
		_toast.text = GameState.t("decor.poor")
		return false
	GameState.save_game()
	_toast.text = GameState.t("decor.bought_fmt") % it.get("name", "")
	_refresh()
	return true
