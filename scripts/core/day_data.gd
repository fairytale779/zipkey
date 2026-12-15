## 하루 루프에 필요한 JSON 묶음을 읽음. GameState 와 테스트가 같이 씀.
extends RefCounted

const JsonData := preload("res://scripts/core/json_data.gd")


## job: 직업 id. jobs.json 에 story·quests·endings 가 있으면 그 파일로 바꾸고, overlay 파일로 일부만 덮어씀.
static func load_all(job: String = "") -> Dictionary:
	var jobs := JsonData.as_dict(JsonData.load_data("jobs"))
	var def: Dictionary = jobs.get(job, {})
	var config := JsonData.as_dict(JsonData.load_data("config"))
	var explore: Dictionary = config.get("explore", {})
	var out := {
		"config": config,
		"items": _arr(JsonData.load_data("items")),
		"slots": _arr(JsonData.load_data("slots")),
		"actions": _arr(JsonData.load_data("actions_night")),
		"personalities": _arr(JsonData.load_data("personalities")),
		"jobs": jobs,
		"settlement": JsonData.as_dict(JsonData.load_data("settlement")),
		"reactions": JsonData.as_dict(JsonData.load_data("dialogues/reactions")),
		"story": JsonData.as_dict(JsonData.load_data(str(def.get("story", "story/ch1")))),
		"daily": JsonData.as_dict(JsonData.load_data("daily")),
		"events": JsonData.as_dict(JsonData.load_data("events")).get("events", []),
		"diary": JsonData.as_dict(JsonData.load_data("diary")),
		"shop": JsonData.as_dict(JsonData.load_data("shop")),
		"endings": JsonData.as_dict(JsonData.load_data(str(def.get("endings", "endings")))),
		"minigames": JsonData.as_dict(JsonData.load_data("minigames")),
		"quests": {
			"main": JsonData.as_dict(JsonData.load_data(str(def.get("quests", "quests/ch1_main")))).get("quests", []),
			"pool": JsonData.as_dict(JsonData.load_data("quests/pool")).get("quests", []),
		},
		"decor": JsonData.as_dict(JsonData.load_data("decor")),
		"home": JsonData.as_dict(JsonData.load_data("home")),
		"npcs": JsonData.as_dict(JsonData.load_data("npcs")).get("npcs", []),
		"map": JsonData.as_dict(JsonData.load_data(str(explore.get("map", "maps/ch1_alley")))),
		"spawns": JsonData.as_dict(JsonData.load_data(str(explore.get("spawns", "spawns_ch1")))),
	}
	var over := overlay(job)
	over.erase("strings")
	over.erase("note")
	return merge(out, over)


## 직업별 덮어쓰기 묶음. strings 는 GameState 가 따로 씀.
static func overlay(job: String) -> Dictionary:
	var def: Dictionary = JsonData.as_dict(JsonData.load_data("jobs")).get(job, {})
	return JsonData.as_dict(JsonData.load_data(str(def["overlay"]))) if def.has("overlay") else {}


## over 를 base 위에 덮음. 사전은 안쪽까지, 목록은 id(일기는 when)가 같은 것끼리 덮고 없으면 덧붙임.
## id 가 없는 목록(대사 등)은 통째로 바꿈.
static func merge(base: Variant, over: Variant) -> Variant:
	if base is Dictionary and over is Dictionary:
		var d: Dictionary = base.duplicate()
		for k in over:
			d[k] = merge(base[k], over[k]) if base.has(k) else over[k]
		return d
	if base is Array and over is Array and not over.is_empty() and over.all(func(x: Variant) -> bool: return _key(x) != ""):
		var a: Array = base.duplicate()
		for x in over:
			var at := -1
			for i in a.size():
				if _key(a[i]) == _key(x):
					at = i
					break
			if at >= 0:
				a[at] = merge(a[at], x)
			else:
				a.append(x)
		return a
	return over


static func _key(x: Variant) -> String:
	if not x is Dictionary:
		return ""
	return str(x["id"]) if x.has("id") else ("when:" + str(x["when"]) if x.has("when") else "")


static func _arr(v: Variant) -> Array:
	return v if v is Array else []
