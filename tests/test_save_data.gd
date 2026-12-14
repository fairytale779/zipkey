extends "res://tests/test_case.gd"

const JsonData := preload("res://scripts/core/json_data.gd")
const SaveData := preload("res://scripts/core/save_data.gd")

const PATH := "user://test_save.json"

var jobs: Dictionary = JsonData.load_data("jobs")
var config: Dictionary = JsonData.load_data("config")


func _new_save() -> Dictionary:
	var cat := {"name": "나비", "body": "short_slim", "pattern": "cow", "color": "black", "white": "none",
		"eye": "yellow", "marks": ["mustache_r"], "personality": "cuddly", "title": "mustache_gentleman"}
	var butler := {"name": "", "job": "jobseeker", "hair": "short", "hairColor": "black", "skin": 1,
		"outfitColor": "gray", "accessories": ["glasses"]}
	return SaveData.create_new(cat, butler, jobs, config, "2026-12-14T11:53:00+09:00", "2026-12-14")


func test_create_new_uses_job_stats_and_config() -> void:
	var s := _new_save()
	assert_eq(s["version"], SaveData.VERSION, "버전")
	assert_eq(s["stats"], {"mental": 25, "life": 20, "social": 30, "love": 10, "bond": 30, "work": 0}, "취준생 초기 스탯")
	assert_eq(s["progress"], {"chapter": 1, "day": 1, "mode": "story"}, "진행")
	assert_eq(s["upgrades"], {"jump": 1, "mouth": 3, "exploreTime": 90, "sniff": 1}, "업그레이드 초기값")
	assert_eq(s["collection"]["titles"], ["mustache_gentleman"], "칭호 도감 등록")
	assert_eq(s["dailyLimit"], {"date": "2026-12-14", "playedToday": 0}, "하루 제한")


func test_stats_not_shared_with_job_data() -> void:
	var s := _new_save()
	s["stats"]["mental"] = 99
	assert_eq(jobs["jobseeker"]["stats"]["mental"], 25, "직업 데이터 원본 보존")


func test_roundtrip_text_keeps_types() -> void:
	var s := _new_save()
	var back := SaveData.from_text(SaveData.to_text(s))
	assert_eq(back, s, "왕복 후 동일")
	assert_eq(typeof(back["stats"]["mental"]), TYPE_INT, "스탯은 int")
	assert_eq(typeof(back["butler"]["skin"]), TYPE_INT, "피부톤은 int")


func test_reject_broken_or_future() -> void:
	assert_eq(SaveData.from_text("{not json"), {}, "깨진 JSON")
	assert_eq(SaveData.from_text("[1,2]"), {}, "배열")
	assert_eq(SaveData.from_text('{"version": 1}'), {}, "필수 키 없음")
	var s := _new_save()
	s["version"] = SaveData.VERSION + 1
	assert_eq(SaveData.from_text(SaveData.to_text(s)), {}, "더 최신 버전")


func test_write_and_read_file() -> void:
	SaveData.delete(PATH)
	assert_true(not SaveData.exists(PATH), "처음엔 없음")
	var s := _new_save()
	assert_eq(SaveData.write(PATH, s), OK, "쓰기")
	assert_eq(SaveData.read(PATH), s, "읽기")
	s["coins"] = 27
	assert_eq(SaveData.write(PATH, s), OK, "덮어쓰기")
	assert_eq(SaveData.read(PATH)["coins"], 27, "덮어쓴 값")
	assert_true(FileAccess.file_exists(PATH + ".bak"), "이전 파일 백업")
	SaveData.delete(PATH)


func test_falls_back_to_backup_when_main_broken() -> void:
	SaveData.delete(PATH)
	var s := _new_save()
	SaveData.write(PATH, s)
	s["coins"] = 5
	SaveData.write(PATH, s)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{깨짐")
	f.close()
	assert_eq(SaveData.read(PATH)["coins"], 0, "백업에서 복구")
	SaveData.delete(PATH)
