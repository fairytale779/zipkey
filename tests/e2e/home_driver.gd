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
	_check(home._bubbles["butler"].size.y < 70, "첫 말풍선 높이: %s" % home._bubbles["butler"].size)
	_check(home._bubbles["butler"].visible and home._bubbles["butler"].text.text != "", "집사 혼잣말")
	_check(Sound.current_music == "home" and Sound._music.stream != null, "홈 음악: %s" % Sound.current_music)
	home.tap_cat()
	_check(Sound.played.has("meow"), "야옹 소리")
	await _hold(20)
	await _shot("home_tap_cat")
	_check(home._bubbles["cat"].visible and not home._bubbles["butler"].visible, "고양이가 말하면 고양이 말풍선만")
	await _wait_ms(250)
	# 침대를 진짜로 눌러 봄
	var br: Rect2 = home._room["room"].tap_rect("bed")
	await _touch(home._room["holder"].global_position + br.position + Vector2(20, br.size.y * 0.5))
	await _wait_ms(700)
	_check(home.acting == "bed", "침대 누르기: '%s'" % home.acting)
	await _shot("home_bed")
	await _wait_ms(5000)
	_check(home.acting == "" and home._room["cat"].position.distance_to(home._cat_home) < 2, "고양이 제자리로")
	await _each_furniture(home, ["desk", "window", "wall", "rug", "plant"], "a")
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
	await _each_furniture(home, ["furniture", "shelf", "desk", "bed"], "b")
	for id in ["bed_cat", "desk_low", "curtain_mint", "clock", "shelf_books", "hidey", "rug_fish", "monstera"]:
		GameState.save["coins"] = 100
		Decor_buy(id)
	home = await _goto("home")
	await _hold(10)
	await _shot("home_decorated2")
	await _each_furniture(home, ["bed", "wall", "furniture", "shelf"], "c")
	home._room["room"].show_slots = true
	await _hold(2)
	await _shot("home_slots")
	home._room["room"].show_slots = false
	for m in ["eve", "night"]:
		home._room["room"].mode = m
		await _hold(2)
		await _shot("home_" + m)
	await _settings()
	GameState.delete_save()
	_finish()


## 설정: 소리 크기가 바로 바뀌고, 다시 읽어도 남아 있는지. 진짜 설정 파일은 안 건드림.
func _settings() -> void:
	Sound.path_override = "user://e2e_settings.json"
	DirAccess.remove_absolute(Sound.settings_path())
	Sound.load_settings()
	preload("res://scripts/ui/settings.gd").back_to = "home"
	var st: Node = await _goto("settings")
	await _hold(3)
	_check(Sound.current_music == "home", "설정에서도 음악이 이어짐")
	var bus := AudioServer.get_bus_index("Music")
	_check(not AudioServer.is_bus_mute(bus), "처음엔 소리 켜짐")
	st._chips["music"]["off"].pressed.emit()
	await _hold(3)
	await _shot("settings")
	_check(AudioServer.is_bus_mute(bus) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Sfx")), "음악만 끔")
	_check(Sound.played.back() == "tap", "칩 누르는 소리")
	Sound.settings = {}
	Sound.load_settings()
	_check(GameState.go_back() == "home", "설정에서 뒤로 가기는 열었던 곳으로")
	await _hold(5)
	_check(GameState.go_back() == "title", "홈에서 뒤로 가기는 타이틀로")
	await _hold(5)
	_check(Sound.settings["music"] == "off" and Sound.settings["sfx"] == "mid", "설정 저장: %s" % Sound.settings)
	var title: Node = await _goto("title")
	await _hold(3)
	await _shot("title_settings")
	_check(title._settings_button.visible, "타이틀 설정 버튼")
	DirAccess.remove_absolute(Sound.settings_path())
	Sound.path_override = ""
	Sound.load_settings()


## 가구마다 눌러 보고, 말풍선 둘이 안 겹치고 화면 안에 있는지 확인.
func _each_furniture(home: Node, slots: Array, tag: String) -> void:
	for s in slots:
		await _wait_ms(220)
		home.tap_furniture(s)
		await _wait_ms(650)
		_check(home.acting == s, "가구 반응: %s" % s)
		var shown: Array = home._bubbles.values().filter(func(b: Control) -> bool: return b.visible)
		_check(not shown.is_empty(), "%s 말풍선" % s)
		var area := Rect2(Vector2.ZERO, home._room["overlay"].size)
		for b in shown:
			var bc: Control = home._room["butler"]
			var face := Rect2(bc.global_position - home._room["overlay"].global_position, Vector2(bc.size.x, bc.size.y * 0.5)).grow(-6)
			_check(not face.intersects(Rect2(b.position, b.size)), "%s 말풍선이 집사 얼굴을 안 가림" % s)
			_check(area.encloses(Rect2(b.position, b.size)), "%s 말풍선이 방 안: %s" % [s, Rect2(b.position, b.size)])
		if shown.size() == 2:
			_check(not Rect2(shown[0].position, shown[0].size).intersects(Rect2(shown[1].position, shown[1].size)), "%s 말풍선 안 겹침" % s)
		await _shot("furn_%s_%s" % [tag, s])


func _wait_ms(ms: int) -> void:
	await get_tree().create_timer(ms / 1000.0).timeout


func _touch(pos: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = pos
		e.pressed = pressed
		Input.parse_input_event(e)
		await _hold(1)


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
