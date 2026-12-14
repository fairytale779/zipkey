extends "res://tests/test_case.gd"

const JsonData := preload("res://scripts/core/json_data.gd")
const CatTitle := preload("res://scripts/core/cat_title.gd")
const CatAppearance := preload("res://scripts/core/cat_appearance.gd")

var titles: Array = JsonData.load_data("cat_titles")
var options: Dictionary = JsonData.load_data("cat_options")
var personalities: Array = JsonData.load_data("personalities")


func _cat(body: String, pattern: String, color: String, white: String, eye: String, marks: Array = []) -> Dictionary:
	return {"body": body, "pattern": pattern, "color": color, "white": white, "eye": eye, "marks": marks}


func _title(c: Dictionary) -> String:
	return str(CatTitle.title_for(c, titles).get("id", ""))


func test_presets_get_expected_titles() -> void:
	var expected := {
		"cow_mustache": "mustache_gentleman",
		"ragdoll": "ragdoll",
		"blue_ragdoll": "ragdoll",
		"russian_blue": "russian_blue",
		"cheese": "cheese_korean",
		"tuxedo_gentleman": "mustache_gentleman",
	}
	for p in options["presets"]:
		assert_eq(_title(p["cat"]), expected[p["id"]], "preset " + p["id"])


func test_title_rules() -> void:
	assert_eq(_title(_cat("long", "point", "brown", "none", "blue")), "himalayan", "히말라얀")
	assert_eq(_title(_cat("long", "point", "brown", "socks", "blue")), "korean_shorthair", "장모 포인트 양말은 해당 없음")
	assert_eq(_title(_cat("short_chubby", "point", "brown", "mitted", "blue")), "siamese", "샴")
	assert_eq(_title(_cat("short_slim", "point", "brown", "none", "green")), "korean_shorthair", "파랑 눈 아니면 샴 아님")
	assert_eq(_title(_cat("short_chubby", "solid", "bluegray", "none", "yellow")), "british_shorthair", "브숏")
	assert_eq(_title(_cat("short_chubby", "solid", "bluegray", "none", "green")), "korean_shorthair", "브숏은 노랑 눈")
	assert_eq(_title(_cat("long", "solid", "white", "socks", "blue")), "persian", "페르시안")
	assert_eq(_title(_cat("short_slim", "solid", "black", "tuxedo", "yellow")), "tuxedo", "턱시도 (마크 없음)")
	assert_eq(_title(_cat("short_slim", "cow", "black", "none", "yellow")), "cow_korean", "젖소")
	assert_eq(_title(_cat("short_slim", "calico", "black", "none", "yellow")), "calico_korean", "삼색")
	assert_eq(_title(_cat("short_slim", "tabby", "brown", "none", "yellow")), "mackerel_korean", "고등어 브라운")
	assert_eq(_title(_cat("short_slim", "tabby", "bluegray", "none", "yellow")), "mackerel_korean", "고등어 블루그레이")
	assert_eq(_title(_cat("short_slim", "solid", "black", "none", "yellow")), "korean_shorthair", "기본")


func test_mustache_gentleman_conditions() -> void:
	assert_eq(_title(_cat("short_slim", "cow", "brown", "none", "yellow", ["mustache_l"])), "mustache_gentleman", "젖소+수염점")
	assert_eq(_title(_cat("short_slim", "cow", "brown", "none", "yellow", ["chin_dot"])), "cow_korean", "수염점 아닌 마크")
	assert_eq(_title(_cat("short_slim", "solid", "black", "socks", "yellow", ["mustache_r"])), "korean_shorthair", "검정 단색이지만 턱시도 아님")
	assert_eq(_title(_cat("short_slim", "tabby", "cheese", "none", "yellow", ["mustache_r"])), "cheese_korean", "태비는 해당 없음")
	assert_eq(_title(_cat("long", "point", "brown", "mitted", "blue", ["mustache_r"])), "ragdoll", "위 칭호가 우선")


func test_gentleman_is_hidden() -> void:
	assert_true(CatTitle.find_by_id(titles, "mustache_gentleman").get("hidden", false), "숨김 칭호")


func test_every_combination_gets_a_title() -> void:
	var layers: Dictionary = options["layers"]
	var count := 0
	for b in layers["body"]["options"]:
		for p in layers["pattern"]["options"]:
			for c in layers["color"]["options"]:
				for w in layers["white"]["options"]:
					for e in layers["eye"]["options"]:
						var cat := _cat(b["id"], p["id"], c["id"], w["id"], e["id"])
						if _title(cat).is_empty():
							failures.append("칭호 없음: %s" % cat)
						count += 1
	assert_eq(count, 3 * 5 * 6 * 5 * 4, "조합 수")
