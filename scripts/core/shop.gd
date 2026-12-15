## 상점 업그레이드 (§10-3). 삼색이 할매 의뢰(4일차)로 열림 (shop.openFlag). 순수 함수. save 의 coins·upgrades 를 다룸.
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


## 다음 단계 가격. shop.discountFlag 플래그가 있으면 할인 (병뚜껑 의뢰 보상, §11-9 #11).
static func price(save: Dictionary, item: Dictionary, shop: Dictionary = {}) -> int:
	var nx := next_level(save, item)
	if nx.is_empty():
		return 0
	var p := int(nx["price"])
	if save.get("flags", {}).get(str(shop.get("discountFlag", "shop_discount")), false):
		p = roundi(p * float(shop.get("discount", 1.0)))
	return p


static func can_buy(save: Dictionary, item: Dictionary, shop: Dictionary = {}) -> bool:
	var nx := next_level(save, item)
	return not nx.is_empty() and int(save.get("coins", 0)) >= price(save, item, shop)


## 사면 save 를 직접 바꾸고 true.
static func buy(save: Dictionary, item: Dictionary, shop: Dictionary = {}) -> bool:
	if not can_buy(save, item, shop):
		return false
	var nx := next_level(save, item)
	save["coins"] = int(save["coins"]) - price(save, item, shop)
	if save.has("flags"):
		save["flags"].erase(str(shop.get("discountFlag", "shop_discount")))
	if not save.has("upgrades"):
		save["upgrades"] = {}
	save["upgrades"][item["field"]] = int(nx["value"])
	return true


static func is_open(save: Dictionary, shop: Dictionary) -> bool:
	return not shop.has("openFlag") or save.get("flags", {}).get(str(shop["openFlag"]), false)
