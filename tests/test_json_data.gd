extends "res://tests/test_case.gd"

const JsonData := preload("res://scripts/core/json_data.gd")


func test_parse_valid() -> void:
	var d: Variant = JsonData.parse('{"a": 1, "b": [1, 2]}')
	assert_true(d is Dictionary, "dictionary로 파싱")
	assert_eq(int(d["a"]), 1, "a")
	assert_eq(d["b"].size(), 2, "b size")


func test_parse_invalid_returns_null() -> void:
	assert_eq(JsonData.parse("{oops"), null, "잘못된 JSON")


func test_missing_file_returns_null() -> void:
	assert_eq(JsonData.load_data("does_not_exist"), null, "없는 파일")


func test_config_has_core_values() -> void:
	var c := JsonData.as_dict(JsonData.load_data("config"))
	assert_eq(c["explore"]["baseTimeSec"], 90, "탐험 시간")
	assert_eq(typeof(c["explore"]["baseTimeSec"]), TYPE_INT, "정수값은 int로")
	assert_eq(int(c["dailyMode"]["playsPerDay"]), 3, "일상 모드 제한")
	assert_almost(c["induction"]["base"], 0.35, 0.0001, "유도 기본 확률")


func test_jobs_match_spec_table() -> void:
	var jobs := JsonData.as_dict(JsonData.load_data("jobs"))
	assert_eq(jobs.size(), 5, "직업 5종")
	var j: Dictionary = jobs["jobseeker"]
	assert_eq(int(j["stats"]["mental"]), 25, "취준생 멘탈")
	assert_eq(int(j["nightActions"]), 3, "취준생 행동력")
	assert_eq(int(jobs["office_worker"]["nightActions"]), 2, "직장인 행동력")
	assert_eq(int(jobs["civil_exam"]["stats"]["life"]), 45, "공시생 생활력")
