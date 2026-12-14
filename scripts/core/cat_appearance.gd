## 고양이 외형·성격 값 정규화 (§5-1, §5-3).
extends RefCounted

const Options := preload("res://scripts/core/options.gd")

const LAYERS: Array[String] = ["body", "pattern", "color", "white", "eye"]


## 잘못되거나 빠진 값을 기본값으로 채운 새 Dictionary를 돌려줌. 빈 {}를 넣으면 기본 고양이.
static func normalize(cat: Dictionary, options: Dictionary, personalities: Array) -> Dictionary:
	var layers: Dictionary = options.get("layers", {})
	var out := {}
	out["name"] = clean_name(str(cat.get("name", "")), int(options.get("nameMaxLength", 6)))
	for layer in LAYERS:
		out[layer] = Options.pick(Options.layer_options(layers, layer), cat.get(layer))
	var marks: Dictionary = options.get("marks", {})
	out["marks"] = Options.filter_multi(marks.get("options", []), cat.get("marks", []), int(options.get("maxMarks", 2)))
	out["personality"] = Options.pick(personalities, cat.get("personality"))
	if cat.has("title"):
		out["title"] = cat["title"]
	return out


static func clean_name(raw: String, max_len: int) -> String:
	return raw.strip_edges().left(max_len)


## 생성 완료 가능한지 (이름 필수).
static func is_complete(cat: Dictionary) -> bool:
	return not str(cat.get("name", "")).is_empty()


## 현재 무늬가 털색을 쓰는지. 삼색은 털색 선택 비활성.
static func uses_color(cat: Dictionary, options: Dictionary) -> bool:
	var pattern := Options.find(Options.layer_options(options.get("layers", {}), "pattern"), cat.get("pattern"))
	return bool(pattern.get("usesColor", true))


## 프리셋 적용: 외형 레이어·마크만 덮어씀. 이름·성격은 유지.
static func apply_preset(cat: Dictionary, preset: Dictionary) -> Dictionary:
	var out := cat.duplicate(true)
	var look: Dictionary = preset.get("cat", {})
	for k in look:
		out[k] = look[k].duplicate(true) if look[k] is Array else look[k]
	return out
