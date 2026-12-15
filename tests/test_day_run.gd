## M2 하루 루프 계산 (§4 스탯·유도·반복 페널티, §7~§10).
extends "res://tests/test_case.gd"

const Stats := preload("res://scripts/core/stats.gd")
const Spawns := preload("res://scripts/core/spawns.gd")
const Town := preload("res://scripts/core/town.gd")
const DayRun := preload("res://scripts/core/day_run.gd")
const DayData := preload("res://scripts/core/day_data.gd")
const SaveData := preload("res://scripts/core/save_data.gd")
const Text := preload("res://scripts/core/text.gd")

var data := DayData.load_all()


func _save(personality: String = "active", job: String = "jobseeker") -> Dictionary:
	var cat := {"name": "나비", "body": "short_slim", "pattern": "solid", "color": "black", "white": "none",
		"eye": "yellow", "marks": [], "personality": personality, "title": "korean_shorthair"}
	var butler := {"name": "", "job": job, "hair": "short", "hairColor": "black", "skin": 0, "outfitColor": "gray", "accessories": []}
	return SaveData.create_new(cat, butler, data["jobs"], data["config"], "2026-12-14T00:00:00+09:00", "2026-12-14")


func _run(personality: String = "active", seed_v: int = 1, save: Dictionary = {}) -> RefCounted:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	return DayRun.new(save if not save.is_empty() else _save(personality), data, rng)


# ---- Stats ----

func test_induction_formula() -> void:
	var c: Dictionary = data["config"]["induction"]
	assert_almost(Stats.induction_chance({"mental": 25, "bond": 30}, c), 0.54, 0.0001, "취준생 시작값")
	assert_almost(Stats.induction_chance({"mental": 0, "bond": 0}, c, -0.5), 0.10, 0.0001, "최소 0.10")
	assert_almost(Stats.induction_chance({"mental": 100, "bond": 100}, c), 0.95, 0.0001, "최대 0.95")
	assert_almost(Stats.induction_chance({"mental": 25, "bond": 30}, c, -0.05), 0.49, 0.0001, "대장 기질 -5%p")


func test_apply_clamps_and_rounds() -> void:
	var s := {"mental": 98, "work": 2}
	var applied := Stats.apply(s, {"mental": 6, "work": -5})
	assert_eq(s["mental"], 100, "100에서 멈춤")
	assert_eq(s["work"], 0, "0에서 멈춤")
	assert_eq(applied, {"mental": 2, "work": -2}, "실제 변화량")
	assert_eq(Stats.scaled(5, 0.5), 3, "2.5 → 3")
	assert_eq(Stats.scaled(-5, 1.5), -8, "-7.5 → -8")


func test_repeat_penalty() -> void:
	var c: Dictionary = data["config"]["repeatPenalty"]
	assert_almost(Stats.repeat_multiplier("kneading", [], [], c), 1.0)
	assert_almost(Stats.repeat_multiplier("kneading", ["kneading"], [], c), 0.5, 0.0001, "같은 날 2회째")
	assert_almost(Stats.repeat_multiplier("kneading", ["kneading", "kneading"], [], c), 0.25, 0.0001, "같은 날 3회째")
	assert_almost(Stats.repeat_multiplier("kneading", [], ["kneading"], c), 0.5, 0.0001, "직전 밤에도 함")
	assert_almost(Stats.repeat_multiplier("kneading", ["kneading"], ["kneading"], c), 0.25, 0.0001, "둘 다면 곱")


func test_mental_band() -> void:
	var b: Dictionary = data["config"]["night"]["mentalBands"]
	assert_eq(Stats.mental_band(30, b), "low")
	assert_eq(Stats.mental_band(31, b), "mid")
	assert_eq(Stats.mental_band(61, b), "high")


# ---- 탐험 ----

func test_spawns_fixed_and_count() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ids: Array = Town.spot_ids(data["map"])
	var n: int = ids.size()
	for i in 20:
		var list := Spawns.roll(data["spawns"], n, 1, rng, ids, [], {"daily_fish": true})
		assert_true(list.size() >= 6 and list.size() <= 8, "6~8개: %d" % list.size())
		assert_eq(list[0], {"item": "fish", "spawn": ids.find("fishshop.fish"), "hidden": false}, "매일 생선 (8일차 의뢰 뒤)")
		var used := {}
		for s in list:
			assert_true(not used.has(s["spawn"]), "스폰 지점 중복")
			used[s["spawn"]] = true


