## 상점 업그레이드 (§10-3). 순수 함수. save 의 coins·upgrades 를 다룸.
extends RefCounted


## 현재 단계(0 = 아직 안 삼). upgrades[field] 값이 levels 의 몇 번째 value 까지 왔는지로 셈.
static func level(save: Dictionary, item: Dictionary) -> int:
	var cur: Variant = save.get("upgrades", {}).get(item["field"])
	var lv := 0
	for i in item.get("levels", []).size():
		if cur != null and int(cur) >= int(item["levels"][i]["value"]):
			lv = i + 1
	return lv


## 다음 단계 정의. 다 샀으면 {}.
static func next_level(save: Dictionary, item: Dictionary) -> Dictionary:
	var lv := level(save, item)
	var levels: Array = item.get("levels", [])
	return levels[lv] if lv < levels.size() else {}


static func can_buy(save: Dictionary, item: Dictionary) -> bool:
	var nx := next_level(save, item)
	return not nx.is_empty() and int(save.get("coins", 0)) >= int(nx["price"])


## 사면 save 를 직접 바꾸고 true.
static func buy(save: Dictionary, item: Dictionary) -> bool:
	if not can_buy(save, item):
		return false
	var nx := next_level(save, item)
	save["coins"] = int(save["coins"]) - int(nx["price"])
	if not save.has("upgrades"):
		save["upgrades"] = {}
	save["upgrades"][item["field"]] = int(nx["value"])
	return true
