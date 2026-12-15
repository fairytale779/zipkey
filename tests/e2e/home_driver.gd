## 홈·집 꾸미기 E2E: 홈 화면(말풍선·고양이 터치) → 꾸미기에서 사서 놓기 → 저장 → 홈에 반영.
##   <godot> --path . res://tests/e2e/home_flow.tscn [-- --shots=<폴더>]
extends Node

const SaveData := preload("res://scripts/core/save_data.gd")

var _failures: Array[String] = []
var _shots := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	GameState.save_path_override = "user://e2e_home_save.json"
	await get_tree().process_frame
	GameState.delete_save()
	var cat := {"name": "나비", "body": "short_slim", "pattern": "tabby", "color": "cheese", "white": "socks",
		"eye": "green", "marks": [], "personality": "boss"}
	var butler := {"name": "민수", "job": "jobseeker", "hair": "bob", "hairColor": "brown", "skin": 1, "outfitColor": "gray", "accessories": []}
	_check(GameState.start_new_game(cat, butler) == OK, "새 게임")
	var home: Node = await _goto("home")
	await _hold(10)
	await _shot("home_first")
	_check(home._bubble_text.text != "", "집사 혼잣말")
	home.tap_cat()
	await _hold(4)
	await _shot("home_tap_cat")
	var dec: Node = await _goto("decorate")
	await _hold(3)
	await _shot("decor_start")
	# 코인 없어도 미리보기
	dec.show_slot("furniture")
	dec.try_on("tower")
	await _hold(3)
	_check(dec._room["room"].decor["furniture"].get("id", "") == "tower", "미리보기로 방에 캣타워")
	_check(Decor_placed("furniture") == "furn_none", "미리보기는 저장 안 함")
	await _shot("decor_preview")
	GameState.save["coins"] = 200
	for id in ["room_tulip", "bed_berry", "desk_white", "curtain_pink", "frame", "lights", "tower", "rug_paw"]:
		_check(dec.buy(id), "구매 실패: %s" % id)
	dec.show_slot("furniture")
	await _hold(4)
	await _shot("decor_full")
	_check(int(GameState.save["coins"]) == 200 - 15 - 20 - 12 - 10 - 12 - 14 - 30 - 15, "코인 계산: %d" % GameState.save["coins"])
	var saved := SaveData.read(GameState.save_path())
	_check(saved.get("home", {}).get("placed", {}).get("furniture", "") == "tower", "꾸미기 저장")
	home = await _goto("home")
	await _hold(10)
	_check(home._room["cat"].get_parent() == home._room["overlay"], "캣타워 위 고양이")
	await _shot("home_decorated")
	for id in ["bed_cat", "desk_low", "curtain_mint", "clock", "shelf_books", "hidey", "rug_fish", "monstera"]:
		GameState.save["coins"] = 100
		Decor_buy(id)
	home = await _goto("home")
	await _hold(10)
	await _shot("home_decorated2")
	home._room["room"].show_slots = true
	await _hold(2)
	await _shot("home_slots")
	home._room["room"].show_slots = false
	for m in ["eve", "night"]:
		home._room["room"].mode = m
		await _hold(2)
		await _shot("home_" + m)
	GameState.delete_save()
	_finish()


func Decor_placed(slot: String) -> String:
	var D := preload("res://scripts/core/decor.gd")
	return str(D.placed(GameState.save, GameState.day_data["decor"])[slot])


func Decor_buy(id: String) -> void:
	var D := preload("res://scripts/core/decor.gd")
	_check(D.buy(GameState.save, GameState.day_data["decor"], id), "구매: %s" % id)


func _shot(name: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_shots, name])


func _goto(scene: String) -> Node:
	GameState.goto(scene)
	for i in 120:
		await get_tree().process_frame
		var cur := get_tree().current_scene
		if cur != null and cur.scene_file_path == "res://scenes/%s.tscn" % scene:
			await get_tree().process_frame
			return cur
	_check(false, "화면 못 감: %s" % scene)
	return null


func _hold(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_failures.append(msg)


func _finish() -> void:
	if _failures.is_empty():
		print("E2E HOME OK")
	else:
		for f in _failures:
			printerr("E2E FAIL: " + f)
	get_tree().quit(0 if _failures.is_empty() else 1)