func test_mouth_slots_and_coin() -> void:
	var run := _run("active")
	assert_eq(run.mouth_slots(), 3)
	assert_eq(run.pick("coin"), "coin")
	assert_eq(run.coins_earned, 1)
	for i in 3:
		assert_eq(run.pick("fish"), "carried")
	assert_eq(run.pick("bug"), "full", "입이 꽉 참")
	assert_eq(_run("glutton").mouth_slots(), 2, "먹보 입 슬롯 -1")
	assert_almost(_run("active").move_speed(), 1.2, 0.001, "활발 +20%")
	assert_almost(_run("active").travel_sec(3.0), 2.5, 0.001, "길 3초 → 2.5초")


func test_drop_random() -> void:
	var run := _run()
	run.pick("fish")
	run.pick("bug")
	var d: String = run.drop_random()
	assert_true(d == "fish" or d == "bug")
	assert_eq(run.carried.size(), 1)


# ---- 저녁 ----

func test_place_and_evening_pillow_always_found() -> void:
	var run := _run("cuddly", 3)
	run.pick("flyer_job")
	run.pick("bottlecap")
	assert_true(run.place("pillow", "flyer_job"))
	assert_true(not run.place("desk", "coin"), "동전은 배치 불가")
	var res: Array = run.resolve_evening()
	assert_eq(res.size(), 1)
	assert_true(res[0]["found"], "베개 위는 100%")
	if res[0]["success"]:
		assert_eq(res[0]["deltas"], {"work": 10, "social": 3})
	else:
		assert_eq(res[0]["deltas"], {})
	assert_true(run.inventory.has("bottlecap"), "배치 안 한 건 보물 상자로")
	assert_true(run.treasures.has("bottlecap"), "병뚜껑 수집 등록")


func test_floor_find_rate_about_half() -> void:
	var found := 0
	for i in 400:
		var run := _run("cuddly", 1000 + i)
		run.pick("fish")
		run.place("floor", "fish")
		if run.resolve_evening()[0]["found"]:
			found += 1
		else:
			assert_true(run.inventory.has("fish"), "못 찾은 건 보물 상자로")
	assert_true(found > 160 and found < 240, "바닥 발견 ~50%%: %d/400" % found)


func test_glutton_fish_double_and_once_per_day() -> void:
	for i in 30:
		var run := _run("glutton", 50 + i)
		run.pick("fish")
		run.place("pillow", "fish")
		var r: Dictionary = run.resolve_evening()[0]
		if r["success"]:
			assert_eq(r["deltas"], {"life": 8}, "먹보 생선 2배")
			run.inventory.append("fish")
			var g: Dictionary = run.do_action("gift", "fish")
			assert_eq(g["deltas"], {}, "같은 날 같은 아이템은 1번만")
			return
	assert_true(false, "30번 시도에 유도 성공이 없음")


# ---- 밤 ----

func test_night_always_actions_with_cuddly() -> void:
	var run := _run("cuddly")
	assert_eq(run.ap_left(), 3, "취준생 행동력 3")
	var k: Dictionary = run.do_action("kneading")
	assert_eq(k["deltas"], {"mental": 9}, "꾹꾹이 6 × 애교쟁이 1.5")
	var k2: Dictionary = run.do_action("kneading")
	assert_eq(k2["deltas"], {"mental": 5}, "2회째 6 × 1.5 × 0.5 = 4.5 → 5")
	var p: Dictionary = run.do_action("purring")
	assert_eq(p["deltas"], {"mental": 6})
	assert_eq(run.next_day, {"mental": 3}, "골골송 다음 날 +2 × 1.5")
	assert_eq(run.ap_left(), 0)
	assert_eq(run.do_action("kneading"), {}, "행동력 없음")


func test_greet_only_first() -> void:
	var run := _run("active")
	assert_true(run.action_available("greet"))
	run.do_action("kneading")
	assert_true(not run.action_available("greet"), "귀가 직후에만")


func test_prissy_cute_penalty_and_last_night() -> void:
	var s := _save("prissy")
	s["history"]["lastNightActions"] = ["kneading"]
	var run := _run("prissy", 1, s)
	assert_eq(run.do_action("kneading")["deltas"], {"mental": 2}, "6 × 0.8 × 0.5 = 2.4 → 2")


func test_induction_action_success_rate() -> void:
	var ok := 0
	for i in 400:
		var run := _run("active", 500 + i)
		if run.do_action("cheer")["success"]:
			ok += 1
	# 멘탈 25, 친밀도 30 → 0.54
	assert_true(ok > 180 and ok < 250, "응원하기 성공 ~54%%: %d/400" % ok)


