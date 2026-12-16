## 오토로드 싱글톤. 게임 데이터(JSON)와 현재 진행 상태를 들고 있음.
## 계산 로직은 여기 두지 말고 scripts/core/ 의 순수 스크립트로 분리할 것.
extends Node

const JsonData := preload("res://scripts/core/json_data.gd")
const SaveData := preload("res://scripts/core/save_data.gd")
const CatTitle := preload("res://scripts/core/cat_title.gd")
const DayData := preload("res://scripts/core/day_data.gd")
const DayRun := preload("res://scripts/core/day_run.gd")
const ButlerAppearance := preload("res://scripts/core/butler_appearance.gd")
const Text := preload("res://scripts/core/text.gd")
const ButlerLooks := preload("res://scripts/core/butler_looks.gd")
const Story := preload("res://scripts/core/story.gd")
const Profile := preload("res://scripts/core/profile.gd")
const Daily := preload("res://scripts/core/daily.gd")

signal data_reloaded

var config: Dictionary = {}
var jobs: Dictionary = {}
var strings: Dictionary = {}
var cat_options: Dictionary = {}
var cat_titles: Array = []
var personalities: Array = []
var butler_options: Dictionary = {}
## 하루 루프 데이터 묶음 (DayData.load_all).
var day_data: Dictionary = {}

## 진행 중인 하루. 결산 확정 전까지는 저장하지 않음 (중간에 끄면 그날 처음부터).
var day_run: RefCounted = null
## 테스트용. 0이 아니면 하루 판정 난수 시드 고정.
var rng_seed := 0

## 새로 시작해도 남는 기록 (본 엔딩 → 직업 해금).
var profile: Dictionary = {}
## 이번 엔딩으로 새로 열린 직업 id (엔딩 화면에서 알려 줌).
var new_jobs: Array = []
## 웹 확인용 주소(?jobs=all): 완성된 직업을 다 열고, 원래 기록과 다른 파일에 저장.
var preview_jobs := false
var _data_job := ""

## 저장 대상 상태 (§14 구조).
var save: Dictionary = {}

## 캐릭터 생성 중 화면 사이에서 넘기는 임시 값.
var draft_cat: Dictionary = {}
var draft_butler: Dictionary = {}

## 테스트용. 비어 있지 않으면 config 의 저장 경로 대신 사용.
var save_path_override := ""
## 테스트용 현실 날짜 ("YYYY-MM-DD"). 비우면 시스템 날짜.
var date_override := ""


func _ready() -> void:
	reload_data()
	preview_jobs = OS.has_feature("web") and str(JavaScriptBridge.eval("location.search", true)).contains("jobs=all")
	if preview_jobs:
		save_path_override = "user://preview_save.json"


func reload_data() -> void:
	config = JsonData.as_dict(JsonData.load_data("config"))
	jobs = JsonData.as_dict(JsonData.load_data("jobs"))
	strings = JsonData.as_dict(JsonData.load_data("strings"))
	cat_options = JsonData.as_dict(JsonData.load_data("cat_options"))
	butler_options = JsonData.as_dict(JsonData.load_data("butler_options"))
	cat_titles = _as_array(JsonData.load_data("cat_titles"))
	personalities = _as_array(JsonData.load_data("personalities"))
	_load_job_data(str(save.get("butler", {}).get("job", "")))
	data_reloaded.emit()


## 직업에 맞는 이야기·의뢰·엔딩·문구로 바꿈.
func _load_job_data(job: String) -> void:
	_data_job = job
	day_data = DayData.load_all(job)
	strings = JsonData.as_dict(JsonData.load_data("strings"))
	strings.merge(DayData.overlay(job).get("strings", {}), true)


func _sync_job_data() -> void:
	var job := str(save.get("butler", {}).get("job", ""))
	if job != _data_job:
		_load_job_data(job)


func get_config(path: String, fallback: Variant = null) -> Variant:
	## "explore.baseTimeSec" 처럼 점으로 구분된 경로로 config 값을 꺼냄.
	var node: Variant = config
	for key in path.split("."):
		if node is Dictionary and node.has(key):
			node = node[key]
		else:
			return fallback
	return node


## UI 문자열. 없으면 키 그대로 보여서 누락을 바로 알 수 있음.
func t(key: String) -> String:
	return str(strings.get(key, key))


func goto(scene: String) -> void:
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % scene)


## 폰 뒤로 가기 (규칙은 config goBack).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


func go_back() -> String:
	var now := get_tree().current_scene
	if now == null:
		return ""
	var id := now.scene_file_path.get_file().get_basename()
	var to := str(now.back_to) if id == "settings" else str(get_config("goBack." + id, ""))
	if to == "quit":
		get_tree().quit()
	elif to != "":
		goto(to)
	return to


## 아침 뒤: 남은 미니게임(면접 연습·사냥 놀이 등) → 없으면 낮 탐험.
func goto_daytime() -> void:
	var mg: String = day_run.next_minigame() if day_run != null else ""
	if mg == "":
		goto("night" if day_run != null and day_run.daytime() == "home" else "explore")
	elif mg == "interview":
		goto("interview")
	else:
		goto("hunt")


# ---- 저장 ----

func save_path() -> String:
	return save_path_override if not save_path_override.is_empty() else str(get_config("save.path", "user://save.json"))


func has_save() -> bool:
	return SaveData.exists(save_path())


func load_game() -> bool:
	save = SaveData.read(save_path())
	_sync_job_data()
	load_profile()
	if not save.is_empty() and chapter_done() and not save.get("endingCounted", false):
		# 직업 해금이 생기기 전에 엔딩을 본 기록
		_count_ending()
		save_game()
	return not save.is_empty()


# ---- 새로 시작해도 남는 기록 ----

