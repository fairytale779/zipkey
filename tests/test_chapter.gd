## M3 챕터 1: 일차 스크립트, 상점, 엔딩, 상태 외형.
extends "res://tests/test_case.gd"

const Story := preload("res://scripts/core/story.gd")
const Shop := preload("res://scripts/core/shop.gd")
const ButlerLooks := preload("res://scripts/core/butler_looks.gd")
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


# ---- 엔딩 ----

func test_ending_score_and_branches() -> void:
	var e: Dictionary = data["endings"]
	# 사회성 50 + 작업 40×0.5 + 멘탈 50×0.3 + USB 20 = 105
	assert_almost(Story.ending_score({"social": 50, "work": 40, "mental": 50}, {"usb_delivered": true}, e["score"]), 105.0)
	assert_almost(Story.ending_score({"social": 50, "work": 40, "mental": 50}, {}, e["score"]), 65.0, 0.001, "USB 실패 -20")
	assert_eq(Story.ending({"social": 50, "work": 40, "mental": 50}, {"usb_delivered": true}, e)["ending"]["id"], "pass")
	assert_eq(Story.ending({"social": 50, "work": 40, "mental": 50}, {}, e)["ending"]["id"], "second")
	assert_eq(Story.ending({"social": 10, "work": 10, "mental": 10}, {}, e)["ending"]["id"], "fail")
	assert_eq(Story.ending({"social": 60, "work": 20, "mental": 0}, {"usb_delivered": true}, e)["ending"]["id"], "pass", "정확히 80은 합격")


func test_ending_bonus_needs_pass_and_love() -> void:
	var e: Dictionary = data["endings"]
	var hi := {"social": 70, "work": 40, "mental": 40, "love": 40}
	assert_true(Story.ending(hi, {"usb_delivered": true}, e)["bonus"], "합격 + 연애운 40")
	hi["love"] = 39
	assert_true(not Story.ending(hi, {"usb_delivered": true}, e)["bonus"], "연애운 39는 없음")
	var mid := {"social": 40, "work": 40, "mental": 40, "love": 90}
	assert_true(not Story.ending(mid, {}, e)["bonus"], "2차 면접은 보너스 없음")


# ---- 상점 ----

func test_shop_levels_and_prices() -> void:
	var s := _save(1)
	var jump: Dictionary = data["shop"]["items"][0]
	assert_eq(Shop.level(s, jump), 0, "점프 처음 Lv1 = 0단계 구매")
	assert_true(not Shop.can_buy(s, jump), "코인 0")
	s["coins"] = 50
	assert_true(Shop.buy(s, jump))
	assert_eq(s["upgrades"]["jump"], 2)
	assert_eq(s["coins"], 35)
	assert_true(Shop.buy(s, jump))
	assert_eq(s["upgrades"]["jump"], 3)
	assert_eq(s["coins"], 5)
	assert_true(not Shop.buy(s, jump), "최대 단계")
	var time: Dictionary = data["shop"]["items"][2]
	assert_eq(Shop.next_level(s, time)["value"], 105, "탐험 시간 90 → 105")


# ---- 상태 외형 ----

func test_butler_looks() -> void:
	var cfg: Dictionary = data["config"]["butlerLooks"]
	assert_eq(ButlerLooks.looks({"mental": 30, "life": 21}, cfg), ["tired"])
	assert_eq(ButlerLooks.looks({"mental": 31, "life": 20}, cfg), ["scruffy"])
	assert_eq(ButlerLooks.looks({"mental": 80, "life": 80}, cfg, true, true), ["blush", "suit"])


# ---- 일차 스크립트 ----

func test_day8_pass_and_fail_repeat() -> void:
	var s := _save(8)
	s["stats"]["work"] = 40
	var run := _run(s)
	run.begin_morning()
	assert_eq(run.check_result, "pass")
	assert_true(run.flags.get("docs_passed", false))
	assert_eq(run.commit()["progress"]["day"], 9, "합격하면 9일차로")

	s["stats"]["work"] = 39
	var run2 := _run(s)
	run2.begin_morning()
	assert_eq(run2.check_result, "fail")
	assert_eq(run2.morning_deltas.get("mental", 0), -5)
	assert_eq(run2.commit()["progress"]["day"], 8, "떨어지면 8일차 재도전")


func test_day2_request_reward() -> void:
	var run := _run(_save(2, "boss"))
	assert_eq(run.request_state, "none")
	assert_eq(run.talk_npc(), "ask")
	run.pick("flyer_job")
	assert_eq(run.talk_npc(), "done")
	assert_eq(run.coins_earned, 13, "10 × 대장 기질 1.3")
	assert_true(run.carried.has("flyer_job"), "전단지는 집사에게 가져가도록 남김")
	var s: Dictionary = run.commit()
	assert_true(s["flags"].get("met_cheese_boss", false))
	assert_true(s["collection"]["cats"].has("cheese_boss"), "도감 등록")
	assert_eq(_run(_save(1)).talk_npc(), "", "의뢰 없는 날")


func test_day3_hairtie_flag_and_spawn() -> void:
	var run := _run(_save(3))
	run.pick("hairtie")
	assert_true(run.flags.get("got_hairtie", false))
	assert_true(run.day_def.get("loveEvent", false), "3일차 연애운 이벤트")
	assert_eq(data["spawns"]["fixed"]["3"][0]["item"], "hairtie")


func test_day9_choice_once() -> void:
	var run := _run(_save(9))
	var r: Dictionary = run.choose("charm")
	assert_eq(r["deltas"], {"social": 4, "mental": 2})
	assert_eq(run.choose("guard"), {}, "한 번만")


func test_day10_stay_by_only_that_day() -> void:
	assert_true(not _run(_save(9)).action_available("stay_by"))
	var run := _run(_save(10))
	assert_true(run.action_available("stay_by"))
	assert_eq(run.do_action("stay_by")["deltas"], {"bond": 15}, "10 × 애교쟁이 감정 케어 1.5")


func test_day11_mental_drop_and_day13_purring_double() -> void:
	var run := _run(_save(11))
	assert_eq(run.begin_morning(), {"mental": -10})
	var run13 := _run(_save(13, "active"))
	assert_eq(run13.do_action("purring")["deltas"], {"mental": 8}, "골골송 4 × 2")


func test_interview_and_delivery() -> void:
	var run := _run(_save(12))
	assert_eq(run.daytime(), "interview")
	var r: Dictionary = run.apply_interview(2, 1, data["minigames"]["interview"])
	assert_eq(r["deltas"], {"social": 8, "mental": 2}, "맞음 2 × (사회 4, 멘탈 2) + 틀림 1 × 멘탈 -2")
	var run14 := _run(_save(14))
	assert_eq(run14.daytime(), "delivery")
	run14.apply_delivery(true, data["minigames"]["delivery"])
	assert_true(run14.flags.get("usb_delivered", false))
	assert_true(run14.is_chapter_end())
	assert_true(not _run(_save(13)).is_chapter_end())


func test_rain_day5() -> void:
	assert_eq(_run(_save(5)).weather(), "rain")
	assert_eq(_run(_save(4)).weather(), "")


func test_all_days_have_morning_lines() -> void:
	for d in range(1, Story.last_day(data["story"]) + 1):
		var def := Story.day_def(data["story"], d)
		assert_true(not def.get("morning", data["story"]["defaultMorning"]).is_empty(), "%d일차 아침" % d)
		assert_true(str(def.get("goal", "")) != "", "%d일차 목표" % d)
