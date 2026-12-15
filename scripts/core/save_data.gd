## 저장 데이터 생성·직렬화·마이그레이션·파일 입출력 (§14).
## 경로는 인자로 받음 (테스트에서 별도 파일 사용).
extends RefCounted

const JsonData := preload("res://scripts/core/json_data.gd")

## 저장 구조 버전. 구조가 바뀌면 올리고 MIGRATIONS 에 (이전버전 → 변환함수) 추가.
const VERSION := 1
const REQUIRED_KEYS: Array[String] = ["version", "cat", "butler", "progress", "stats"]

## { from_version: Callable(save) -> save }. 아직 없음.
static var MIGRATIONS := {}


## cat 에는 "title" 이 들어 있어야 함 (도감 자동 등록).
static func create_new(cat: Dictionary, butler: Dictionary, jobs: Dictionary, config: Dictionary, now_iso: String, today: String) -> Dictionary:
	var job: Dictionary = jobs.get(butler.get("job", ""), {})
	var explore: Dictionary = config["explore"]
	var start: Dictionary = config["newGame"]
	var title := str(cat.get("title", ""))
	var stats: Dictionary = job.get("stats", {})
	return {
		"version": VERSION,
		"updatedAt": now_iso,
		"cat": cat.duplicate(true),
		"butler": butler.duplicate(true),
		"progress": {"chapter": start["chapter"], "day": start["day"], "mode": "story"},
		"stats": stats.duplicate(true),
		"coins": start["coins"],
		"upgrades": {
			"jump": start["jumpLevel"],
			"mouth": explore["baseMouthSlots"],
			"exploreTime": explore["baseTimeSec"],
			"sniff": explore["sniffPerDay"],
		},
		"inventory": [],
		"flags": {},
		"collection": {"cats": [], "treasures": [], "titles": [title] if not title.is_empty() else []},
		"history": {"lastNightActions": []},
		"dailyLimit": {"date": today, "playedToday": 0},
	}


## 이야기를 끝낸 기록에서 새로 시작할 때 이어지는 것: 집 꾸미기와 도감(냥이·보물·칭호).
static func carry_over(old: Dictionary, fresh: Dictionary) -> void:
	if old.has("home"):
		fresh["home"] = old["home"].duplicate(true)
	for k in old.get("collection", {}):
		var list: Array = fresh["collection"].get(k, [])
		for id in old["collection"][k]:
			if not list.has(id):
				list.append(id)
		fresh["collection"][k] = list


static func to_text(save: Dictionary) -> String:
	return JSON.stringify(save, "  ", false)


## 읽을 수 없거나(깨짐, 더 최신 버전) 필수 키가 없으면 {}.
static func from_text(text: String) -> Dictionary:
	var parsed: Variant = JsonData.parse(text, "save")
	if not parsed is Dictionary:
		return {}
	var save := migrate(parsed)
	return save if is_valid(save) else {}


static func migrate(save: Dictionary) -> Dictionary:
	var v := int(save.get("version", 0))
	if v < 1 or v > VERSION:
		return {}
	while v < VERSION:
		if not MIGRATIONS.has(v):
			push_error("저장 마이그레이션 없음: v%d" % v)
			return {}
		save = MIGRATIONS[v].call(save)
		v += 1
		save["version"] = v
	return save


static func is_valid(save: Dictionary) -> bool:
	for k in REQUIRED_KEYS:
		if not save.has(k):
			return false
	return true


## 임시 파일에 쓰고 교체. 기존 파일은 .bak 으로 남김.
static func write(path: String, save: Dictionary) -> Error:
	var tmp := path + ".tmp"
	var bak := path + ".bak"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(to_text(save))
	f.close()
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		var e1 := DirAccess.rename_absolute(path, bak)
		if e1 != OK:
			return e1
	return DirAccess.rename_absolute(tmp, path)


## 본 파일이 없거나 깨졌으면 .bak 시도. 둘 다 안 되면 {}.
static func read(path: String) -> Dictionary:
	for p in [path, path + ".bak"]:
		if FileAccess.file_exists(p):
			var save := from_text(FileAccess.get_file_as_string(p))
			if not save.is_empty():
				return save
	return {}


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


static func delete(path: String) -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
