## 집사 꾸미기 (§5-4). 1회차 직업은 취준생 고정 (§4-1).
extends "res://scripts/ui/screen_base.gd"

const Options := preload("res://scripts/core/options.gd")
const ButlerAppearance := preload("res://scripts/core/butler_appearance.gd")

var butler: Dictionary = {}

var _opts: Dictionary
var _preview: TextureRect
var _name_edit: LineEdit
var _layer_chips := {}
var _acc_chips := {}
var _warn: Label


func _ready() -> void:
	super._ready()
	_opts = GameState.butler_options
	butler = ButlerAppearance.normalize(GameState.draft_butler, _opts, GameState.jobs)
	_build()
	_refresh()


func _build() -> void:
	add_header(GameState.t("butler_creator.header"))
	_preview = UiKit.sprite(Vector2i(ButlerArt.W, ButlerArt.H), 4)
	var st := UiKit.stage([_preview], ButlerArt.H * 4 + 14)
	st.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(st)

	var nr := UiKit.name_row(GameState.t("butler_creator.name"), int(_opts.get("nameMaxLength", 6)), GameState.t("butler_creator.name_placeholder"))
	_name_edit = nr.edit
	_name_edit.text = butler["name"]
	_name_edit.text_changed.connect(set_butler_name)
	root_box.add_child(nr.row)

	var s := UiKit.scroll_list()
	s.root.size_flags_vertical = Control.SIZE_FILL
	s.scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_box.add_child(s.root)
	var list: VBoxContainer = s.list

	var layers: Dictionary = _opts.get("layers", {})
	for layer in ButlerAppearance.LAYERS:
		var r := UiKit.option_row(str(layers[layer]["label"]), Options.layer_options(layers, layer),
			func(id: Variant) -> void: set_layer(layer, id), layer != "hair")
		_layer_chips[layer] = r.chips
		list.add_child(r.row)

	var acc: Dictionary = _opts.get("accessories", {})
	var ar := UiKit.option_row(GameState.t("butler_creator.accessories_fmt") % [acc.get("label", ""), _max_acc()],
		acc.get("options", []), func(id: Variant) -> void: toggle_accessory(str(id), not butler["accessories"].has(id)))
	ar.label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_acc_chips = ar.chips
	list.add_child(ar.row)

	var job: Dictionary = GameState.jobs.get(butler["job"], {})
	var job_l := UiKit.caption("%s: %s" % [GameState.t("butler_creator.job"), job.get("name", "")])
	list.add_child(job_l)

	_warn = UiKit.warn_label()
	root_box.add_child(_warn)
	add_bottom_buttons(GameState.t("common.back"), _on_back, GameState.t("butler_creator.done"), submit)


func _refresh() -> void:
	_preview.texture = ImageTexture.create_from_image(ButlerArt.render(butler, _opts))
	for layer in ButlerAppearance.LAYERS:
		UiKit.sync_chips(_layer_chips[layer], butler[layer])
	UiKit.sync_chips(_acc_chips, butler["accessories"])


# ---- 조작 (E2E 테스트에서도 호출) ----

func set_butler_name(text: String) -> void:
	butler["name"] = text
	if _name_edit.text != text:
		_name_edit.text = text


func set_layer(layer: String, id: Variant) -> void:
	butler[layer] = Options.pick(Options.layer_options(_opts.get("layers", {}), layer), id)
	_refresh()


func toggle_accessory(id: String, on: bool) -> void:
	var list: Array = butler["accessories"]
	if on and not list.has(id):
		if list.size() >= _max_acc():
			_warn.text = GameState.t("butler_creator.accessories_full") % _max_acc()
			_refresh()
			return
		list.append(id)
	elif not on:
		list.erase(id)
	_warn.text = ""
	_refresh()


## 새 게임 생성 + 저장 후 홈으로.
func submit() -> bool:
	var n := ButlerAppearance.normalize(butler, _opts, GameState.jobs)
	if GameState.start_new_game(GameState.draft_cat, n) != OK:
		_warn.text = GameState.t("common.save_failed")
		return false
	GameState.goto("home")
	return true


func _max_acc() -> int:
	return int(_opts.get("maxAccessories", 2))


func _on_back() -> void:
	GameState.draft_butler = butler.duplicate(true)
	GameState.goto("cat_creator")
