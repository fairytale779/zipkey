## 옵션 목록({ "id", "name", ... } 배열) 다루는 공용 함수.
extends RefCounted


static func ids(list: Array) -> Array:
	var out := []
	for o in list:
		out.append(o.get("id"))
	return out


static func find(list: Array, id: Variant) -> Dictionary:
	for o in list:
		if o.get("id") == id:
			return o
	return {}


## 레이어 정의({ "label", "options" })에서 옵션 배열만.
static func layer_options(layers: Dictionary, layer: String) -> Array:
	var def: Dictionary = layers.get(layer, {})
	return def.get("options", [])


## value가 목록에 있으면 그대로, 없으면 첫 옵션.
static func pick(list: Array, value: Variant) -> Variant:
	var all := ids(list)
	if all.is_empty():
		return null
	return value if all.has(value) else all[0]


## 목록에서 current 기준 step만큼 순환 이동.
static func cycle(list: Array, current: Variant, step: int) -> Variant:
	var all := ids(list)
	if all.is_empty():
		return current
	var i := all.find(current)
	if i < 0:
		return all[0] if step > 0 else all[-1]
	return all[posmod(i + step, all.size())]


## 유효한 id만, 중복 없이, 최대 limit개 (앞에서부터 유지).
static func filter_multi(list: Array, values: Variant, limit: int) -> Array:
	var all := ids(list)
	var out := []
	if not values is Array:
		return out
	for v in values:
		if all.has(v) and not out.has(v) and out.size() < limit:
			out.append(v)
	return out
