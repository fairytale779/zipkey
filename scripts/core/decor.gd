## 집 꾸미기. 순수 함수. save["home"] = {owned: [id], placed: {slot: id}}.
## decor: data/decor.json
extends RefCounted


static func item(decor: Dictionary, id: String) -> Dictionary:
	for it in decor.get("items", []):
		if it["id"] == id:
			return it
	return {}


static func items_for(decor: Dictionary, slot: String) -> Array:
	return decor.get("items", []).filter(func(it: Dictionary) -> bool: return it["slot"] == slot)


static func _home(save: Dictionary) -> Dictionary:
	if not save.has("home"):
		save["home"] = {"owned": [], "placed": {}}
	return save["home"]


static func is_owned(save: Dictionary, decor: Dictionary, id: String) -> bool:
	var it := item(decor, id)
	return not it.is_empty() and (it.get("default", false) or int(it.get("price", 0)) <= 0 or save.get("home", {}).get("owned", []).has(id))


## slot → 놓인 아이템 id (안 놓았으면 그 칸 기본값).
static func placed(save: Dictionary, decor: Dictionary) -> Dictionary:
	var out := {}
	var p: Dictionary = save.get("home", {}).get("placed", {})
	for sl in decor.get("slots", []):
		var sid := str(sl["id"])
		var id := str(p.get(sid, ""))
		if id == "" or not is_owned(save, decor, id) or item(decor, id).get("slot", "") != sid:
			id = ""
			for it in items_for(decor, sid):
				if it.get("default", false):
					id = str(it["id"])
					break
		out[sid] = id
	return out


## slot → 아이템 정의 (방 그림용).
static func resolved(save: Dictionary, decor: Dictionary) -> Dictionary:
	var out := {}
	var p := placed(save, decor)
	for sid in p:
		out[sid] = item(decor, p[sid])
	return out


## 가진 것만 놓을 수 있음.
static func place(save: Dictionary, decor: Dictionary, id: String) -> bool:
	if not is_owned(save, decor, id):
		return false
	_home(save)["placed"][str(item(decor, id)["slot"])] = id
	return true


## 사면 바로 놓음.
static func buy(save: Dictionary, decor: Dictionary, id: String) -> bool:
	var it := item(decor, id)
	if it.is_empty() or is_owned(save, decor, id):
		return false
	var price := int(it.get("price", 0))
	if int(save.get("coins", 0)) < price:
		return false
	save["coins"] = int(save.get("coins", 0)) - price
	_home(save)["owned"].append(id)
	return place(save, decor, id)
