## 퀘스트 시스템 (§11): 그날 의뢰 고르기, 진행 이벤트, 보상, 실패·재도전, 랜덤 풀.
extends "res://tests/test_case.gd"

const Quests := preload("res://scripts/core/quests.gd")
const Shop := preload("res://scripts/core/shop.gd")
const DayRun := preload("res://scripts/core/day_run.gd")
const DayData := preload("res://scripts/core/day_data.gd")
const SaveData := preload("res://scripts/core/save_data.gd")

var data := DayData.load_all()


func _save(day: int, personality: String = "cuddly") -> Dictionary:
	var cat := {"name": "나비", "body": "short_slim", "pattern": "solid", "color": "black", "white": "none",
		"eye": "yellow", "marks": [], "personality": personality, "title": "korean_shorthair"}
	var butler := {"name": "", "job": "jobseeker", "hair": "short", "hairColor": "black", "skin": 0, "outfitColor": "gray", "accessories": []}
	var s := SaveData.create_new(cat, butler, data["jobs"], data["config"], "2026-12-14T00:00:00+09:00", "2026-12-14")
	s["progress"]["day"] = day
	return s


func _run(s: Dictionary, seed_v: int = 1) -> RefCounted:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	return DayRun.new(s, data, rng)


func _ids(run: RefCounted) -> Array:
	return run.quests.map(func(q: Dictionary) -> String: return str(q["id"]))


func _q(run: RefCounted, id: String) -> Dictionary:
	for q in run.quests:
		if q["id"] == id:
			return q
	return {}


func test_weekday() -> void:
	assert_eq(Quests.weekday(1, "mon"), "mon")
	assert_eq(Quests.weekday(6, "mon"), "sat", "6·7일차 주말")
	assert_eq(Quests.weekday(8, "mon"), "mon")


func test_conditions() -> void:
	var ctx := {"day": 3, "weather": "rain", "flags": {"shop_open": true}, "stats": {"life": 30}, "weekday": "wed",
		"collected": ["kongi"], "strays": [{"id": "kongi"}, {"id": "bori"}]}
	assert_true(Quests.cond_ok({"weather": "rain", "flag": "shop_open"}, ctx))
	assert_true(not Quests.cond_ok({"notWeather": "rain"}, ctx))
	assert_true(Quests.cond_ok({"statMax": {"life": 40}}, ctx))
	assert_true(not Quests.cond_ok({"statMax": {"life": 20}}, ctx))
	assert_true(not Quests.cond_ok({"notFlag": "shop_open"}, ctx))
	assert_true(Quests.cond_ok({"uncollected": true}, ctx), "보리가 아직 미등록")
	ctx["collected"] = ["kongi", "bori"]
	assert_true(not Quests.cond_ok({"uncollected": true}, ctx))


