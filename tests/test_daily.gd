extends "res://tests/test_case.gd"

const Daily := preload("res://scripts/core/daily.gd")
const DayRun := preload("res://scripts/core/day_run.gd")
const DayData := preload("res://scripts/core/day_data.gd")
const SaveData := preload("res://scripts/core/save_data.gd")

var data := DayData.load_all()


func _save(day: int) -> Dictionary:
	var cat := {"name": "나비", "body": "short_slim", "pattern": "solid", "color": "black", "white": "none",
		"eye": "yellow", "marks": [], "personality": "cuddly", "title": "korean_shorthair"}
	var butler := {"name": "", "job": "jobseeker", "hair": "short", "hairColor": "black", "skin": 0, "outfitColor": "gray", "accessories": []}
	var s := SaveData.create_new(cat, butler, data["jobs"], data["config"], "2026-12-14T00:00:00+09:00", "2026-12-14")
	s["progress"]["day"] = day
	s["flags"]["ch1_ending"] = "pass"
	return s


func _run(s: Dictionary, seed_v: int) -> RefCounted:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	return DayRun.new(s, data, rng)


func test_play_limit() -> void:
	var cfg: Dictionary = data["config"]["daily"]
	var s := {}
	assert_eq(Daily.plays_today(s, "2026-12-15"), 0)
	for i in int(cfg["playsPerDay"]):
		assert_true(Daily.can_play(s, "2026-12-15", cfg), "%d판째 가능" % (i + 1))
		Daily.record_play(s, "2026-12-15")
	assert_true(not Daily.can_play(s, "2026-12-15", cfg), "하루 %d판까지" % cfg["playsPerDay"])
	assert_true(Daily.can_play(s, "2026-12-16", cfg), "다음 날은 다시")
	Daily.record_play(s, "2026-12-16")
	assert_eq(s["daily"], {"date": "2026-12-16", "plays": 1}, "날짜 바뀌면 새로 셈")
	assert_eq(Daily.seconds_to_midnight({"hour": 23, "minute": 59, "second": 30}), 30)


func test_daily_day() -> void:
	var weathers := {}
	for seed_v in range(1, 30):
		var run := _run(_save(15 + seed_v % 7), seed_v)
		assert_true(run.daily, "15일차부터 일상")
		assert_true(not run.is_chapter_end(), "일상 날은 챕터 끝 아님")
		assert_eq(run.daytime(), "explore")
		assert_true(not run.day_def["morning"].is_empty(), "아침 대사")
		var n: int = run.quests.size()
		assert_true(n >= 1 and n <= 2, "랜덤 의뢰 1~2개: %d" % n)
		for q in run.quests:
			assert_true(str(q["id"]).begins_with("pool_"), "일상은 랜덤 풀만: %s" % q["id"])
		weathers[run.weather()] = true
	assert_true(weathers.size() >= 2, "날씨가 바뀜: %s" % [weathers])
	var r14 := _run(_save(14), 1)
	assert_true(not r14.daily and r14.is_chapter_end(), "14일차는 챕터 마지막")


func test_daily_commit_moves_on() -> void:
	var run := _run(_save(15), 3)
	run.begin_morning()
	var out: Dictionary = run.commit()
	assert_eq(int(out["progress"]["day"]), 16)
