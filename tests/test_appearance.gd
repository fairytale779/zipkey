extends "res://tests/test_case.gd"

const JsonData := preload("res://scripts/core/json_data.gd")
const CatAppearance := preload("res://scripts/core/cat_appearance.gd")
const ButlerAppearance := preload("res://scripts/core/butler_appearance.gd")

var cat_opts: Dictionary = JsonData.load_data("cat_options")
var personalities: Array = JsonData.load_data("personalities")
var butler_opts: Dictionary = JsonData.load_data("butler_options")
var jobs: Dictionary = JsonData.load_data("jobs")


func test_cat_defaults_from_empty() -> void:
	var c := CatAppearance.normalize({}, cat_opts, personalities)
	assert_eq(c["name"], "", "이름 비어 있음")
	assert_eq(c["body"], "short_slim", "첫 체형")
	assert_eq(c["marks"], [], "마크 없음")
	assert_eq(c["personality"], "active", "첫 성격")
	assert_true(not CatAppearance.is_complete(c), "이름 없으면 미완성")


func test_cat_invalid_values_reset() -> void:
	var c := CatAppearance.normalize({"name": "나비", "body": "giant", "eye": "red", "personality": "lazy"}, cat_opts, personalities)
	assert_eq(c["body"], "short_slim", "잘못된 체형")
	assert_eq(c["eye"], "yellow", "잘못된 눈색")
	assert_eq(c["personality"], "active", "잘못된 성격")
	assert_true(CatAppearance.is_complete(c), "이름 있으면 완성")


func test_cat_name_trimmed_and_limited() -> void:
	var c := CatAppearance.normalize({"name": "  가나다라마바사아  "}, cat_opts, personalities)
	assert_eq(c["name"], "가나다라마바", "공백 제거 후 6자")


func test_cat_marks_valid_unique_max_two() -> void:
	var c := CatAppearance.normalize({"marks": ["nose_dot", "bogus", "nose_dot", "chin_dot", "brow_dot"]}, cat_opts, personalities)
	assert_eq(c["marks"], ["nose_dot", "chin_dot"], "유효·중복 제거·최대 2")


func test_calico_disables_color() -> void:
	assert_true(not CatAppearance.uses_color({"pattern": "calico"}, cat_opts), "삼색은 털색 비활성")
	assert_true(CatAppearance.uses_color({"pattern": "tabby"}, cat_opts), "태비는 털색 사용")


func test_apply_preset_keeps_personality() -> void:
	var c := CatAppearance.normalize({"personality": "boss", "name": "나비"}, cat_opts, personalities)
	var p: Dictionary = cat_opts["presets"][0]
	var out := CatAppearance.apply_preset(c, p)
	assert_eq(out["name"], "나비", "이름은 유지")
	assert_eq(out["pattern"], "cow", "프리셋 무늬")
	assert_eq(out["personality"], "boss", "성격 유지")
	out["marks"].append("chin_dot")
	assert_eq(p["cat"]["marks"].size(), 1, "프리셋 원본은 안 바뀜")


func test_butler_defaults() -> void:
	var b := ButlerAppearance.normalize({}, butler_opts, jobs)
	assert_eq(b["job"], "jobseeker", "기본 직업")
	assert_eq(b["hair"], "short", "첫 헤어")
	assert_eq(b["skin"], 0, "첫 피부톤 (int)")
	assert_eq(ButlerAppearance.display_name(b, butler_opts), "집사", "빈 이름은 집사")


func test_butler_accessories_limited() -> void:
	var b := ButlerAppearance.normalize({"name": "콩", "accessories": ["glasses", "glasses", "cape", "blush", "freckles"], "skin": 2}, butler_opts, jobs)
	assert_eq(b["accessories"], ["glasses", "blush"], "유효·중복 제거·최대 2")
	assert_eq(b["skin"], 2, "피부톤 유지")
	assert_eq(ButlerAppearance.display_name(b, butler_opts), "콩", "이름 사용")
