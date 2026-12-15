extends "res://tests/test_case.gd"
## 일상 요소 (§12): 이벤트(주말·감기·대청소), 집사 일기, 보물 완성도.

const Events := preload("res://scripts/core/events.gd")
const Diary := preload("res://scripts/core/diary.gd")
const Quests := preload("res://scripts/core/quests.gd")
const DayRun := preload("res://scripts/core/day_run.gd")
const DayData := preload("res://scripts/core/day_data.gd")
const SaveData := preload("res://scripts/core/save_data.gd")
const ItemArt := preload("res://scripts/art/item_art.gd")

var data := DayData.load_all()


func _save(day: int) -> Dictionary:
	var cat := {"name": "나비", "body": "short_slim", "pattern": "solid", "color": "black", "white": "none",
		"eye": "yellow", "marks": [], "personality": "cuddly", "title": "korean_shorthair"}
	var butler := {"name": "", "job": "jobseeker", "hair": "short", "hairColor": "black", "skin": 0, "outfitColor": "gray", "accessories": []}
	var s := SaveData.create_new(cat, butler, data["jobs"], data["config"], "2026-12-14T00:00:00+09:00", "2026-12-14")
	s["progress"]["day"] = day
	return s


## id 이벤트만 꼭 나오게 ("" 이면 아무 이벤트 없음).
func _only(id: String) -> Dictionary:
	var d := data.duplicate()
	d["events"] = []
	for e in data["events"]:
		if e["id"] == id:
			var c: Dictionary = e.duplicate(true)
			c["condition"] = {}
			d["events"].append(c)
	return d


func _run(day: int, d: Dictionary, seed_v := 3) -> DayRun:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var r := DayRun.new(_save(day), d, rng)
	r.begin_morning()
	return r


func test_event_data_refs() -> void:
	assert_true(data["events"].size() >= 3)
	var actions: Array = data["actions"].map(func(a: Dictionary) -> String: return a["id"])
	for e in data["events"]:
		assert_true(not e.get("morning", []).is_empty(), "%s 아침 대사" % e["id"])
		for a in e.get("nightActions", []):
			assert_true(actions.has(a), "%s 밤 행동 %s" % [e["id"], a])
		for q in e.get("quests", []):
			if q["goal"]["kind"] == "minigame":
				assert_true(data["minigames"].has(q["goal"]["minigame"]), "미니게임 %s" % q["goal"]["minigame"])


func test_weekend_stays_home() -> void:
	for day in [20, 21]:
		for seed_v in range(1, 60):
			var r := _run(day, data, seed_v)
			assert_eq(r.event.get("id", ""), "weekend_play")
			assert_eq(r.daytime(), "home")
			assert_eq(r.quests[0]["type"], "event")
			for q in r.quests:
				assert_true(str(q["goal"]["kind"]) in Quests.HOME_KINDS, "집에서 할 수 있는 의뢰만: %s" % q["id"])
	for seed_v in range(1, 30):
		assert_true(_run(17, data, seed_v).event.get("id", "") != "weekend_play", "평일엔 주말 이벤트 없음")


func test_no_event_in_story() -> void:
	for day in [3, 6, 7, 10]:
		assert_true(_run(day, _only("butler_cold")).event.is_empty(), "%d일차 (챕터 1)" % day)


func test_play_result() -> void:
	var r := _run(20, data)
	var id := str(r.quests[0]["goal"]["minigame"])
	var bond := int(r.stats["bond"])
	r.apply_timing(id, 5, data["minigames"][id])
	assert_eq(int(r.stats["bond"]), mini(100, bond + 6), "성공")
	var laser: Dictionary = data["minigames"]["laser"]
	r = _run(20, data)
	bond = int(r.stats["bond"])
	r.apply_timing("laser", 0, laser)
	assert_eq(int(r.stats["bond"]), mini(100, bond + 3), "져도 같이 논 만큼")


func test_cold_opens_stay_by() -> void:
	assert_true(not _run(18, _only("")).action_available("stay_by"), "평소엔 없음")
	var r := _run(18, _only("butler_cold"))
	assert_true(r.action_available("stay_by"), "감기 날엔 곁에 있기")
	r.do_action("stay_by")
	assert_true(r.quests[0]["state"]["done"])
	assert_true(r.diary_tags().has("night:stay_by") and r.diary_tags().has("event:butler_cold"))


func test_cleaning_finds_treasure() -> void:
	var d := _only("cleaning_day")
	var r := _run(18, d)
	assert_true(r.found_treasure != "" and r.found_treasure != "bell", "새 보물 (희귀 빼고)")
	assert_true(r.commit()["collection"]["treasures"].has(r.found_treasure), "저장")
	var s := _save(18)
	s["collection"]["treasures"] = Events.missing_treasures(data["items"], [])
	r = DayRun.new(s, d, RandomNumberGenerator.new())
	r.begin_morning()
	assert_eq(r.found_treasure, "")
	assert_eq(r.coins_earned, 8, "다 모았으면 코인")


func test_event_cooldown() -> void:
	var s := _run(18, _only("butler_cold")).commit()
	assert_eq(int(s["events"]["butler_cold"]), 28)
	assert_true(DayRun.new(s, _only("butler_cold"), RandomNumberGenerator.new()).event.is_empty(), "바로 다음 날엔 안 나옴")


func test_treasure_progress() -> void:
	assert_eq(Events.treasure_progress(data["items"], []), {"have": 0, "total": 10, "percent": 0})
	assert_eq(Events.treasure_progress(data["items"], ["bell", "bottlecap", "fish"])["percent"], 20)
	for i in data["items"]:
		if i.get("treasure", false):
			assert_true(ItemArt.ICONS.has(i["id"]), "그림 %s" % i["id"])
	var r := _run(18, _only(""))
	for i in data["items"]:
		if i.get("treasure", false):
			r.treasures.append(i["id"])
	assert_true(r.commit()["collection"]["titles"].has("보물 수집가"), "완성 칭호")


func test_diary() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var rules: Array = data["diary"]["rules"]
	var line := Diary.pick([{"when": ["a"], "lines": ["x"]}, {"when": ["b"], "lines": ["y"]}], ["b"], [], rng)
	assert_eq(line, "y", "맞는 태그만")
	assert_true(Diary.pick(rules, ["always"], [], rng) != "")
	# 매일 다른 줄, 저장에 남음
	var s := _save(15)
	var prev := ""
	for i in 12:
		rng.seed = 7
		var r := DayRun.new(s, _only(""), rng)
		r.do_action("kneading")
		var shown := r.diary_line()
		assert_eq(r.diary_line(), shown, "다시 봐도 같은 줄")
		s = r.commit()
		assert_eq(s["diary"][-1]["text"], shown, "결산에서 본 줄이 저장됨")
		assert_true(shown != prev, "어제와 다른 줄: %s" % shown)
		prev = shown
	assert_eq(s["diary"].size(), 12)