func profile_path() -> String:
	return save_path().get_basename() + "_profile.json"


func load_profile() -> void:
	profile = Profile.empty()
	for p in [profile_path(), profile_path() + ".bak"]:
		if FileAccess.file_exists(p):
			profile = Profile.from_text(FileAccess.get_file_as_string(p))
			if not profile["endings"].is_empty():
				return


func unlocked_jobs() -> Array:
	if profile.is_empty():
		load_profile()
	return Profile.ready_jobs(jobs) if preview_jobs else Profile.unlocked(jobs, profile)


## 이번 기록의 엔딩을 한 번만 셈.
func _count_ending() -> void:
	if save.get("endingCounted", false):
		return
	load_profile()
	new_jobs = Profile.add_ending(profile, jobs, str(save.get("butler", {}).get("job", "")), str(save["flags"].get("ch1_ending", "")))
	var err := SaveData.write(profile_path(), profile)
	if err == OK:
		save["endingCounted"] = true
	else:
		push_error("기록 저장 실패: %s" % error_string(err))


func save_game() -> Error:
	save["updatedAt"] = now_iso()
	var err := SaveData.write(save_path(), save)
	if err != OK:
		push_error("저장 실패: %s" % error_string(err))
	return err


func delete_save() -> void:
	SaveData.delete(save_path())
	save = {}


func delete_profile() -> void:
	SaveData.delete(profile_path())
	profile = {}
	new_jobs = []


## 생성 화면에서 만든 고양이·집사로 새 게임 시작 후 즉시 저장.
func start_new_game(cat: Dictionary, butler: Dictionary) -> Error:
	var c := cat.duplicate(true)
	c["title"] = str(CatTitle.title_for(c, cat_titles).get("id", ""))
	var old := save
	var finished := chapter_done()
	save = SaveData.create_new(c, butler, jobs, config, now_iso(), Time.get_date_string_from_system())
	if finished:
		SaveData.carry_over(old, save)
	new_jobs = []
	day_run = null
	_sync_job_data()
	draft_cat = {}
	draft_butler = {}
	return save_game()


# ---- 하루 루프 (§3-3) ----

func start_day() -> void:
	var rng := RandomNumberGenerator.new()
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	save["clock"] = {"month": int(today().get_slice("-", 1)), "date": today()}
	if not save.has("metDate"):
		save["metDate"] = today()
	day_run = DayRun.new(save, day_data, rng)
	day_run.begin_morning()


## 결산 확인: 다음 날로 넘기고 저장. 일상 모드면 오늘 판 수 +1.
func finish_day() -> Error:
	var was_daily: bool = day_run.daily
	save = day_run.commit()
	if was_daily:
		Daily.record_play(save, today())
	day_run = null
	return save_game()


## 지금 집사 상태 외형 (§4-4). 진행 중인 하루가 있으면 그 스탯 기준.
func butler_looks() -> Array:
	var stats: Dictionary = day_run.stats if day_run != null else save.get("stats", {})
	var love_event: bool = day_run != null and day_run.day_def.get("loveEvent", false)
	var suit: bool = ending_def().get("outfit", "") == "suit"
	return ButlerLooks.looks(stats, config.get("butlerLooks", {}), love_event, suit)


## 이 기록에서 본 엔딩 정의. 아직이면 {}.
func ending_def() -> Dictionary:
	var id := str(save.get("flags", {}).get("ch1_ending", ""))
	for e in day_data.get("endings", {}).get("endings", []):
		if e["id"] == id:
			return e
	return {}


## 챕터 1 엔딩 판정 결과를 저장에 남김 (§11).
func record_ending() -> Dictionary:
	var r := Story.ending(save.get("stats", {}), save.get("flags", {}), day_data.get("endings", {}))
	save["flags"]["ch1_ending"] = str(r["ending"].get("id", ""))
	save["flags"]["ch1_bonus"] = r["bonus"]
	if r["ending"].has("effects"):
		var st: Dictionary = save["stats"]
		for k in r["ending"]["effects"]:
			st[k] = clampi(int(st.get(k, 0)) + int(r["ending"]["effects"][k]), int(get_config("stats.min", 0)), int(get_config("stats.max", 100)))
	_count_ending()
	save_game()
	return r


## 현실 날짜 (테스트에서 date_override 로 바꿈).
func today() -> String:
	return date_override if date_override != "" else Time.get_date_string_from_system()


## 일상 모드에서 오늘 더 할 수 있는지 (§3-1 하루 3판).
func can_play_today() -> bool:
	return not chapter_done() or Daily.can_play(save, today(), get_config("daily", {}))


func plays_left_today() -> int:
	return maxi(0, int(get_config("daily.playsPerDay", 3)) - Daily.plays_today(save, today()))


func chapter_done() -> bool:
	return str(save.get("flags", {}).get("ch1_ending", "")) != ""


## 대사 치환용 이름들.
func text_vars(extra: Dictionary = {}) -> Dictionary:
	var v := {
		"butler": ButlerAppearance.display_name(save.get("butler", {}), butler_options),
		"cat": str(save.get("cat", {}).get("name", "")),
		"day": int(save.get("progress", {}).get("day", 1)),
		"work": int(save.get("stats", {}).get("work", 0)),
	}
	if day_run != null:
		v["mouth"] = day_run.mouth_slots()
	v.merge(extra, true)
	return v


func fill(text: String, extra: Dictionary = {}) -> String:
	return Text.fill(text, text_vars(extra))


static func now_iso() -> String:
	var s := Time.get_datetime_string_from_system(false, false)
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var sign := "+" if bias >= 0 else "-"
	bias = absi(bias)
	return "%s%s%02d:%02d" % [s, sign, int(bias / 60.0), bias % 60]


static func _as_array(v: Variant) -> Array:
	return v if v is Array else []
