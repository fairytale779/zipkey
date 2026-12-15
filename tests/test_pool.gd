extends "res://tests/test_case.gd"
## 랜덤 의뢰 풀 30개 (§11-9): 데이터 짝 맞는지, 전부 풀 수 있는지, 체인·희귀·조건.

const Quests := preload("res://scripts/core/quests.gd")
const DayRun := preload("res://scripts/core/day_run.gd")
const DayData := preload("res://scripts/core/day_data.gd")
const SaveData := preload("res://scripts/core/save_data.gd")
const ItemArt := preload("res://scripts/art/item_art.gd")

var data := DayData.load_all()


func _save(day := 16) -> Dictionary:
	var cat := {"name": "나비", "body": "short_slim", "pattern": "solid", "color": "black", "white": "none",
		"eye": "yellow", "marks": [], "personality": "cuddly", "title": "korean_shorthair"}
	var butler := {"name": "", "job": "jobseeker", "hair": "short", "hairColor": "black", "skin": 0, "outfitColor": "gray", "accessories": []}
	var s := SaveData.create_new(cat, butler, data["jobs"], data["config"], "2026-12-14T00:00:00+09:00", "2026-12-14")
	s["progress"]["day"] = day
	return s


func _rng(v: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = v
	return r


func _ids(list: Array) -> Dictionary:
	var out := {}
	for x in list:
		out[str(x["id"])] = x
	return out


func _places() -> Array:
	return data["map"]["places"].map(func(p: Dictionary) -> String: return p["id"])


func _pool() -> Array:
	return data["quests"]["pool"]


func test_pool_count() -> void:
	var numbers := _pool().filter(func(d: Dictionary) -> bool: return not d.has("chain")).size()
	assert_eq(numbers + 2, 30, "기획서 번호 30개 (체인 2개는 여러 편)")
	var chains := {}
	for d in _pool():
		if d.has("chain"):
			chains[d["chain"]] = int(chains.get(d["chain"], 0)) + 1
	assert_eq(chains, {"kkamangi_love": 5, "cheese_scar": 3})


func test_pool_data_refs() -> void:
	var items := _ids(data["items"])
	var npcs := _ids(data["npcs"])
	var actions := _ids(data["actions"])
	var places := _places()
	var spots := {}
	for p in data["map"]["places"]:
		for s in p.get("spots", []):
			spots["%s.%s" % [p["id"], s["id"]]] = true
	var seen := {}
	for d in _pool():
		var id := str(d["id"])
		assert_true(not seen.has(id), "id 중복 없음: " + id)
		seen[id] = true
		var g: Dictionary = d["goal"]
		for it in [g.get("item", "")] + d.get("reward", {}).get("items", []):
			if str(it) != "" and not str(it).contains("{"):
				assert_true(items.has(it), "%s 아이템 %s" % [id, it])
				assert_true(ItemArt.ICONS.has(it), "%s 그림 %s" % [id, it])
		for s in g.get("spawn", []):
			assert_true(s["spot"] == "any" or spots.has(s["spot"]), "%s 자리 %s" % [id, s["spot"]])
		for n in d.get("npcs", []):
			if not str(n["id"]).contains("{"):
				assert_true(npcs.has(n["id"]), "%s NPC %s" % [id, n["id"]])
			assert_true(n["place"] == "any" or places.has(n["place"]), "%s 장소 %s" % [id, n["place"]])
		var dest := str(g.get("deliverTo", ""))
		if dest.begins_with("place:"):
			assert_true(places.has(dest.trim_prefix("place:")), "%s 배달지 %s" % [id, dest])
		if dest.begins_with("npc:"):
			assert_true(d.get("npcs", []).any(func(n: Dictionary) -> bool: return "npc:" + str(n["id"]) == dest), "%s 받는 이 등장 %s" % [id, dest])
		if g["kind"] == "minigame":
			assert_true(data["minigames"].has(g["minigame"]), "%s 미니게임" % id)
		if g["kind"] == "care":
			assert_true(actions.has(g["action"]), "%s 밤 행동" % id)
		if d["condition"].has("after"):
			assert_true(seen.has(d["condition"]["after"]), "%s 앞 편이 먼저" % id)


## 모든 의뢰를 이벤트만으로 끝낼 수 있는지.
func test_every_pool_quest_solvable() -> void:
	var ctx := {"strays": [{"id": "bori", "name": "보리"}], "collected": []}
	for d in _pool():
		var q := Quests.instance(d, ctx, _rng(3), ["alley"])
		var g: Dictionary = q["goal"]
		var carried: Array = []
		var evs: Array = []
		if g.has("giveFrom"):
			evs.append({"type": "talk", "npc": g["giveFrom"]})
		for s in g.get("spawn", []):
			evs.append({"type": "pick", "item": g["item"]})
		var dest := str(g.get("deliverTo", ""))
		if dest.begins_with("place:"):
			evs.append({"type": "arrive", "place": dest.trim_prefix("place:"), "safe": true})
		elif dest.begins_with("npc:"):
			evs.append({"type": "talk", "npc": dest.trim_prefix("npc:")})
		elif dest.begins_with("slot:"):
			evs.append({"type": "slot", "slot": dest.trim_prefix("slot:"), "item": g["item"]})
		if g.has("place"):
			evs.append({"type": "arrive", "place": g["place"], "safe": true, "timeLeft": 5.0})
		if g.has("npc"):
			evs.append({"type": "talk", "npc": g["npc"]})
		if g.has("minigame"):
			evs.append({"type": "minigame", "id": g["minigame"], "success": true})
		if g.has("action"):
			for i in int(g.get("count", 1)):
				evs.append({"type": "care", "action": g["action"], "success": true})
		for ev in evs:
			if ev["type"] == "pick":
				carried.append(ev["item"])
			Quests.on_event([q], ev, carried, 3)
		assert_true(q["state"]["done"], "풀 수 있음: %s" % d["id"])
		assert_true(Quests.mouth_load(q) <= 3, "입 3칸 안: %s" % d["id"])


func test_new_conditions() -> void:
	assert_true(not Quests.cond_ok({"repMin": {"kkamangi": 1}}, {"rep": {}}))
	assert_true(Quests.cond_ok({"repMin": {"kkamangi": 1}}, {"rep": {"kkamangi": 1}}))
	assert_true(not Quests.cond_ok({"after": "chain_love1"}, {"done": []}))
	assert_true(Quests.cond_ok({"after": "chain_love1"}, {"done": ["chain_love1"]}))
	assert_true(Quests.cond_ok({"afterWeather": "rain"}, {"lastWeather": "rain"}))
	assert_true(not Quests.cond_ok({"afterWeather": "rain"}, {"lastWeather": "sunny"}))
	assert_true(not Quests.cond_ok({"dailyOnly": true}, {}))
	assert_true(not Quests.cond_ok({"chapterMin": 2}, {"chapter": 1}))


func _draw_many(ctx: Dictionary, n: int, cfg_extra := {}) -> Dictionary:
	var cfg: Dictionary = data["config"]["quests"].duplicate()
	cfg["daily"] = true
	cfg.merge(cfg_extra, true)
	var counts := {}
	var rng := _rng(77)
	for i in n:
		for q in Quests.todays([], {"main": [], "pool": _pool()}, ctx, cfg, {}, 14, rng, _places()):
			counts[q["base"]] = int(counts.get(q["base"], 0)) + 1
	return counts


func test_chain_order() -> void:
	var ctx := {"day": 20, "weather": "cloudy", "weekday": "tue", "rep": {"kkamangi": 1}, "flags": {}, "stats": {}, "daily": true, "done": []}
	var c := _draw_many(ctx, 60)
	assert_true(c.has("chain_love1") and not c.has("chain_love2") and not c.has("chain_scar1"), "1편만: %s" % [c])
	ctx["done"] = ["chain_love1"]
	c = _draw_many(ctx, 60)
	assert_true(c.has("chain_love2") and not c.has("chain_love1") and not c.has("chain_love3"), "끝낸 편은 다시 안 나오고 2편: %s" % [c])


func test_rare_chance() -> void:
	var ctx := {"day": 20, "weather": "cloudy", "weekday": "tue", "rep": {}, "flags": {}, "stats": {}, "daily": true, "done": []}
	var n := 3000
	var r := float(_draw_many(ctx, n).get("pool_rare_bell", 0)) / n
	assert_true(r > 0.015 and r < 0.045, "희귀 약 3%%: %.3f" % r)
	ctx["flags"] = {"rare_hint": true}
	r = float(_draw_many(ctx, 1000).get("pool_rare_bell", 0)) / 1000.0
	assert_true(r > 0.4 and r < 0.6, "집회 힌트 다음: %.3f" % r)


func test_rewards_saved() -> void:
	var run := DayRun.new(_save(), data, _rng(5))
	var by_id := _ids(_pool())
	run.flags["rare_hint"] = true
	run.quests = []
	for id in ["pool_parcel", "chain_love5", "pool_rare_bell"]:
		run.quests.append(Quests.instance(by_id[id], {}, _rng(1), ["alley"]))
	run.carried = ["parcel_box"]
	run.arrive("home", true)
	run.arrive("rooftop", true)
	run.quest_event({"type": "pick", "item": "bell"})
	assert_eq(run.coins_earned, 50, "고백 20 + 방울 30")
	assert_true(not run.flags.has("rare_hint"), "힌트 소모")
	var s := run.commit()
	assert_true(s["home"]["owned"].has("hidey"), "꾸미기 아이템 받음")
	assert_true(s["collection"]["titles"].has("사랑의 큐피드"), "칭호")
	assert_eq(s["progress"]["lastWeather"], run.weather())
	var run2 := DayRun.new(s, data, _rng(5))
	run2.quests = [Quests.instance(by_id["pool_parcel"], {}, _rng(1), ["alley"])]
	run2.carried = ["parcel_box"]
	run2.arrive("home", true)
	assert_eq(run2.coins_earned, 10, "이미 있으면 코인")


func test_anniversary() -> void:
	var s := _save()
	s["metDate"] = "2025-12-14"
	s["clock"] = {"month": 12, "date": "2026-12-14"}
	assert_true(DayRun.new(s, data, _rng(1)).is_anniversary())
	s["clock"]["date"] = "2026-12-15"
	assert_true(not DayRun.new(s, data, _rng(1)).is_anniversary())


func test_closing_sale_timing() -> void:
	var by_id := _ids(_pool())
	var run := DayRun.new(_save(), data, _rng(5))
	run.quests = [Quests.instance(by_id["pool_closing_sale"], {}, _rng(1), [])]
	run.carried = []
	run.arrive("fishshop", true, 60.0)
	assert_true(not run.quests[0]["state"]["done"], "너무 이름")
	run.arrive("fishshop", true, 12.0)
	assert_true(run.quests[0]["state"]["done"], "마감 직전")
	assert_eq(run.carried, ["fish", "fish"])


## 같이 뽑힌 의뢰는 다 할 수 있는 조합이어야 함.
func test_no_clashes_in_draw() -> void:
	var cfg: Dictionary = data["config"]["quests"].duplicate()
	cfg["daily"] = true
	var rng := _rng(9)
	var weathers := ["sunny", "cloudy", "rain", "snow", "heat"]
	var multi := 0
	for i in 1500:
		var ctx := {"day": 20, "weather": weathers[i % 5], "weekday": ["fri", "wed", "mon"][i % 3], "rep": {"kkamangi": 1, "cheese_boss": 3, "kongi": 2},
			"flags": {"daily_fish": true, "shop_open": true}, "stats": {"life": 20, "love": 30}, "daily": true, "mouth": 3,
			"done": ["chain_love1", "chain_love2", "chain_love3", "chain_scar1"].slice(0, i % 5), "lastWeather": "rain",
			"strays": [{"id": "bori", "name": "보리"}], "collected": []}
		var list := Quests.todays([], {"main": [], "pool": _pool()}, ctx, cfg, {}, 14, rng, _places())
		if list.size() > 1:
			multi += 1
		for k in list.size():
			var others := list.duplicate()
			others.remove_at(k)
			if Quests.clashes(list[k], others, 3):
				assert_true(false, "부딪힘: %s" % [list.map(func(q: Dictionary) -> String: return q["id"])])
				return
	assert_true(multi > 1000, "여러 개 뽑힘: %d" % multi)


## 의뢰에 필요한 장소가 그 날씨에 열려 있는지 (회사는 배달 날만, 옥상은 비 오면 닫힘).
func test_quest_places_open() -> void:
	var by_id := _ids(data["map"]["places"])
	for d in _pool():
		var g: Dictionary = d["goal"]
		var need: Array = [str(g.get("place", "")), str(g.get("deliverTo", "")).trim_prefix("place:")]
		for s in g.get("spawn", []):
			need.append(str(s["spot"]).get_slice(".", 0))
		for n in d.get("npcs", []):
			need.append(str(n["place"]))
		var c: Dictionary = d["condition"]
		var can_rain: bool = str(c.get("weather", "rain")) == "rain" and c.get("notWeather", "") != "rain"
		for pl in need:
			if not by_id.has(pl):
				continue
			assert_true(not by_id[pl].get("deliveryOnly", false), "%s: %s 는 평소에 못 감" % [d["id"], pl])
			assert_true(not (can_rain and by_id[pl].get("outdoor", false)), "%s: 비 오면 %s 닫힘" % [d["id"], pl])


## 점프력이 모자라 못 닿는 자리에 물건이 놓이는 의뢰는 안 나옴.
func test_unreachable_spawn_is_skipped() -> void:
	var d := preload("res://scripts/core/day_data.gd").load_all()
	var s := {"progress": {"chapter": 1, "day": 5}, "stats": {}, "cat": {}, "upgrades": {"jump": 2}}
	var rng := RandomNumberGenerator.new()
	var DR := preload("res://scripts/core/day_run.gd")
	var scar: Dictionary = d["quests"]["pool"].filter(func(q: Dictionary) -> bool: return q["id"] == "chain_scar2")[0]
	assert_true(not DR.new(s, d, rng).reachable(scar), "지붕 위는 3단계부터")
	s["upgrades"]["jump"] = 3
	assert_true(DR.new(s, d, rng).reachable(scar))
