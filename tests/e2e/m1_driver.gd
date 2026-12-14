## M1 E2E: 실제 화면을 순서대로 조작. 별도 저장 파일(user://e2e_save.json) 사용.
##   1단계: <godot> --path . res://tests/e2e/m1_flow.tscn -- --phase=create
##   2단계: <godot> --path . res://tests/e2e/m1_flow.tscn -- --phase=resume   (새 프로세스 = 앱 재시작)
extends Node

var _failures: Array[String] = []


func _ready() -> void:
	var phase := "create"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--phase="):
			phase = a.trim_prefix("--phase=")
	GameState.save_path_override = "user://e2e_save.json"
	await get_tree().process_frame
	if phase == "create":
		await _run_create()
	else:
		await _run_resume()
	_finish(phase)


func _run_create() -> void:
	GameState.delete_save()
	var title: Node = await _goto("title")
	_check(not title.continue_visible(), "새 게임인데 이어하기가 보임")
	title.start_new()

	var cc: Node = await _wait_scene("cat_creator")
	_check(cc.submit() == false, "이름 없이 다음으로 넘어감")
	cc.apply_preset(0)
	cc.set_cat_name("나비")
	cc.toggle_mark("chin_dot", true)
	cc.toggle_mark("nose_dot", true)
	_check(cc.cat["marks"].size() == 2, "마크가 2개를 넘음: %s" % [cc.cat["marks"]])
	cc.toggle_mark("chin_dot", false)
	cc.set_personality("cuddly")
	await _hold(3)
	_check(cc.submit(), "고양이 제출 실패")

	var bc: Node = await _wait_scene("butler_creator")
	bc.set_layer("hair", "ponytail")
	bc.set_layer("hairColor", "pink")
	bc.toggle_accessory("glasses", true)
	await _hold(3)
	_check(bc.submit(), "집사 제출 실패")

	await _wait_scene("home")
	_check(FileAccess.file_exists(GameState.save_path()), "저장 파일 없음")
	_check(GameState.save["cat"]["title"] == "mustache_gentleman", "칭호: %s" % GameState.save["cat"]["title"])
	await _hold(3)


func _run_resume() -> void:
	_check(GameState.save.is_empty(), "새 프로세스인데 메모리에 기록이 있음")
	var title: Node = await _goto("title")
	_check(title.continue_visible(), "이어하기 버튼이 없음")
	await _hold(3)
	title.continue_game()
	await _wait_scene("home")
	var s := GameState.save
	_check(s["cat"]["name"] == "나비", "고양이 이름: %s" % s["cat"]["name"])
	_check(s["cat"]["marks"] == ["mustache_r"], "마크: %s" % [s["cat"]["marks"]])
	_check(s["cat"]["personality"] == "cuddly", "성격: %s" % s["cat"]["personality"])
	_check(s["butler"]["name"] == "", "집사 이름: %s" % s["butler"]["name"])
	_check(s["butler"]["hair"] == "ponytail" and s["butler"]["hairColor"] == "pink", "집사 헤어")
	_check(s["butler"]["accessories"] == ["glasses"], "액세서리: %s" % [s["butler"]["accessories"]])
	_check(s["stats"]["mental"] == 25 and typeof(s["stats"]["mental"]) == TYPE_INT, "멘탈: %s" % s["stats"]["mental"])
	await _hold(5)
	GameState.delete_save()


func _goto(scene: String) -> Node:
	GameState.goto(scene)
	return await _wait_scene(scene)


func _wait_scene(scene: String) -> Node:
	for i in 60:
		await get_tree().process_frame
		var cur := get_tree().current_scene
		if cur != null and cur.scene_file_path == "res://scenes/%s.tscn" % scene:
			await get_tree().process_frame
			return cur
	_check(false, "화면에 도달하지 못함: " + scene)
	_finish("timeout")
	return null


func _hold(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_failures.append(msg)


func _finish(phase: String) -> void:
	if _failures.is_empty():
		print("E2E %s OK" % phase)
	else:
		for f in _failures:
			printerr("E2E FAIL: " + f)
	get_tree().quit(0 if _failures.is_empty() else 1)
