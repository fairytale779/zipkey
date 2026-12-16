## 소리 설정·연결 검사 (M5).
extends "res://tests/test_case.gd"

const Settings := preload("res://scripts/core/settings.gd")
const JsonData := preload("res://scripts/core/json_data.gd")

var cfg: Dictionary = JsonData.as_dict(JsonData.load_data("audio"))


func _scripts(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


func test_settings_from_text() -> void:
	var lv: Array = cfg["levels"]
	assert_eq(Settings.from_text("{}", lv, "mid"), {"version": 1, "music": "mid", "sfx": "mid"}, "처음 값")
	assert_eq(Settings.from_text("깨진 글", lv, "mid")["music"], "mid")
	var s := Settings.from_text('{"music": "off", "sfx": "엄청크게"}', lv, "mid")
	assert_eq([s["music"], s["sfx"]], ["off", "mid"], "모르는 단계는 처음 값")
	assert_eq(Settings.gain(lv, "off"), 0.0)
	assert_true(Settings.gain(lv, "low") < Settings.gain(lv, "high"))
	assert_true(lv.any(func(l: Dictionary) -> bool: return l["id"] == cfg["defaultLevel"]))


func test_all_files_exist() -> void:
	for id in cfg["sfx"]:
		for f in cfg["sfx"][id]["files"]:
			assert_true(FileAccess.file_exists("res://audio/sfx/" + str(f)), "효과음 파일: %s" % f)
	for id in cfg["music"]:
		assert_true(FileAccess.file_exists("res://audio/bgm/" + str(cfg["music"][id]["file"])), "음악 파일: %s" % id)


## 코드에서 부르는 효과음 이름이 모두 있어야 함 (한 줄에 여러 개면 전부).
func test_ids_used_in_code_exist() -> void:
	var line_re := RegEx.create_from_string("Sound\\.play\\((.*)\\)")
	var id_re := RegEx.create_from_string("\"([a-z]+)\"")
	var skip_re := RegEx.create_from_string("\\.get\\([^()]*\\)|== \"[a-z]*\"")
	var n := 0
	for path in _scripts("res://scripts"):
		if path.ends_with("sound.gd"):
			continue
		for m in line_re.search_all(FileAccess.get_file_as_string(path)):
			for k in id_re.search_all(skip_re.sub(m.get_string(1), "", true)):
				n += 1
				assert_true(cfg["sfx"].has(k.get_string(1)), "%s: 효과음 %s" % [path, k.get_string(1)])
	assert_true(n > 40, "찾은 개수 %d" % n)


func test_scenes_weather_actions() -> void:
	for k in cfg["scenes"]:
		assert_true(FileAccess.file_exists("res://scenes/%s.tscn" % str(k).get_slice("@", 0)), "화면: %s" % k)
		assert_true(cfg["music"].has(cfg["scenes"][k]), "음악: %s" % k)
	for w in cfg["ambience"]:
		assert_true(cfg["music"].has(cfg["ambience"][w]["track"]))
	for a in JsonData.load_data("actions_night"):
		assert_true(cfg["sfx"].has(cfg["actions"].get(a["id"], "")), "밤 행동 소리: %s" % a["id"])


## 첫 화면은 오토로드의 _ready 보다 먼저 트리에 들어와서, _ready 에서 준비하면 타이틀 음악·버튼 소리가 빠짐.
func test_sound_is_ready_before_first_scene() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/audio/sound.gd")
	assert_true(src.contains("func _enter_tree()") and not src.contains("func _ready()"))
