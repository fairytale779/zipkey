## 직업별 이야기 묶음과 해금 (§4-1).
extends "res://tests/test_case.gd"

const DayData := preload("res://scripts/core/day_data.gd")
const DayRun := preload("res://scripts/core/day_run.gd")
const Profile := preload("res://scripts/core/profile.gd")
const SaveData := preload("res://scripts/core/save_data.gd")
const Story := preload("res://scripts/core/story.gd")
const Town := preload("res://scripts/core/town.gd")
const ItemArt := preload("res://scripts/art/item_art.gd")

var base := DayData.load_all()


func _ids(list: Array) -> Array:
	return list.map(func(x: Dictionary) -> String: return str(x["id"]))


func test_merge_by_id_and_when() -> void:
	var b := {"a": [{"id": "x", "n": 1, "t": {"p": 1, "q": 2}}, {"id": "y"}], "lines": ["1", "2"], "r": [{"when": ["k"], "weight": 3, "lines": ["old"]}]}
	var m: Dictionary = DayData.merge(b, {"a": [{"id": "x", "t": {"q": 9}}, {"id": "z"}], "lines": ["3"], "r": [{"when": ["k"], "lines": ["new"]}]})
	assert_eq(_ids(m["a"]), ["x", "y", "z"])
	assert_eq(m["a"][0], {"id": "x", "n": 1, "t": {"p": 1, "q": 9}})
	assert_eq(m["lines"], ["3"], "id 없는 목록은 통째로")
	assert_eq(m["r"], [{"when": ["k"], "weight": 3, "lines": ["new"]}])
	assert_eq(b["a"][0]["t"]["q"], 2, "원본은 그대로")


func test_unlock_one_per_ending() -> void:
	var jobs := {"a": {"ready": true}, "b": {"ready": true}, "c": {}, "d": {"ready": true}}
	var p := Profile.empty()
	assert_eq(Profile.unlocked(jobs, p), ["a"], "처음엔 하나")
	assert_eq(Profile.add_ending(p, jobs, "a", "fail"), ["b"], "어떤 엔딩이든 하나 열림")
	assert_eq(Profile.unplayed(jobs, p), ["b"])
	assert_eq(Profile.add_ending(p, jobs, "a", "pass"), ["d"], "준비 안 된 직업은 건너뜀")
	assert_eq(Profile.add_ending(p, jobs, "b", "pass"), [], "더 열 게 없음")
	jobs["c"]["ready"] = true
	assert_eq(Profile.unlocked(jobs, p), ["a", "b", "c", "d"], "나중에 완성되면 바로 열림")
	assert_eq(Profile.from_text("깨진 글")["endings"], [])


func test_carry_over_home_and_collection() -> void:
	var old := {"home": {"owned": ["tower"], "placed": {}}, "collection": {"cats": ["bori"], "treasures": ["acorn"], "titles": ["t1"]}, "coins": 99}
	var fresh := {"coins": 0, "collection": {"cats": [], "treasures": [], "titles": ["t2"]}}
	SaveData.carry_over(old, fresh)
	assert_eq(fresh["home"]["owned"], ["tower"])
	assert_eq(fresh["collection"], {"cats": ["bori"], "treasures": ["acorn"], "titles": ["t2", "t1"]})
	assert_eq(fresh["coins"], 0, "코인은 처음부터")


## 완성된 직업은 14일 내내 대사·메인 의뢰가 있고, 의뢰가 실제로 끝낼 수 있는 것이어야 함.
func test_every_ready_job_story_complete() -> void:
	for job in Profile.ready_jobs(base["jobs"]):
		var d := DayData.load_all(job)
		var items := _ids(d["items"])
		var npcs := _ids(d["npcs"])
		var spots := Town.spot_ids(d["map"])
		var flags := []
		for day in range(1, Story.last_day(d["story"]) + 1):
			var def := Story.day_def(d["story"], day)
			assert_true(not def.get("morning", []).is_empty(), "%s %d일 아침 대사" % [job, day])
			var closed := Town.closed_places(d["map"], def.get("weather") == "rain", false)
			var todays: Array = d["quests"]["main"].filter(func(q: Dictionary) -> bool: return int(q["condition"]["day"]) == day)
			assert_eq(todays.filter(func(q: Dictionary) -> bool: return q["type"] == "main").size(), 1, "%s %d일 메인 의뢰" % [job, day])
			for q in todays:
				var g: Dictionary = q["goal"]
				flags.append_array(q["reward"].get("flags", []))
				if g.has("item"):
					assert_true(items.has(g["item"]), "물건 없음: %s %s" % [q["id"], g["item"]])
					assert_true(ItemArt.ICONS.has(g["item"]), "물건 그림 없음: %s" % g["item"])
				for s in g.get("spawn", []):
					assert_true(spots.has(s["spot"]) and not closed.has(str(s["spot"]).get_slice(".", 0)), "자리: %s %s" % [q["id"], s["spot"]])
					var sp: Dictionary = Town.place(d["map"], str(s["spot"]).get_slice(".", 0))["spots"].filter(func(x: Dictionary) -> bool: return x["id"] == str(s["spot"]).get_slice(".", 1))[0]
					assert_true(Town.can_reach(sp, 1), "점프 1단계로 닿아야 함: %s" % q["id"])
				for np in q.get("npcs", []):
					assert_true(npcs.has(np["id"]) and not closed.has(np["place"]), "NPC: %s" % q["id"])
				if g.has("minigame"):
					assert_true(d["minigames"].has(g["minigame"]), "미니게임: %s" % q["id"])
		for f in ["shop_open", "daily_fish", "alley_safe"]:
			assert_true(flags.has(f), "%s: 공통 플래그 %s" % [job, f])
		assert_true(_ids(d["endings"]["endings"]).has("pass") and _ids(d["endings"]["endings"]).has("fail"), "%s 엔딩" % job)
		assert_eq(d["minigames"]["delivery"]["flag"], d["endings"]["score"]["usbFlag"], "%s 배달 플래그가 점수에 들어감" % job)
		assert_true(items.has(d["minigames"]["delivery"]["item"]), "%s 배달 물건" % job)


## 웹툰 이야기에 취준생 말이 섞이면 안 됨.
func test_webtoon_has_no_job_hunt_words() -> void:
	var d := DayData.load_all("webtoonist")
	for part in ["story", "endings", "reactions", "diary", "home", "minigames", "items"]:
		var text := JSON.stringify(d[part])
		for w in ["면접", "지원서", "자소서", "취업", "서류 합격"]:
			assert_true(not text.contains(w), "%s 에 '%s'" % [part, w])


func test_webtoon_day8_and_ending() -> void:
	var d := DayData.load_all("webtoonist")
	var cat := {"name": "나비", "personality": "cuddly", "title": ""}
	var s := SaveData.create_new(cat, {"name": "", "job": "webtoonist"}, d["jobs"], d["config"], "", "2026-12-14")
	assert_eq(int(s["stats"]["mental"]), 35)
	s["progress"]["day"] = 8
	s["stats"]["work"] = 40
	var run := DayRun.new(s, d, RandomNumberGenerator.new())
	run.begin_morning()
	assert_eq(run.check_result, "pass")
	assert_true(run.flags.get("prelim_passed", false))
	var e: Dictionary = d["endings"]
	assert_eq(Story.ending({"social": 30, "work": 60, "mental": 40}, {"storyboard_delivered": true}, e)["ending"]["id"], "pass")
	assert_eq(Story.ending({"social": 30, "work": 60, "mental": 40}, {}, e)["ending"]["id"], "second", "15 + 48 + 12 - 20 = 55")
