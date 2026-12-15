## 하루 루프에 필요한 JSON 묶음을 읽음. GameState 와 테스트가 같이 씀.
extends RefCounted

const JsonData := preload("res://scripts/core/json_data.gd")


static func load_all() -> Dictionary:
	var config := JsonData.as_dict(JsonData.load_data("config"))
	var explore: Dictionary = config.get("explore", {})
	return {
		"config": config,
		"items": _arr(JsonData.load_data("items")),
		"slots": _arr(JsonData.load_data("slots")),
		"actions": _arr(JsonData.load_data("actions_night")),
		"personalities": _arr(JsonData.load_data("personalities")),
		"jobs": JsonData.as_dict(JsonData.load_data("jobs")),
		"settlement": JsonData.as_dict(JsonData.load_data("settlement")),
		"reactions": JsonData.as_dict(JsonData.load_data("dialogues/reactions")),
		"story": JsonData.as_dict(JsonData.load_data("story/ch1")),
		"daily": JsonData.as_dict(JsonData.load_data("daily")),
		"events": JsonData.as_dict(JsonData.load_data("events")).get("events", []),
		"diary": JsonData.as_dict(JsonData.load_data("diary")),
		"shop": JsonData.as_dict(JsonData.load_data("shop")),
		"endings": JsonData.as_dict(JsonData.load_data("endings")),
		"minigames": JsonData.as_dict(JsonData.load_data("minigames")),
		"quests": {
			"main": JsonData.as_dict(JsonData.load_data("quests/ch1_main")).get("quests", []),
			"pool": JsonData.as_dict(JsonData.load_data("quests/pool")).get("quests", []),
		},
		"decor": JsonData.as_dict(JsonData.load_data("decor")),
		"home": JsonData.as_dict(JsonData.load_data("home")),
		"npcs": JsonData.as_dict(JsonData.load_data("npcs")).get("npcs", []),
		"map": JsonData.as_dict(JsonData.load_data(str(explore.get("map", "maps/ch1_alley")))),
		"spawns": JsonData.as_dict(JsonData.load_data(str(explore.get("spawns", "spawns_ch1")))),
	}


static func _arr(v: Variant) -> Array:
	return v if v is Array else []
