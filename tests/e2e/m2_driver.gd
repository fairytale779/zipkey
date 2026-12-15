## M2 E2E: 1일차를 처음부터 끝까지 실제 화면으로 진행하고 결산 수치를 데이터와 비교.
##   <godot> --path . res://tests/e2e/m2_flow.tscn
## 별도 저장 파일(user://e2e_m2_save.json), 난수 시드 고정.
extends Node

const SaveData := preload("res://scripts/core/save_data.gd")
const Stats := preload("res://scripts/core/stats.gd")

var _failures: Array[String] = []


func _ready() -> void:
	GameState.save_path_override = "user://e2e_m2_save.json"
	GameState.rng_seed = 20261214
	await get_tree().process_frame
	await _run()
	_finish()


func _run() -> void:
	GameState.delete_save()
	var cat := {"name": "나비", "body": "short_slim", "pattern": "cow", "color": "black", "white": "none",
		"eye": "yellow", "marks": ["mustache_r"], "personality": "cuddly"}
	var butler := {"name": "", "job": "jobseeker", "hair": "short", "hairColor": "black", "skin": 0, "outfitColor": "gray", "accessories": ["glasses"]}
	_check(GameState.start_new_game(cat, butler) == OK, "새 게임 저장 실패")
	var start_stats: Dictionary = GameState.save["stats"].duplicate()

	var home: Node = await _goto("home")
	await _hold(3)
	home.start_day()

	# 아침
	var morning: Node = await _wait_scene("morning")
	_check(morning.lines.size() >= 3, "아침 대사 부족: %d" % morning.lines.size())
	await _hold(3)
	for i in morning.lines.size():
		if get_tree().current_scene != morning:
			break
		morning.advance()
		await _hold(1)
	_check(morning.cards_shown, "오늘의 의뢰 카드가 안 나옴")
	await _hold(3)
	morning.advance()

	# 낮 탐색: 화면 터치로 뒤지기 + 지도 이동
	var ex: Node = await _wait_scene("explore")
	var run: RefCounted = GameState.day_run
	_check(ex.where_is("fish") == "fishshop.fish", "1일차 고정 생선 위치: %s" % ex.where_is("fish"))
	await _hold(10)
	# 지도 → 생선가게 핀 터치 → 생선 상자 터치
	ex.toggle_map()
	await _hold(2)
	_check(ex.view == "town", "지도로 안 바뀜")
	await _touch(ex._town.global_position + ex._town.node_pos("fishshop"), 2)
	await _until(func() -> bool: return ex.place_id == "fishshop" and not ex.busy, 600)
	_check(ex.place_id == "fishshop", "지도 터치로 생선가게에 못 감: %s" % ex.place_id)
	if ex._dog_t >= 0.0:
		ex.hide_from_dog()
	await _hold(2)
	var rr: Array = ex._spot_def("fish")["rect"]
	await _touch(ex._place.global_position + Vector2(rr[0] + rr[2] / 2.0, rr[1] + rr[3] / 2.0) * 2.0, 2)
	await _until(func() -> bool: return run.carried.has("fish"), 120)
	_check(run.carried.has("fish"), "생선 상자를 눌러도 생선을 못 찾음")
	_check(ex.time_left < float(run.explore_time()) - 2.5, "이동에 시간이 안 듦: %s" % ex.time_left)
	ex.dog_appears()
	await _hold(3)
	ex.hide_from_dog()
	_check(run.carried.has("fish"), "숨었는데 뺏김")
	await _hold(5)
	ex.debug_pick("flyer_job")
	ex.debug_pick("coin")
	ex.debug_pick("bottlecap")
	_check(run.carried == ["fish", "flyer_job", "bottlecap"], "입에 문 것: %s" % [run.carried])
	# 개에게 들키면 하나 떨어뜨리고, 그 장소에 다시 생김
	var before: int = run.carried.size()
	ex.dog_appears()
	ex._dog_t = 0.0
	await _hold(3)
	_check(run.carried.size() == before - 1 or GameState.day_data["config"]["explore"]["dogDetectChance"] < 1, "개에게 안 뺏김")
	var lost := ""
	for id in ["fish", "flyer_job", "bottlecap"]:
		if not run.carried.has(id):
			lost = id
	var here := false
	for k in ex.spots:
		if str(k).begins_with(ex.place_id + ".") and ex.spots[k].any(func(it: Dictionary) -> bool: return it["id"] == lost):
			here = true
	_check(lost != "" and here, "떨어뜨린 물건 %s 이 이 장소(%s)에 없음" % [lost, ex.place_id])
	ex.debug_pick(lost)
	_check(run.carried.size() == before, "다시 주움")
	_check(ex.debug_pick("bug") == "full", "입 슬롯 3칸 초과")
	_check(run.coins_earned >= 1, "동전")
	await _hold(5)
	ex.finish()

	# 저녁 배치
	var ev: Node = await _wait_scene("evening")
	await _hold(3)
	_check(ev.place("pillow", "flyer_job"), "베개에 배치 실패")
	_check(ev.place("floor", "fish"), "바닥에 배치 실패")
	_check(not ev.place("desk", "coin"), "동전이 배치됨")
	await _hold(3)
	var res: Array = ev.come_home()
	_check(res.size() == 2, "판정 결과 수: %d" % res.size())
	_check(res[0]["slot"] == "pillow" and res[0]["found"], "베개 위는 100%% 발견")
	await _hold(3)
	var expected := start_stats.duplicate()
	for r in res:
		_expect_add(expected, r)
	ev.to_night()

	# 밤 케어
	var nt: Node = await _wait_scene("night")
	await _hold(3)
	_check(run.ap_left() == 3, "취준생 행동력 3: %d" % run.ap_left())
	for id in ["greet", "kneading", "kneading"]:
		var r: Dictionary = nt.do_action(id)
		_check(not r.is_empty(), "행동 실패: " + id)
		_expect_add(expected, r)
		await _hold(2)
	_check(run.ap_left() == 0, "행동력이 남음")
	# 애교쟁이 ×1.5: 마중 친밀도 4→6, 꾹꾹이 6→9, 두 번째 6×1.5×0.5=4.5→5
	_check(nt.last_result["deltas"].get("mental", 0) == 5 or expected["mental"] >= 100, "두 번째 꾹꾹이 반복 페널티: %s" % [nt.last_result])
	var e: Dictionary = nt.sleep()
	_check(not e.get("autoZoomies", false), "애교쟁이인데 우다다")
	await _hold(3)
	GameState.goto("settlement")

	# 결산
	var st: Node = await _wait_scene("settlement")
	await _hold(5)
	var sm: Dictionary = st.summary
	for k in GameState.get_config("stats.order", []):
		var want := int(expected.get(k, 0)) - int(start_stats.get(k, 0))
		_check(int(sm["deltas"][k]) == want, "결산 %s: %s (기대 %d)" % [k, sm["deltas"][k], want])
	_check(int(sm["bond"]) == int(expected["bond"]) - int(start_stats["bond"]), "친밀도 변화: %s" % sm["bond"])
	_check(sm["coins"] == run.coins_earned, "코인")
	_check(st.confirm(), "결산 저장 실패")

	await _wait_scene("home")
	var saved := SaveData.read(GameState.save_path())
	_check(saved["progress"]["day"] == 2, "다음 날로 안 넘어감: %s" % saved["progress"]["day"])
	for k in expected:
		_check(int(saved["stats"][k]) == int(expected[k]), "저장된 %s: %s (기대 %s)" % [k, saved["stats"][k], expected[k]])
	_check(saved["history"]["lastNightActions"] == ["greet", "kneading", "kneading"], "어젯밤 행동 기록")
	_check(saved["collection"]["treasures"].has("bottlecap"), "병뚜껑 수집 등록")
	_check(saved["inventory"].has("bottlecap"), "병뚜껑은 보물 상자에")
	print("E2E M2 결산: %s 코인 +%d, 힌트: %s" % [sm["deltas"], sm["coins"], GameState.fill(str(GameState.day_data["settlement"]["bondHints"][0]["text"]))])
	await _hold(5)
	GameState.delete_save()


func _touch(pos: Vector2, frames: int) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = true
	Input.parse_input_event(e)
	await _hold(frames)
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.position = pos
	up.pressed = false
	Input.parse_input_event(up)
	await _hold(1)


func _expect_add(expected: Dictionary, r: Dictionary) -> void:
	for k in r.get("deltas", {}):
		expected[k] = int(expected.get(k, 0)) + int(r["deltas"][k])


func _goto(scene: String) -> Node:
	GameState.goto(scene)
	return await _wait_scene(scene)


func _wait_scene(scene: String) -> Node:
	for i in 90:
		await get_tree().process_frame
		var cur := get_tree().current_scene
		if cur != null and cur.scene_file_path == "res://scenes/%s.tscn" % scene:
			await get_tree().process_frame
			return cur
	_check(false, "화면에 도달하지 못함: " + scene)
	_finish()
	return null


func _until(cond: Callable, frames: int) -> void:
	for i in frames:
		if cond.call():
			return
		await get_tree().physics_frame


func _hold(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_failures.append(msg)


func _finish() -> void:
	if _failures.is_empty():
		print("E2E M2 OK")
	else:
		for f in _failures:
			printerr("E2E FAIL: " + f)
	get_tree().quit(0 if _failures.is_empty() else 1)
