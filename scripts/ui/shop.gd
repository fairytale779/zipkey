## 삼색이 할매 상점 (§10-3). 코인으로 탐험 업그레이드. 홈에서 연다.
extends "res://scripts/ui/screen_base.gd"

const Shop := preload("res://scripts/core/shop.gd")

var _coins: Label
var _list: VBoxContainer
var _warn: Label


func _ready() -> void:
	super._ready()
	if GameState.save.is_empty():
		GameState.goto("title")
		return
	var data: Dictionary = GameState.day_data.get("shop", {})
	add_header(GameState.t("shop.header"))
	var keeper := UiKit.card_box(4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var granny := {"body": "short_chubby", "pattern": "calico", "color": "cream", "white": "bicolor", "eye": "green", "marks": []}
	row.add_child(UiKit.image_rect(CatArt.render(granny, GameState.cat_options), 2))
	var talk := VBoxContainer.new()
	talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talk.add_child(UiKit.tag(str(data.get("keeper", "")), 10))
	talk.add_child(UiKit.para(str(data.get("greeting", "")), 10))
	row.add_child(talk)
	keeper.box.add_child(row)
	root_box.add_child(keeper.root)

	_coins = UiKit.label("", 12, HORIZONTAL_ALIGNMENT_RIGHT)
	root_box.add_child(_coins)
	var c := UiKit.card_box(6)
	_list = c.box
	root_box.add_child(c.root)
	root_box.add_child(UiKit.spacer())
	_warn = UiKit.warn_label()
	root_box.add_child(_warn)
	var back := UiKit.button(GameState.t("shop.back"), 12)
	back.custom_minimum_size = Vector2(0, 30)
	back.pressed.connect(func() -> void: GameState.goto("home"))
	root_box.add_child(back)
	_refresh()


func _items() -> Array:
	return GameState.day_data.get("shop", {}).get("items", [])


func _refresh() -> void:
	var data: Dictionary = GameState.day_data.get("shop", {})
	_coins.text = GameState.t("shop.coins_fmt") % int(GameState.save.get("coins", 0))
	for ch in _list.get_children():
		ch.queue_free()
	for item in _items():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		var nx := Shop.next_level(GameState.save, item)
		var cur := Shop.level(GameState.save, item)
		col.add_child(UiKit.label("%s  %s" % [item["name"], "★".repeat(cur)], 10, HORIZONTAL_ALIGNMENT_LEFT))
		var d := UiKit.label(str(item.get("desc", "")), 8, HORIZONTAL_ALIGNMENT_LEFT)
		d.add_theme_color_override("font_color", UiKit.MUTED)
		col.add_child(d)
		row.add_child(col)
		var b: Button
		if nx.is_empty():
			b = UiKit.button(GameState.t("shop.max"), 10)
			b.disabled = true
		else:
			b = UiKit.primary_button("%s · %s" % [nx.get("label", ""), GameState.t("shop.buy_fmt") % Shop.price(GameState.save, item, data)], 10)
			b.disabled = not Shop.can_buy(GameState.save, item, data)
			b.pressed.connect(buy.bind(str(item["id"])))
			Sound.mute_button(b)
		b.custom_minimum_size = Vector2(96, 26)
		row.add_child(b)
		_list.add_child(row)


## 사고 바로 저장.
func buy(id: String) -> bool:
	for item in _items():
		if item["id"] == id and Shop.buy(GameState.save, item, GameState.day_data.get("shop", {})):
			Sound.play("buy")
			if GameState.save_game() != OK:
				_warn.text = GameState.t("common.save_failed")
			else:
				_warn.text = GameState.t("shop.bought_fmt") % item["name"]
			_refresh()
			return true
	return false
