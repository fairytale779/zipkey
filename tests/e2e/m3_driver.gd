## M3 E2E: 챕터 1을 1일차부터 14일차 엔딩까지 실제 화면으로 진행.
##   <godot> --path . res://tests/e2e/m3_flow.tscn [-- --shots=<폴더>]
## 확인: 의뢰(2), 머리끈·상점(3), 비(5), 서류 탈락 → 재도전 → 합격(8), 선택(9), 곁에 있기(10),
##       멘탈 하락(11), 면접 연습(12), 골골송 2배(13), USB 배달(14) → 엔딩 → 홈.
## 별도 저장 파일(user://e2e_m3_save.json), 난수 시드 고정.
extends Node

const SaveData := preload("res://scripts/core/save_data.gd")
const Town := preload("res://scripts/core/town.gd")

var _failures: Array[String] = []
var _shots := ""
var run: RefCounted


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	GameState.save_path_override = "user://e2e_m3_save.json"
	GameState.rng_seed = 777
	await get_tree().process_frame
	await _run()
	_finish()


func _run() -> void:
	GameState.delete_save()
	var cat := {"name": "나비", "body": "short_slim", "pattern": "tabby", "color": "cheese", "white": "socks",
		"eye": "green", "marks": [], "personality": "boss"}
	var butler := {"name": "민수", "job": "jobseeker", "hair": "bob", "hairColor": "brown", "skin": 1, "outfitColor": "gray", "accessories": []}
	_check(GameState.start_new_game(cat, butler) == OK, "새 게임 저장 실패")

	var day := 1
	var guard := 0
	while not GameState.chapter_done() and guard < 20:
		guard += 1
		day = int(GameState.save["progress"]["day"])
		await _before_day(day)
		var home: Node = await _goto("home")
		home.start_day()
		run = GameState.day_run
		await _morning(day)
		match run.daytime():
			"interview":
				await _interview()
			"delivery":
				await _delivery()
				continue
			_:
				await _explore(day)
		await _evening()
		await _night(day)
		await _settle(day)

	_check(GameState.chapter_done(), "엔딩까지 못 감 (마지막 %d일차)" % day)
	var en: Node = await _wait_scene("ending")
	await _shot("ending")
	_check(en.ending.get("id") == "pass", "합격 엔딩 기대: %s" % en.ending.get("id"))
	_check(GameState.save["flags"].get("ch1_bonus", false), "보너스 장면 (연애운 40↑)")
	_check(GameState.butler_looks().has("suit"), "엔딩 정장")
	for i in en.lines.size():
		if get_tree().current_scene != en:
			break
		en.advance()
		await _hold(1)
	await _wait_scene("home")
	await _shot("home_after")
	var saved := SaveData.read(GameState.save_path())
	_check(saved["flags"].get("usb_delivered", false), "USB 배달 저장")
	_check(saved["flags"].get("docs_passed", false), "서류 합격 저장")
	_check(saved["collection"]["cats"].has("cheese_boss"), "치즈 대장 도감")
	print("E2E M3 엔딩: %s, 스탯 %s, 코인 %d" % [saved["flags"]["ch1_ending"], saved["stats"], saved["coins"]])
	GameState.delete_save()


## 날마다 시작 전 조정 (분기 확인용).
func _before_day(day: int) -> void:
	var s: Dictionary = GameState.save
	match day:
		3:
			# 상점: 점프력 Lv2
			s["coins"] = int(s["coins"]) + 30
			var shop: Node = await _goto("shop")
			await _shot("shop")
			_check(shop.buy("jump"), "점프력 구매 실패")
			_check(int(GameState.save["upgrades"]["jump"]) == 2, "점프력 2단계")
		8:
			# 첫 도전은 일부러 떨어뜨리고, 재도전 때 합격
			s["stats"]["work"] = 45 if s["flags"].get("docs_failed", false) else 10
		14:
			# 합격 + 보너스 엔딩이 나오도록 (USB 배달 성공 전제)
			s["stats"]["social"] = 62
			s["stats"]["love"] = 45


func _morning(day: int) -> void:
	var m: Node = await _wait_scene("morning")
	if day in [1, 8, 9, 11, 14]:
		await _shot("d%02d_morning" % day)
	if day == 11:
		_check(int(run.morning_deltas.get("mental", 0)) <= -10, "11일차 멘탈 하락: %s" % [run.morning_deltas])
	if day == 8:
		var want := "pass" if GameState.save["flags"].get("docs_failed", false) else "fail"
		_check(run.check_result == want, "8일차 서류 결과 %s (기대 %s)" % [run.check_result, want])
	for i in 40:
		if get_tree().current_scene != m:
			return
		if m.choice_pending:
			await _shot("d09_choice")
			m.choose("charm")
		else:
			m.advance()
		await _hold(1)