func test_gift_needs_inventory() -> void:
	var run := _run("active")
	assert_true(not run.action_available("gift"), "보물 상자가 비면 불가")
	run.inventory.append("coupon")
	var g: Dictionary = run.do_action("gift", "coupon")
	assert_eq(g["deltas"], {"life": 5}, "선물은 판정 없이 아이템 효과")
	assert_true(not run.inventory.has("coupon"))


func test_settlement_and_commit() -> void:
	var run := _run("cuddly")
	run.begin_morning()
	run.pick("coin")
	run.pick("coin")
	run.quests.clear()  # 1일차 의뢰 실패 페널티는 test_quests 에서
	run.do_action("keyboard")
	run.do_action("purring")
	run.end_night()
	var st: Dictionary = run.settlement()
	# 키보드: 멘탈 3×1.5=4.5→5, 작업 -5×1.5 → 0에서 멈춤, 친밀도 2×1.5=3 / 골골송: 멘탈 6
	assert_eq(st["deltas"]["mental"], 11)
	assert_eq(st["deltas"]["work"], 0)
	assert_eq(st["bond"], 3)
	assert_eq(st["coins"], 2)
	assert_eq(Text.fill(run.bond_hint(), {"butler": "집사"}), "집사가 웃었다")
	var s: Dictionary = run.commit()
	assert_eq(s["progress"]["day"], 2)
	assert_eq(s["stats"]["mental"], 36)
	assert_eq(s["coins"], 2)
	assert_eq(s["history"]["lastNightActions"], ["keyboard", "purring"])
	assert_eq(s["pending"], {"mental": 3})

	var rng := RandomNumberGenerator.new()
	var run2 := DayRun.new(s, data, rng)
	assert_eq(run2.begin_morning(), {"mental": 3}, "다음 날 아침 골골송 효과")
	assert_eq(run2.settlement()["deltas"]["mental"], 3, "아침 효과도 그날 결산에 포함")


func test_active_auto_zoomies() -> void:
	var hits := 0
	for i in 300:
		var run := _run("active", 9000 + i)
		var e: Dictionary = run.end_night()
		if e.get("autoZoomies", false):
			hits += 1
			assert_eq(e["deltas"], {"mental": -3})
	assert_true(hits > 35 and hits < 90, "활발 우다다 ~20%%: %d/300" % hits)


func test_reaction_lines_exist() -> void:
	var rng := RandomNumberGenerator.new()
	for a in data["actions"]:
		if a["judge"] == "item":
			continue
		for band in ["low", "mid", "high"]:
			assert_true(Text.reaction(data["reactions"], a["id"], true, band, rng) != "", "%s 성공 %s" % [a["id"], band])
			if a["judge"] == "induction":
				assert_true(Text.reaction(data["reactions"], a["id"], false, band, rng) != "", "%s 실패 %s" % [a["id"], band])


# ---- 동네 ----

func test_town_route_and_closed() -> void:
	var map: Dictionary = data["map"]
	var r := Town.route(map, "home", "store")
	assert_eq(r["path"], ["board", "fishshop", "store"])
	assert_almost(r["sec"], 6.0)
	assert_eq(Town.route(map, "home", "company", Town.closed_places(map, false, false)), {}, "회사는 배달 날만")
	var d := Town.route(map, "home", "company", Town.closed_places(map, false, true))
	assert_eq(d["path"], ["alley", "rooftop", "company"], "지붕 루트가 가장 빠름")
	assert_almost(d["sec"], 16.0)
	var rain := Town.closed_places(map, true, true)
	assert_eq(rain, ["rooftop"], "비 오면 옥상만 닫힘")
	assert_eq(Town.route(map, "home", "rooftop", rain), {})
	assert_eq(Town.route(map, "home", "company", rain)["path"], ["board", "fishshop", "store", "company"], "옥상 막히면 길로 돌아감")


func test_town_spots_and_reach() -> void:
	var map: Dictionary = data["map"]
	var ids := Town.spot_ids(map)
	assert_true(ids.has("board.board") and ids.has("store.table") and ids.has("fishshop.fish"), "고정 스폰 위치")
	var tree: Dictionary = Town.place(map, "rooftop")["spots"][7]
	assert_true(not Town.can_reach(tree, 1) and not Town.can_reach(tree, 2) and Town.can_reach(tree, 3))
