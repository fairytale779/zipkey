## 고양이 만들기 (§5-1 외형, §5-2 칭호 미리보기, §5-3 성격).
## 선택지는 전부 칩으로 펼쳐서 한 화면에 보이게 함.
extends "res://scripts/ui/screen_base.gd"

const Options := preload("res://scripts/core/options.gd")
const CatAppearance := preload("res://scripts/core/cat_appearance.gd")
const CatTitle := preload("res://scripts/core/cat_title.gd")

var cat: Dictionary = {}

var _opts: Dictionary
var _presets: Array
var _preset_index := -1
var _preview: TextureRect
var _title_label: Label
var _name_edit: LineEdit
var _preset_chips := {}
var _layer_chips := {}
var _mark_chips := {}
var _personality_chips := {}
var _personality_desc: Label
var _warn: Label


func _ready() -> void:
	super._ready()
	_opts = GameState.cat_options
	_presets = _opts.get("presets", [])
	cat = CatAppearance.normalize(GameState.draft_cat, _opts, GameState.personalities)
	_build()
	_refresh()


func _build() -> void:
	add_header(GameState.t("cat_creator.header"))
	_preview = UiKit.sprite(Vector2i(CatArt.W, CatArt.H), 5)
	var st := UiKit.stage([_preview], CatArt.H * 4 + 22)
	st.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(st)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	var nr := UiKit.name_row(GameState.t("cat_creator.name"), int(_opts.get("nameMaxLength", 6)), GameState.t("cat_creator.name_placeholder"))
	nr.row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit = nr.edit
	_name_edit.text = cat["name"]
	_name_edit.text_changed.connect(set_cat_name)
	top.add_child(nr.row)
	_title_label = UiKit.tag("", 10)
	_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_title_label)
	root_box.add_child(top)

	var s := UiKit.scroll_list()
	s.root.size_flags_vertical = Control.SIZE_FILL
	s.scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_box.add_child(s.root)
	var list: VBoxContainer = s.list

	var pr := UiKit.option_row(GameState.t("cat_creator.preset"), _indexed(_presets), apply_preset)
	_preset_chips = pr.chips
	var dice := UiKit.chip(GameState.t("cat_creator.random"))
	dice.toggle_mode = false
	dice.pressed.connect(randomize_cat)
	pr.chips[0].get_parent().add_child(dice)
	list.add_child(pr.row)

	var layers: Dictionary = _opts.get("layers", {})
	for layer in CatAppearance.LAYERS:
		var swatch := layer == "color" or layer == "eye"
		var r := UiKit.option_row(str(layers[layer]["label"]), Options.layer_options(layers, layer),
			func(id: Variant) -> void: set_layer(layer, id), swatch)
		_layer_chips[layer] = r.chips
		list.add_child(r.row)

	var marks: Dictionary = _opts.get("marks", {})
	var mr := UiKit.option_row(GameState.t("cat_creator.marks_fmt") % [marks.get("label", ""), _max_marks()],
		marks.get("options", []), func(id: Variant) -> void: toggle_mark(str(id), not cat["marks"].has(id)))
	mr.label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mark_chips = mr.chips
	list.add_child(mr.row)

	var per := UiKit.option_row(GameState.t("cat_creator.personality"), GameState.personalities, set_personality)
	_personality_chips = per.chips
	list.add_child(per.row)
	_personality_desc = UiKit.para("", 8)
	_personality_desc.add_theme_color_override("font_color", UiKit.MUTED)
	list.add_child(_personality_desc)

	_warn = UiKit.warn_label()
	root_box.add_child(_warn)
	add_bottom_buttons(GameState.t("common.back"), _on_back, GameState.t("common.next"), submit)


func _refresh() -> void:
	_preview.texture = ImageTexture.create_from_image(CatArt.render(cat, _opts))

	var title := CatTitle.title_for(cat, GameState.cat_titles)
	_title_label.text = GameState.t("cat_creator.hidden_title") if title.get("hidden", false) else str(title.get("name", ""))

	UiKit.sync_chips(_preset_chips, _preset_index)
	var color_on := CatAppearance.uses_color(cat, _opts)
	for layer in CatAppearance.LAYERS:
		UiKit.sync_chips(_layer_chips[layer], cat[layer])
		if layer == "color":
			for id in _layer_chips[layer]:
				_layer_chips[layer][id].disabled = not color_on
	UiKit.sync_chips(_mark_chips, cat["marks"])
	UiKit.sync_chips(_personality_chips, cat["personality"])

	var p := Options.find(GameState.personalities, cat["personality"])
	_personality_desc.text = "%s: %s · %s: %s" % [GameState.t("cat_creator.passive"), p.get("passive", ""),
		GameState.t("cat_creator.weakness"), p.get("weakness", "")]


# ---- 조작 (E2E 테스트에서도 호출) ----

func set_cat_name(text: String) -> void:
	cat["name"] = text
	if _name_edit.text != text:
		_name_edit.text = text
	_warn.text = ""


func apply_preset(index: int) -> void:
	_preset_index = index
	cat = CatAppearance.apply_preset(cat, _presets[index])
	_refresh()


func set_layer(layer: String, id: Variant) -> void:
	cat[layer] = Options.pick(Options.layer_options(_opts.get("layers", {}), layer), id)
	_preset_index = -1
	_refresh()


func set_personality(id: Variant) -> void:
	cat["personality"] = Options.pick(GameState.personalities, id)
	_refresh()


func toggle_mark(id: String, on: bool) -> void:
	var marks: Array = cat["marks"]
	if on and not marks.has(id):
		if marks.size() >= _max_marks():
			_warn.text = GameState.t("cat_creator.marks_full") % _max_marks()
			_refresh()
			return
		marks.append(id)
	elif not on:
		marks.erase(id)
	_preset_index = -1
	_warn.text = ""
	_refresh()


## 외형 레이어와 마크를 무작위로. 이름·성격은 유지.
func randomize_cat() -> void:
	var layers: Dictionary = _opts.get("layers", {})
	for layer in CatAppearance.LAYERS:
		var ids := Options.ids(Options.layer_options(layers, layer))
		cat[layer] = ids[randi() % ids.size()]
	var mark_ids := Options.ids(_opts.get("marks", {}).get("options", []))
	mark_ids.shuffle()
	cat["marks"] = mark_ids.slice(0, randi() % (_max_marks() + 1))
	_preset_index = -1
	_warn.text = ""
	_refresh()


## 다음 화면으로. 이름이 없으면 false.
func submit() -> bool:
	var n := CatAppearance.normalize(cat, _opts, GameState.personalities)
	if not CatAppearance.is_complete(n):
		_warn.text = GameState.t("cat_creator.name_required")
		return false
	GameState.draft_cat = n
	GameState.goto("butler_creator")
	return true


func _max_marks() -> int:
	return int(_opts.get("maxMarks", 2))


## 프리셋 목록 → 칩용 [{id: 순번, name}].
static func _indexed(list: Array) -> Array:
	var out := []
	for i in list.size():
		out.append({"id": i, "name": list[i].get("name", "")})
	return out


func _on_back() -> void:
	GameState.draft_cat = cat.duplicate(true)
	GameState.goto("title")
