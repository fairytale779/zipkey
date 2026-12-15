## 집사 꾸미기 (§5-4). 직업은 엔딩을 볼 때마다 하나씩 열림 (§4-1).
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
var _job_chips := {}
var _job_desc: Label
var _unlocked: Array = []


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

	_unlocked = GameState.unlocked_jobs()
	if not _unlocked.has(butler["job"]):
		butler["job"] = ButlerAppearance.default_job(GameState.jobs)
	var jobs: Array = []
	for id in GameState.jobs:
		jobs.append({"id": id, "name": str(GameState.jobs[id]["name"])})
	var jr := UiKit.option_row(GameState.t("butler_creator.job"), jobs, func(id: Variant) -> void: set_job(str(id)))
	_job_chips = jr.chips
	for id in _job_chips:
		if not _unlocked.has(id):
			_job_chips[id].icon = UiKit.lock_icon()
			_job_chips[id].modulate = Color(1, 1, 1, 0.75)
	list.add_child(jr.row)
	_job_desc = UiKit.caption("")
	list.add_child(_job_desc)

	_warn = UiKit.warn_label()
	root_box.add_child(_warn)
	add_bottom_buttons(GameState.t("common.back"), _on_back, GameState.t("butler_creator.done"), submit)


func _refresh() -> void:
	_preview.texture = ImageTexture.create_from_image(ButlerArt.render(butler, _opts))
	for layer in ButlerAppearance.LAYERS:
		UiKit.sync_chips(_layer_chips[layer], butler[layer])
	UiKit.sync_chips(_acc_chips, butler["accessories"])
	UiKit.sync_chips(_job_chips, butler["job"])
	_job_desc.text = str(GameState.jobs[butler["job"]].get("desc", ""))


# ---- 조작 (E2E 테스트에서도 호출) ----

func set_butler_name(text: String) -> void:
	butler["name"] = text
	if _name_edit.text != text:
		_name_edit.text = text


func set_layer(layer: String, id: Variant) -> void:
	butler[layer] = Options.pick(Options.layer_options(_opts.get("layers", {}), layer), id)
	_refresh()


## 잠긴 직업이면 왜 잠겼는지만 알려 줌.
func set_job(id: String) -> bool:
	var ok := _unlocked.has(id)
	if ok:
		butler["job"] = id
	_refresh()
	if not ok:
		var job: Dictionary = GameState.jobs[id]
		_job_desc.text = GameState.t("butler_creator.job_locked_fmt" if job.get("ready", false) else "butler_creator.job_soon_fmt") % job["name"]
	return ok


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