func _explore(day: int) -> void:
	var ex: Node = await _wait_scene("explore")
	await _hold(3)
	if day == 1:
		await _shot("d01_place")
		ex.toggle_map()
		await _hold(2)
		await _shot("d01_town")
		for pid in ["fishshop", "board", "rooftop"]:
			await _visit(ex, pid)
			await _shot("d01_" + pid)
	if day == 2:
		ex.go_to("alley")
		await _until(func() -> bool: return ex.place_id == "alley" and not ex.busy, 900)
		if ex._dog_t >= 0.0:
			ex.hide_from_dog()
		await _hold(2)
		_check(run.request_state == "active", "치즈 대장 의뢰를 못 받음: %s" % run.request_state)
		await _shot("d02_request")
		await _skip_dialog(ex)
		_check(ex.debug_pick("flyer_job") == "carried", "구인 전단지")
		_check(ex.talk_npc() == "done", "의뢰 완료")
		await _skip_dialog(ex)
		_check(run.coins_earned >= 13, "의뢰 보상 (대장 기질 ×1.3)")
	if day == 3:
		_check(ex.where_is("hairtie") == "store.table", "머리끈 위치: %s" % ex.where_is("hairtie"))
		ex.go_to("store")
		await _until(func() -> bool: return ex.place_id == "store" and not ex.busy, 900)
		if ex._dog_t >= 0.0:
			ex.hide_from_dog()
		await _hold(2)
		var r: String = await ex.search("table")
		_check(r == "carried" and run.flags.get("got_hairtie", false), "머리끈 줍기: %s" % r)
		await _shot("d03_store")
	if day == 5:
		_check(ex.rain and ex.closed.has("rooftop") and not ex.closed.has("board"), "비 오는 날 닫힘: %s" % [ex.closed])
		for k in ex.spots:
			_check(not ex.closed.has(str(k).get_slice(".", 0)), "닫힌 곳에 아이템: %s" % k)
		ex.toggle_map()
		await _hold(2)
		await _shot("d05_rain")
		ex.go_to("rooftop")
		await _hold(2)
		_check(ex.place_id == "home", "비 오는데 옥상으로 감")
	if day == 6:
		ex.dog_appears()
		await _hold(4)
		await _shot("d06_dog")
		ex.hide_from_dog()
	# 아이템 두 개쯤 줍기
	for id in ex.item_ids().duplicate():
		if run.carried.size() >= 2:
			break
		if id != "coin":
			ex.debug_pick(id)
	await _hold(2)
	ex.finish()


func _visit(ex: Node, pid: String) -> void:
	ex.go_to(pid)
	await _until(func() -> bool: return ex.place_id == pid and not ex.busy, 900)
	if ex._dog_t >= 0.0:
		ex.hide_from_dog()
	await _hold(3)


func _skip_dialog(ex: Node) -> void:
	for i in 10:
		if ex._dialog_lines.is_empty():
			return
		ex.advance_dialog()
		await _hold(1)


func _interview() -> void:
	var iv: Node = await _wait_scene("interview")
	await _hold(3)
	await _shot("d12_interview")
	for q in 3:
		await _until(func() -> bool: return iv.current_is_good(), 400)
		_check(iv.meow(), "좋은 답에 냥 실패 (%d번)" % q)
		await _hold(2)
	_check(iv.done and iv.correct == 3, "면접 연습 3/3: %d" % iv.correct)
	await _shot("d12_result")
	iv._meow.pressed.emit()


func _delivery() -> void:
	var ex: Node = await _wait_scene("explore")
	await _hold(3)
	_check(ex.mode == "delivery" and run.carried == ["usb"], "배달 모드")
	await _shot("d14_town")
	for i in 3000:
		if ex.finished:
			break
		if ex._dog_t >= 0.0:
			await _hold(3)
			await _shot("d14_dog")
			ex.hide_from_dog()
		elif not ex.busy and ex._dialog_lines.is_empty():
			if not run.carried.has("usb"):
				ex.debug_pick("usb")
			ex.go_to("company")
		await get_tree().physics_frame
	_check(ex.delivery_result == "success", "USB 배달 실패 (남은 시간 %s)" % ex.time_left)
	await _hold(3)
	await _shot("d14_done")
	ex._hud["result"].pressed.emit()
	var st: Node = await _wait_scene("settlement")
	_check(run.is_chapter_end(), "14일차는 챕터 끝")
	await _shot("d14_settlement")
	_check(st.confirm(), "마지막 결산 저장 실패")


func _evening() -> void:
	var ev: Node = await _wait_scene("evening")
	await _hold(2)
	for it in run.carried.duplicate():
		if ev.place("pillow", it):
			break
	ev.come_home()
	await _hold(2)
	ev.to_night()


func _night(day: int) -> void:
	var nt: Node = await _wait_scene("night")
	await _hold(2)
	if day == 10:
		_check(run.action_available("stay_by"), "10일차 곁에 있기")
		_check(not nt.do_action("stay_by").is_empty(), "곁에 있기 실패")
		await _shot("d10_night")
	if day == 13:
		var r: Dictionary = nt.do_action("purring")
		var want: float = 2.0 * run.peffect("emotionCareMul", 1.0) * run.peffect("cuteActionMul", 1.0)
		_check(is_equal_approx(float(r.get("mult", 0)), want), "13일차 골골송 2배: %s (기대 배율 %s)" % [r, want])
	for id in ["greet", "kneading"]:
		if run.ap_left() > 0 and run.action_available(id):
			nt.do_action(id)
	nt.sleep()
	await _hold(2)
	GameState.goto("settlement")


func _settle(day: int) -> void:
	var st: Node = await _wait_scene("settlement")
	await _hold(2)
	if day == 8 and run.repeat_day:
		await _shot("d08_retry")
	_check(st.confirm(), "%d일차 결산 저장 실패" % day)
	await _wait_scene("home")


func _shot(name: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_shots, name])


func _goto(scene: String) -> Node:
	GameState.goto(scene)
	return await _wait_scene(scene)


func _wait_scene(scene: String) -> Node:
	for i in 120:
		await get_tree().process_frame
		var cur := get_tree().current_scene
		if cur != null and cur.scene_file_path == "res://scenes/%s.tscn" % scene:
			await get_tree().process_frame
			return cur
	_check(false, "화면에 도달하지 못함: %s (지금 %s)" % [scene, get_tree().current_scene.scene_file_path if get_tree().current_scene else "?"])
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
		print("E2E M3 OK")
	else:
		for f in _failures:
			printerr("E2E FAIL: " + f)
	get_tree().quit(0 if _failures.is_empty() else 1)