func test_template_instance() -> void:
	var def: Dictionary = data["quests"]["pool"].filter(func(d: Dictionary) -> bool: return d["id"] == "pool_lost_item")[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var q := Quests.instance(def, {}, rng)
	var target := str(q["goal"]["item"])
	assert_true(["key", "glove", "earphone", "kid_shoe"].has(target), "대상 채움: %s" % target)
	assert_eq(q["id"], "pool_lost_item:" + target)
	assert_eq(q["base"], "pool_lost_item")
	assert_true(not str(q["title"]).contains("{"), "제목 채움")


func test_day_list_and_pool() -> void:
	assert_eq(_ids(_run(_save(1))), ["ch1_d1_main"], "1일차 튜토리얼은 메인만")
	assert_eq(_ids(_run(_save(2))), ["ch1_d2_main", "ch1_d2_sub"], "풀은 3일차부터")
	var d8 := _run(_save(8))
	assert_eq(d8.quests.size(), 3, "메인 + 서브 + 랜덤 1")
	assert_true(str(d8.quests[2]["base"]).begins_with("pool_"))
	assert_eq(_run(_save(14)).quests.size(), 1, "마지막 날은 배달만")
	for d in range(3, 14):
		var r := _run(_save(d), d)
		var load := 0
		for q in r.quests:
			load += Quests.mouth_load(q)
		assert_true(load <= r.mouth_slots() or r.quests.size() == 2, "%d일차 입 슬롯 초과: %d" % [d, load])
	# 쿨다운 중이면 안 나옴
	var s := _save(8)
	s["quests"] = {"cooldown": {}}
	for d in data["quests"]["pool"]:
		s["quests"]["cooldown"][d["id"]] = 20
	assert_eq(_run(s).quests.size(), 2, "풀 전부 쿨다운")


func test_slot_delivery_and_reward() -> void:
	var run := _run(_save(1))
	run.pick("fish", "fishshop")
	assert_true(not _q(run, "ch1_d1_main")["state"]["done"], "아직 책상에 안 둠")
	run.place("desk", "fish")
	run.resolve_evening()
	assert_true(_q(run, "ch1_d1_main")["state"]["done"])
	assert_eq(_q(run, "ch1_d1_main")["gained"]["deltas"], {"life": 4})
	assert_eq(run.pop_quest_news().size(), 1)
	assert_eq(run.pop_quest_news(), [], "한 번만 꺼냄")


func test_npc_talk_and_reward_mul() -> void:
	var run := _run(_save(2, "boss"))
	assert_eq(Quests.npcs_at(run.quests, "alley"), ["cheese_boss"])
	assert_eq(Quests.npcs_at(run.quests, "store"), ["kkamangi"])
	var r: Dictionary = run.talk("kkamangi")
	assert_eq(r["completed"].size(), 1)
	assert_eq(run.coins_earned, 7, "5 × 대장 기질 1.3 반올림")
	assert_eq(run.rep.get("kkamangi", 0), 1)
	assert_true(run.collected_cats.has("kkamangi"))
	var chat: Dictionary = run.talk("cheese_boss")
	assert_eq(chat["completed"], [])
	assert_true(not chat["lines"].is_empty(), "의뢰 설명 대사")
	run.pick("flyer_job", "board")
	run.place("pillow", "flyer_job")
	run.resolve_evening()
	var s: Dictionary = run.commit()
	assert_true(s["flags"].get("cheese_boss_trust", false))
	assert_eq(s["npcRep"], {"kkamangi": 1, "cheese_boss": 1})
	assert_true(s["quests"]["done"].has("ch1_d2_main") and s["quests"]["done"].has("ch1_d2_sub"))
	assert_true(s["collection"]["cats"].has("cheese_boss"))


func test_deliver_to_npc_opens_shop() -> void:
	var run := _run(_save(4))
	for i in 3:
		run.pick("bottlecap", "alley")
	var r: Dictionary = run.talk("calico_granny")
	assert_eq(r["completed"].size(), 1)
	assert_true(not run.carried.has("bottlecap"), "병뚜껑을 드림")
	var s: Dictionary = run.commit()
	var shop: Dictionary = data["shop"]
	assert_true(not Shop.is_open(_save(4), shop), "처음엔 닫힘")
	assert_true(Shop.is_open(s, shop), "할매 의뢰 후 열림")


func test_give_item_escort_kongi() -> void:
	var run := _run(_save(5))
	var r: Dictionary = run.talk("kongi")
	assert_eq(r["gave"].size(), 1)
	assert_true(run.carried.has("kongi"), "콩이를 물었다")
	run.arrive("board", true)
	assert_true(run.carried.has("kongi"), "다른 곳은 아님")
	run.arrive("store", true)
	assert_true(not run.carried.has("kongi"))
	assert_true(run.collected_cats.has("kongi"))


func test_start_item_and_fail_loses_treasure() -> void:
	var s := _save(7)
	s["inventory"] = ["bottlecap", "fish", "bottlecap"]
	var run := _run(s)
	run.begin_explore()
	assert_eq(run.carried, ["treasure_box"], "보물 상자 물고 나감")
	var out: Dictionary = run.commit()
	assert_eq(out["inventory"], ["fish"], "못 숨기면 병뚜껑을 버림, 의뢰 물건은 사라짐")
	assert_eq(out["quests"]["active"], [], "7일차는 재도전 없음")

	var run2 := _run(s)
	run2.begin_explore()
	run2.arrive("rooftop", true)
	assert_true(run2.flags.get("treasure_safe", false))
	assert_eq(run2.commit()["inventory"], ["bottlecap", "fish", "bottlecap"])


func test_main_fail_retry_once() -> void:
	var out: Dictionary = _run(_save(1)).commit()
	assert_eq(out["quests"]["active"].size(), 1, "메인 실패 → 다음 날 재도전")
	assert_eq(out["pending"].get("mental", 0), -5, "실패 페널티")
	var run2 := _run(out)
	assert_eq(_ids(run2)[0], "ch1_d1_main", "어제 의뢰가 먼저")
	assert_true(run2.quests[0].get("retry", false))
	var out2: Dictionary = run2.commit()
	assert_true(not out2["quests"]["active"].any(func(q: Dictionary) -> bool: return q["id"] == "ch1_d1_main"), "재도전은 한 번만")


func test_care_and_sneak_and_choice() -> void:
	var run := _run(_save(4))
	run.do_action("cheer")
	assert_true(not _q(run, "ch1_d4_main")["state"]["done"])
	run.do_action("cheer")
	assert_true(_q(run, "ch1_d4_main")["state"]["done"], "응원 2번 (성공 여부 상관없음)")

	var r11 := _run(_save(11))
	assert_almost(Quests.dog_chance_at(r11.quests, "alley"), 1.0)
	r11.arrive("alley", false)
	assert_true(not _q(r11, "ch1_d11_sub")["state"]["done"], "들키면 실패")
	r11.arrive("alley", true)
	assert_true(r11.flags.get("alley_safe", false))

	var r9 := _run(_save(9))
	r9.choose("guard")
	assert_true(_q(r9, "ch1_d9_main")["state"]["done"])


func test_minigames() -> void:
	var run := _run(_save(6))
	assert_eq(run.next_minigame(), "hunt")
	var r: Dictionary = run.apply_timing("hunt", 2, data["minigames"]["hunt"])
	assert_true(not r["success"], "5번 중 3번 필요")
	assert_eq(run.next_minigame(), "", "실패해도 다시 안 함")
	var run2 := _run(_save(6))
	run2.apply_timing("hunt", 3, data["minigames"]["hunt"])
	assert_eq(_q(run2, "ch1_d6_main")["gained"]["deltas"], {"bond": 6})

	var r14 := _run(_save(14))
	r14.apply_delivery(false, data["minigames"]["delivery"])
	assert_true(r14.quests[0]["state"]["failed"], "배달 실패")


func test_shop_discount() -> void:
	var s := _save(5)
	s["coins"] = 100
	s["flags"]["shop_discount"] = true
	var jump: Dictionary = data["shop"]["items"][0]
	assert_eq(Shop.price(s, jump, data["shop"]), 12, "15 × 0.8")
	assert_true(Shop.buy(s, jump, data["shop"]))
	assert_eq(s["coins"], 88)
	assert_true(not s["flags"].has("shop_discount"), "할인은 한 번")


func test_all_quest_items_and_npcs_exist() -> void:
	var map: Dictionary = data["map"]
	var spot_ids: Array = []
	for p in map["places"]:
		for sp in p.get("spots", []):
			spot_ids.append("%s.%s" % [p["id"], sp["id"]])
	var npc_ids: Array = data["npcs"].map(func(n: Dictionary) -> String: return str(n["id"]))
	for q in data["quests"]["main"] + data["quests"]["pool"]:
		var g: Dictionary = q["goal"]
		var item := str(g.get("item", ""))
		if item != "" and not item.contains("{"):
			assert_true(data["items"].any(func(i: Dictionary) -> bool: return i["id"] == item), "%s 아이템 %s" % [q["id"], item])
		for s in g.get("spawn", []):
			assert_true(s["spot"] == "any" or spot_ids.has(s["spot"]), "%s 스폰 위치 %s" % [q["id"], s["spot"]])
		for n in q.get("npcs", []):
			assert_true(str(n["id"]).contains("{") or npc_ids.has(n["id"]), "%s NPC %s" % [q["id"], n["id"]])
		if str(g.get("npc", "")) != "" and not str(g["npc"]).contains("{"):
			assert_true(npc_ids.has(g["npc"]), "%s 대상 %s" % [q["id"], g["npc"]])


func test_drop_item_from_mouth() -> void:
	# 4일차 병뚜껑 3개: 하나 내려놓으면 모은 수가 줄어듦
	var run := _run(_save(4))
	var q := {}
	for x in run.quests:
		if str(x["goal"].get("item", "")) == "bottlecap":
			q = x
	assert_true(not q.is_empty(), "병뚜껑 의뢰")
	for i in 3:
		run.pick("bottlecap", "store")
	assert_eq(run.pick("bottlecap", "store"), "full", "입 꽉 참")
	var r: Dictionary = run.drop_at(0)
	assert_eq(r["id"], "bottlecap")
	assert_eq(run.carried.size(), 2, "한 칸 비움")
	assert_eq(int(q["state"]["count"]), 2, "모은 수 되돌림")
	assert_eq(run.drop_at(5), {}, "없는 칸")
	# 5일차 콩이: 내려놓으면 콩이 자리로 돌아가고 다시 말 걸면 또 받음
	var run2 := _run(_save(5))
	run2.talk("kongi")
	var r2: Dictionary = run2.drop_at(run2.carried.find("kongi"))
	assert_true(r2["returned"], "콩이는 원래 자리로")
	assert_eq(run2.talk("kongi")["gave"].size(), 1, "다시 받음")
