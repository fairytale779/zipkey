## M3 E2E: 챕터 1을 1일차부터 14일차 엔딩까지 실제 화면으로 진행 (기획서 v1.1 퀘스트 시스템).
##   <godot> --path . res://tests/e2e/m3_flow.tscn [-- --shots=<폴더> --job=<직업 id>]
## 날마다 아침 "오늘의 의뢰" 카드를 보고, 의뢰를 사람처럼 하나씩 해결함:
##   물어오기·킁킁 찾기 → 배달(장소·NPC·저녁 슬롯), NPC 말 걸기, 몰래 통과, 밤 케어, 미니게임(사냥 놀이·면접·월요병).
## 결산에서 그날 의뢰가 전부 끝났는지 확인. 별도 저장 파일, 난수 시드 고정.
extends Node

const SaveData := preload("res://scripts/core/save_data.gd")
const Town := preload("res://scripts/core/town.gd")
const Quests := preload("res://scripts/core/quests.gd")

var _failures: Array[String] = []
var _shots := ""
var run: RefCounted
var _seen_kinds := {}
var job := "jobseeker"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
		if a.begins_with("--job="):
			job = a.trim_prefix("--job=")
	GameState.save_path_override = "user://e2e_m3_%s_save.json" % job
	GameState.rng_seed = 777
	await get_tree().process_frame
	await _run()
	_finish()


func _run() -> void:
	GameState.delete_save()
	GameState.delete_profile()
	_check(GameState.unlocked_jobs() == ["jobseeker"], "처음엔 취준생만: %s" % [GameState.unlocked_jobs()])
	var cat := {"name": "나비", "body": "short_slim", "pattern": "tabby", "color": "cheese", "white": "socks",
		"eye": "green", "marks": [], "personality": "boss"}
	var butler := {"name": "민수", "job": job, "hair": "bob", "hairColor": "brown", "skin": 1, "outfitColor": "gray", "accessories": []}
	_check(GameState.start_new_game(cat, butler) == OK, "새 게임 저장 실패")

	var day := 1
	var guard := 0
	while not GameState.chapter_done() and guard < 20:
		guard += 1
		day = int(GameState.save["progress"]["day"])
		await _play_day(day)

	_check(GameState.chapter_done(), "엔딩까지 못 감 (마지막 %d일차)" % day)
	var en: Node = await _wait_scene("ending")
	await _shot("ending")
	_check(en.ending.get("id") == "pass", "합격 엔딩 기대: %s" % en.ending.get("id"))
	_check(GameState.save["flags"].get("ch1_bonus", false), "보너스 장면 (연애운 40↑)")
	_check(GameState.butler_looks().has("suit") == (job == "jobseeker"), "엔딩 정장은 취준생만")
	_check(GameState.new_jobs == ["webtoonist"], "새 직업 열림: %s" % [GameState.new_jobs])
	for i in en.lines.size():
		if get_tree().current_scene != en:
			break
		en.advance()
		await _hold(1)
	await _wait_scene("home")
	await _shot("home_after")
	await _goto("notebook")
	await _hold(3)
	await _shot("notebook")
	var saved := SaveData.read(GameState.save_path())
	_check(saved["flags"].get(str(GameState.day_data["minigames"]["delivery"]["flag"]), false), "배달 저장")
	_check(saved["flags"].get("docs_passed" if job == "jobseeker" else "prelim_passed", false), "8일차 합격 저장")
	for c in ["cheese_boss", "kkamangi", "calico_granny", "kongi", "bori"]:
		_check(saved["collection"]["cats"].has(c), "도감: %s" % c)
	_check(int(saved.get("npcRep", {}).get("cheese_boss", 0)) >= 3, "치즈 대장 호감도: %s" % [saved.get("npcRep", {})])
	for k in ["fetch", "find", "deliver", "visit", "sneak", "talk", "care", "stay", "minigame", "timed", "choice"]:
		_check(_seen_kinds.has(k), "목표 유형 %s 가 안 나옴" % k)
	await _daily_mode()
	var log: Array = saved["quests"]["log"]
	print("E2E M3 엔딩: %s, 스탯 %s, 코인 %d, 의뢰 %d개 (완료 %d)" % [saved["flags"]["ch1_ending"], saved["stats"], saved["coins"],
		log.size(), log.filter(func(e: Dictionary) -> bool: return e["done"]).size()])
	await _new_story()
	GameState.delete_save()
	GameState.delete_profile()


## 엔딩 뒤 타이틀 → 새로 시작 → 새 직업으로 1일차 아침까지. 꾸미기·도감은 이어짐.
func _new_story() -> void:
	var cats: Array = GameState.save["collection"]["cats"].duplicate()
	GameState.save["home"] = {"owned": ["tower"], "placed": {"furniture": "tower"}}
	GameState.save_game()
	var title: Node = await _goto("title")
	_check(title._notice_label.text != "", "타이틀에 새 직업 안내")
	await _shot("title_job")
	title.start_new()
	await _hold(2)
	await _shot("title_confirm")
	title.start_new()
	var cc: Node = await _wait_scene("cat_creator")
	_check(cc.cat["name"] == "나비", "같은 고양이로 시작")
	_check(cc.submit(), "고양이 제출")
	var bc: Node = await _wait_scene("butler_creator")
	await _hold(3)
	_check(not bc.set_job("civil_exam") and bc.butler["job"] == "jobseeker", "잠긴 직업은 못 고름")
	await _hold(2)
	await _shot("job_locked")
	_check(bc.set_job("webtoonist"), "웹툰 지망생 고르기")
	await _hold(2)
	await _shot("job_pick")
	_check(bc.submit(), "집사 제출")
	var home: Node = await _wait_scene("home")
	await _hold(20)
	await _shot("job_home")
	var s: Dictionary = GameState.save
	_check(int(s["progress"]["day"]) == 1 and not GameState.chapter_done() and int(s["coins"]) == 0, "1일차부터 새로")
	_check(s["home"]["owned"].has("tower") and s["collection"]["cats"] == cats, "꾸미기·도감 이어짐")
	_check(GameState.day_data["story"]["title"] == "마감 대작전", "웹툰 이야기로 바뀜")
	home.start_day()
	await _wait_scene("morning")
	_check(GameState.day_run.quests[0]["id"] == "wt_d1_main", "웹툰 1일차 의뢰")
	GameState.day_run = null


var forced_quests: Array = []


func _play_day(day: int, force_weather := "") -> void:
	await _before_day(day)
	var home: Node = await _goto("home")
	home.start_day()
	run = GameState.day_run
	if force_weather != "":
		run.day_def["weather"] = force_weather
		# 새 의뢰를 실제 화면에서 풀어 봄
		var want: Array = {"snow": ["pool_footprints", "pool_snowman"], "heat": ["pool_shade", "pool_closing_sale"], "rain": ["chain_love1", "pool_lost_kitten", "pool_chicken"]}[force_weather]
		run.quests = []
		forced_quests.clear()
		for d in GameState.day_data["quests"]["pool"]:
			if want.has(d["id"]):
				run.quests.append(Quests.instance(d, run.quest_ctx(), run.rng, ["board"]))
		forced_quests.assign(run.quests)
	for q in run.quests:
		_seen_kinds[str(q["goal"]["kind"])] = true
	await _morning(day)
	await _minigames(day)
	if run.daytime() == "delivery":
		await _delivery()
		return
	if run.daytime() == "home":
		await _wait_scene("night")  # 탐험·저녁 없이 바로 밤
	else:
		await _explore(day)
		await _evening(day)
	await _night(day)
	await _settle(day)


## 엔딩 뒤 일상 모드: 오늘 3판까지 하고, 4판째는 잠든 화면. 날짜가 바뀌면 다시 됨.
func _daily_mode() -> void:
	GameState.date_override = "2026-12-15"
	var limit := int(GameState.get_config("daily.playsPerDay", 3))
	var forced := ["snow", "heat", "rain"]
	var events: Array = GameState.day_data["events"]
	GameState.day_data["events"] = []
	for i in limit:
		var day := int(GameState.save["progress"]["day"])
		await _play_day(day, forced[i % forced.size()])
		for q in forced_quests:
			_check(q["state"]["done"], "%d일차 새 의뢰 완료: %s" % [day, q["title"]])
		_check(run.daily, "%d일차는 일상 모드" % day)
	_check(GameState.plays_left_today() == 0, "오늘 판 다 씀: %d" % GameState.plays_left_today())
	var home: Node = await _goto("home")
	await _shot("daily_home")
	home.start_day()
	var sl: Node = await _wait_scene("sleep")
	await _hold(3)
	await _shot("daily_sleep")
	_check(sl.left_seconds() > 0, "남은 시간 표시")
	GameState.date_override = "2026-12-16"
	_check(GameState.can_play_today(), "다음 날은 다시 할 수 있음")
	# 일상 이벤트 3종: 감기 → 대청소 → 주말 같이 놀기
	for id in ["butler_cold", "cleaning_day", "weekend_play"]:
		var day := int(GameState.save["progress"]["day"])
		var e: Dictionary = events.filter(func(x: Dictionary) -> bool: return x["id"] == id)[0].duplicate(true)
		if id != "weekend_play":  # 주말은 요일 조건 그대로 (20일차 = 토요일)
			e["condition"] = {}
		GameState.day_data["events"] = [e]
		await _play_day(day)
		_check(run.event.get("id", "") == id, "%d일차 이벤트 %s: %s" % [day, id, run.event.get("id", "")])
		if id == "cleaning_day":
			_check(run.found_treasure != "" and GameState.save["collection"]["treasures"].has(run.found_treasure), "대청소 보물")
	GameState.day_data["events"] = events
	var diary: Array = GameState.save.get("diary", [])
	_check(diary.size() >= 20, "일기가 날마다 쌓임: %d" % diary.size())
	var nb: Node = await _goto("notebook")
	for t in ["quests", "diary", "treasure", "town"]:
		nb._chips[t].pressed.emit()
		await _hold(3)
		_check(nb.tab == t and nb._list.get_child_count() > 0, "수첩 탭 %s" % t)
		await _shot("notebook_" + t)
	GameState.date_override = ""


## 날마다 시작 전 조정.
func _before_day(day: int) -> void:
	var s: Dictionary = GameState.save
	match day:
		4:
			var h: Node = await _goto("home")
			_check(not _find_text(h, GameState.t("home.shop")), "4일차 전에는 상점이 닫혀 있어야 함")
		5:
			# 4일차 삼색이 할매 의뢰로 상점 열림 → 점프력 Lv2
			_check(s["flags"].get("shop_open", false), "상점 개방 플래그")
			s["coins"] = int(s["coins"]) + 30
			var shop: Node = await _goto("shop")
			await _shot("shop")
			_check(shop.buy("jump"), "점프력 구매 실패")
			_check(int(GameState.save["upgrades"]["jump"]) == 2, "점프력 2단계")
		8:
			s["stats"]["work"] = maxi(int(s["stats"]["work"]), 45)
		14:
			s["stats"]["social"] = 62
			s["stats"]["love"] = 45


func _find_text(n: Node, text: String) -> bool:
	if n is Button and (n as Button).text == text and (n as Button).is_visible_in_tree():
		return true
	for c in n.get_children():
		if _find_text(c, text):
			return true
	return false


func _morning(day: int) -> void:
	var m: Node = await _wait_scene("morning")
	if day in [1, 8, 11, 15] or day >= 18:
		await _shot("d%02d_morning" % day)
	if day == 11:
		_check(int(run.morning_deltas.get("mental", 0)) <= -10, "11일차 멘탈 하락: %s" % [run.morning_deltas])
	if day == 8:
		_check(run.check_result == "pass", "8일차 서류 합격: %s" % run.check_result)
	for i in 40:
		if not is_instance_valid(m) or get_tree().current_scene != m or m.cards_shown:
			break
		if m.choice_pending:
			await _shot("d09_choice")
			m.choose("charm")
		else:
			m.advance()
		await _hold(1)
	_check(run.quests.is_empty() or (is_instance_valid(m) and m.cards_shown), "%d일차 오늘의 의뢰 카드 (지금 %s)" % [day, get_tree().current_scene.scene_file_path])
	if not is_instance_valid(m):
		return
	await _hold(3)
	if day in [1, 2, 4, 8] or day >= 18:
		await _shot("d%02d_quests" % day)
	m.advance()


## 아침 뒤 미니게임 (사냥 놀이·면접 연습·월요병 퇴치).
func _minigames(day: int) -> void:
	for i in 6:
		await _hold(3)
		await _until(func() -> bool: return get_tree().current_scene != null, 60)
		var cur := get_tree().current_scene
		var path := cur.scene_file_path
		if path.ends_with("hunt.tscn"):
			await _hunt(cur, day)
		elif path.ends_with("interview.tscn"):
			await _interview(cur)
		else:
			return


func _hunt(h: Node, day: int) -> void:
	await _hold(3)
	await _shot("d%02d_%s" % [day, h.id])
	for r in int(h.cfg["rounds"]):
		await _until(func() -> bool: return h._pause <= 0.0 and h.in_zone(), 600)
		h.press()
		await _hold(2)
	_check(h.done and h.hits >= int(h.cfg["need"]), "%s 성공: %d" % [h.id, h.hits])
	await _shot("d%02d_%s_done" % [day, h.id])
	h._btn.pressed.emit()


func _interview(iv: Node) -> void:
	await _hold(3)
	await _shot("d12_interview")
	for q in 3:
		await _until(func() -> bool: return iv.current_is_good(), 400)
		_check(iv.meow(), "좋은 답에 냥 실패 (%d번)" % q)
		await _hold(2)
	_check(iv.done and iv.correct == 3, "면접 연습 3/3: %d" % iv.correct)
	iv._meow.pressed.emit()


func _explore(day: int) -> void:
	var ex: Node = await _wait_scene("explore")
	await _hold(3)
	if day == 1:
		await _shot("d01_place")
		ex.toggle_map()
		await _hold(2)
		await _shot("d01_town")
	if day == 2:
		var n: int = Quests.active(run.quests).size()
		await _hold(2)
		_check(ex._hud["qbox"].get_child_count() == n and n >= 2, "의뢰 목록이 다 보임: %d/%d" % [ex._hud["qbox"].get_child_count(), n])
		_check(ex._town.quest_marks.values().has("main"), "지도에 메인 의뢰 표시: %s" % [ex._town.quest_marks])
		await _shot("d02_place")
		ex.toggle_map()
		await _hold(2)
		await _shot("d02_town")
		ex.toggle_map()
		await _hold(2)
	if day == 5:
		_check(ex.rain and ex.closed.has("rooftop") and not ex.closed.has("board"), "비 오는 날 닫힘: %s" % [ex.closed])
		ex.toggle_map()
		await _hold(2)
		await _shot("d05_rain")
		ex.go_to("rooftop")
		await _hold(2)
		_check(ex.place_id == "home", "비 오는데 옥상으로 감")
	if day in [15, 16, 17]:
		await _weather_check(ex, day)
	if day == 6:
		ex.dog_appears()
		await _hold(4)
		await _shot("d06_dog")
		ex.hide_from_dog()
		await _skip_dialog(ex)
	for pass_i in 3:
		for q in Quests.active(run.quests):
			await _solve(ex, q, day)
	for q in Quests.active(run.quests):
		var k := str(q["goal"]["kind"])
		var later: bool = k in ["care", "stay", "minigame", "choice"] or str(q["goal"].get("deliverTo", "")).begins_with("slot:")
		_check(later, "%d일차 탐험에서 못 끝냄: %s" % [day, q["title"]])
	if day == 3:
		await _drop_test(ex)
	await _hold(2)
	await _shot("d%02d_explore_end" % day)
	ex.finish()


## 입이 꽉 찼을 때 입 칸을 눌러 내려놓기 (진짜 터치).
func _drop_test(ex: Node) -> void:
	while run.can_carry():
		ex.debug_pick("fish")
	await _hold(2)
	var n: int = run.carried.size()
	var first: String = run.carried[0]
	var box: Control = ex._hud["slots"][0].get_parent()
	await _touch(box.global_position + box.size * 0.5)
	await _hold(2)
	await _shot("d03_drop")
	_check(run.carried.size() == n - 1, "입 칸 눌러 내려놓기: %d → %d" % [n, run.carried.size()])
	var found: bool = ex.where_is(first) != ""
	_check(found, "내려놓은 물건이 이 장소에 있음 (%s)" % ex.place_id)
	# 바닥에 있는 걸 진짜로 눌러서 다시 물기
	await _wait_ms(300)
	var gr: Rect2 = ex._place.ground_rect(0)
	await _touch(ex._place.global_position + gr.get_center() * 2.0)
	await _hold(3)
	_check(run.carried.size() == n and run.carried.has(first), "바닥 물건 눌러서 다시 줍기: %s" % [run.carried])
	# 병뚜껑 내려놓고 같은 장소에서 의뢰 전단지 줍기 → 병뚜껑이 또 물리면 안 됨
	var before: Array = run.carried.duplicate()
	var prev: String = ex.place_id
	run.carried.assign(["bottlecap", "fish", "fish"])
	ex.enter_place("board", false)
	var saved_spots: Dictionary = ex.spots.duplicate(true)
	ex.spots["board.board"] = [{"id": "flyer_job", "hidden": false}]
	await _wait_ms(300)
	ex.drop_item(0)
	_check(ex._place.glint.get("board", false), "게시판 반짝임")
	await _hold(4)
	await _shot("d03_board_drop")
	await _wait_ms(300)
	var bs: Dictionary = Town.place(ex.map, "board")["spots"][0]
	await _touch(ex._place.global_position + ex._place.star_pos(bs) * 2.0)
	await _wait_ms(500)
	_check(run.carried.has("flyer_job") and not run.carried.has("bottlecap"), "전단지만 주움: %s" % [run.carried])
	# 의뢰 목록 종이 밑에 있는 곳도 반짝이를 누르면 주워짐
	ex.enter_place("store", false)
	ex.run.save["upgrades"]["jump"] = 3
	run.carried.assign([])
	ex.spots["store.ac"] = [{"id": "coupon", "hidden": false}]
	ex._refresh_glints()
	await _wait_ms(300)
	await _shot("d03_under_panel")
	await _touch(ex._place.global_position + ex._place.star_pos({"rect": [5, 6, 33, 24]}) * 2.0)
	await _wait_ms(500)
	_check(run.carried.has("coupon"), "의뢰 목록 밑 물건 줍기: %s" % [run.carried])
	# 뒷골목: 네 자리 다 반짝이를 눌러서 주워지는지
	# (비·눈 그림은 물건 위치가 달라서 날씨마다)
	var real_weather: String = ex.weather
	for w in ["sunny", "rain", "snow"]:
		ex.weather = w
		ex._fx.weather = w
		ex.enter_place("alley", false)
		for s in Town.place(ex.map, "alley")["spots"]:
			ex.spots["alley." + s["id"]] = [{"id": "coupon", "hidden": false}]
		ex._refresh_glints()
		await _wait_ms(2500)
		await _shot("d03_alley_" + w)
		for s in Town.place(ex.map, "alley")["spots"]:
			run.carried.assign([])
			await _wait_ms(300)
			await _touch(ex._place.global_position + ex._place.star_pos(s) * 2.0)
			await _wait_ms(500)
			_check(run.carried.has("coupon") and ex.spots["alley." + s["id"]].is_empty(), "뒷골목(%s) %s 줍기" % [w, s["id"]])
	for pair in [["home", "rain"], ["store", "snow"], ["board", "heat"], ["fishshop", "snow"], ["rooftop", "snow"], ["store", "heat"], ["fishshop", "heat"]]:
		ex.weather = pair[1]
		ex._fx.weather = pair[1]
		ex.enter_place(pair[0], false)
		await _wait_ms(300)
		await _shot("wx_%s_%s" % pair)
	ex.weather = real_weather
	ex._fx.weather = real_weather
	ex.run.save["upgrades"]["jump"] = int(GameState.save["upgrades"]["jump"])
	ex.spots = saved_spots
	run.carried.assign(before)
	ex.enter_place(prev, false)
	ex._update_hud()


func _wait_ms(ms: int) -> void:
	await get_tree().create_timer(ms / 1000.0).timeout


## 일상 모드 날씨 확인: 눈 발자국, 폭염 땡볕·쉼터, 비 옥상 닫힘.
func _weather_check(ex: Node, day: int) -> void:
	var w: String = ex.weather
	_check(ex._fx.weather == w and ex._town.weather == w, "%d일차 날씨 그림: %s" % [day, w])
	await _shot("d%02d_%s" % [day, w])
	match w:
		"snow":
			# 숨은 물건 하나를 지금 장소에 두고 발자국 확인
			var key := "%s.%s" % [ex.place_id, Town.place(ex.map, ex.place_id)["spots"][0]["id"]]
			if not ex.spots.has(key):
				ex.spots[key] = []
			ex.spots[key].append({"id": "bottlecap", "hidden": true})
			ex.enter_place(ex.place_id, false)
			await _hold(3)
			_check(not ex._place.footprints.is_empty(), "눈: 숨은 물건 쪽 발자국")
			await _shot("d%02d_snow_prints" % day)
			ex.spots[key].pop_back()
			ex.enter_place(ex.place_id, false)
		"heat":
			_check(ex.sun_drain() > 1.0, "폭염: 집 앞 땡볕")
			var before: float = ex.time_left
			ex.go_to("store")
			await _until(func() -> bool: return ex.place_id == "store" and not ex.busy, 600)
			if ex._dog_t >= 0.0:
				ex.hide_from_dog()
			await _skip_dialog(ex)
			_check(ex._rested and ex.sun_drain() == 1.0, "폭염: 편의점은 그늘 쉼터")
			_check(ex.time_left > before - 4.0, "쉼터에서 시간 회복: %.1f → %.1f" % [before, ex.time_left])
			await _shot("d%02d_heat_store" % day)
		"rain":
			_check(ex.closed.has("rooftop"), "비: 옥상 닫힘")


## 의뢰 하나를 사람처럼 해결.
func _solve(ex: Node, q: Dictionary, day: int) -> void:
	var g: Dictionary = q["goal"]
	var kind := str(g["kind"])
	var item := str(g.get("item", ""))
	var dest := str(g.get("deliverTo", ""))
	match kind:
		"fetch", "find":
			var need := Quests.need(q)
			for i in need + 2:
				if run.carried.count(item) >= need or q["state"]["done"]:
					break
				var key: String = ex.where_is(item)
				if key == "":
					break
				var hidden: bool = ex.spots[key].any(func(it: Dictionary) -> bool: return it["id"] == item and it.get("sniff", false))
				await _go(ex, key.get_slice(".", 0))
				if hidden:
					var r0: String = await ex.search(key.get_slice(".", 1))
					if r0 == "carried":  # 같은 자리에 보이는 물건이 먼저 있었음
						_check(not run.carried.has(item), "킁킁 전엔 숨은 물건을 못 찾아야 함")
						r0 = await ex.search(key.get_slice(".", 1))
					_check(r0 == "smell", "킁킁 전엔 못 찾아야 함: %s" % r0)
					await _shot("d%02d_smell" % day)
					ex.sniff_now()
					await _hold(3)
					await _shot("d%02d_sniff" % day)
				var r: String = await ex.search(key.get_slice(".", 1))
				await _skip_dialog(ex)
				if r == "full":
					break
		"deliver":
			if g.has("giveFrom") and not q["state"]["given"]:
				await _talk(ex, str(g["giveFrom"]), q)
				if day == 5:
					await _shot("d05_kongi")
	if q["state"]["done"]:
		return
	match kind:
		"talk", "lure":
			await _talk(ex, str(g["npc"]), q)
		"visit":
			await _go(ex, str(g["place"]), true)
			if g.has("lateSec"):
				_check(not q["state"]["done"], "마감 세일은 아직")
				var keep: float = ex.time_left
				ex.time_left = float(g["lateSec"]) - 0.5
				await _hold(5)
				_check(q["state"]["done"] and run.carried.count("fish") == 2, "마감 세일: 기다리면 생선 2마리")
				await _shot("d%02d_sale" % day)
				ex.time_left = keep
		"sneak":
			await _go(ex, str(g["place"]), true, day == 11)
	if dest.begins_with("place:") and run.carried.has(item):
		await _go(ex, dest.trim_prefix("place:"), true)
	elif dest.begins_with("npc:") and run.carried.count(item) >= Quests.need(q):
		await _talk(ex, dest.trim_prefix("npc:"), q)
		if day == 4:
			await _shot("d04_granny")


func _npc_place(npc: String) -> String:
	for q in Quests.active(run.quests):
		for n in q.get("npcs", []):
			if n["id"] == npc:
				return str(n["place"])
	return ""


func _talk(ex: Node, npc: String, q: Dictionary) -> void:
	var pl := _npc_place(npc)
	_check(pl != "", "NPC 위치 모름: %s (%s)" % [npc, q["title"]])
	if pl == "":
		return
	await _go(ex, pl)
	if ex.npc_id != npc:
		ex.npc_id = npc
	await _hold(2)
	if npc == "cheese_boss" or npc == "kongi":
		# 진짜 터치: NPC 그림 가운데
		var r: Rect2 = ex._place.npc_rect
		await _touch(ex._place.global_position + r.get_center() * 2.0)
	else:
		ex.talk_npc()
	await _hold(2)
	await _shot("talk_%s_d%02d" % [npc, run.day])
	await _skip_dialog(ex)


## 장소로 이동 (이미 거기면 다시 들어감 → 도착 판정). 개가 나오면 숨기.
func _go(ex: Node, pid: String, reenter := false, shoot_dog := false) -> void:
	await _skip_dialog(ex)
	if ex.place_id == pid:
		if not reenter:
			return
		ex.enter_place(pid)
	else:
		ex.go_to(pid)
	await _until(func() -> bool: return ex.place_id == pid and not ex.busy, 600)
	_check(ex.place_id == pid, "이동 실패: %s → %s" % [ex.place_id, pid])
	await _hold(2)
	if ex._dog_t >= 0.0:
		if shoot_dog:
			await _shot("d%02d_sneak_dog" % run.day)
		ex.hide_from_dog()
		await _hold(1)
	await _skip_dialog(ex)


func _touch(pos: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos
		e.global_position = pos
		Input.parse_input_event(e)
		await _hold(1)


func _skip_dialog(ex: Node) -> void:
	for i in 20:
		if ex._dialog_lines.is_empty():
			return
		ex.advance_dialog()
		await _hold(1)


func _delivery() -> void:
	var ex: Node = await _wait_scene("explore")
	await _hold(3)
	var parcel := str(GameState.day_data["minigames"]["delivery"]["item"])
	_check(ex.mode == "delivery" and run.carried == [parcel], "배달 모드")
	_check(GameState.go_back() == "", "하루 중에는 뒤로 가기 무시")
	_check(Sound.current_music == "delivery", "배달 음악: %s" % Sound.current_music)
	await _shot("d14_town")
	for i in 3000:
		if ex.finished:
			break
		if ex._dog_t >= 0.0:
			await _hold(3)
			await _shot("d14_dog")
			ex.hide_from_dog()
		elif not ex.busy and ex._dialog_lines.is_empty():
			if not run.carried.has(parcel):
				ex.debug_pick(parcel)
			ex.go_to("company")
		await get_tree().physics_frame
	_check(ex.delivery_result == "success", "USB 배달 실패 (남은 시간 %s)" % ex.time_left)
	_check(run.quests[0]["state"]["done"], "배달 의뢰 완료")
	await _hold(3)
	await _shot("d14_done")
	ex._hud["result"].pressed.emit()
	var st: Node = await _wait_scene("settlement")
	_check(run.is_chapter_end(), "14일차는 챕터 끝")
	await _shot("d14_settlement")
	_check(st.confirm(), "마지막 결산 저장 실패")


## 저녁: 슬롯 배달 의뢰 먼저, 나머지는 빈 슬롯에.
func _evening(day: int) -> void:
	var ev: Node = await _wait_scene("evening")
	await _hold(2)
	var free := ["pillow", "desk", "floor"]
	for q in Quests.active(run.quests):
		var dest := str(q["goal"].get("deliverTo", ""))
		if not dest.begins_with("slot:"):
			continue
		for i in Quests.need(q):
			var slot := dest.trim_prefix("slot:")
			if slot == "any":
				slot = free[0] if not free.is_empty() else ""
			_check(ev.place(slot, str(q["goal"]["item"])), "%d일차 %s 슬롯 배치 실패 (%s)" % [day, slot, q["title"]])
			free.erase(slot)
	for it in run.carried.duplicate():
		if free.is_empty():
			break
		if ev.place(free[0], it):
			free.pop_front()
	ev.come_home()
	await _hold(2)
	if day in [1, 10]:
		await _shot("d%02d_evening" % day)
	ev.to_night()


func _night(day: int) -> void:
	var nt: Node = await _wait_scene("night")
	await _hold(2)
	for q in Quests.active(run.quests):
		var g: Dictionary = q["goal"]
		if str(g["kind"]) in ["care", "stay"]:
			for i in Quests.need(q):
				var r: Dictionary = nt.do_action(str(g["action"]))
				_check(not r.is_empty(), "%d일차 밤 %s 실패" % [day, g["action"]])
				if day == 13 and g["action"] == "purring":
					var want: float = 2.0 * run.peffect("emotionCareMul", 1.0) * run.peffect("cuteActionMul", 1.0)
					_check(is_equal_approx(float(r.get("mult", 0)), want), "13일차 골골송 2배: %s" % [r])
			await _shot("d%02d_night" % day)
	for id in ["greet", "kneading"]:
		if run.ap_left() > 0 and run.action_available(id):
			nt.do_action(id)
	nt.sleep()
	await _hold(2)
	GameState.goto("settlement")


func _settle(day: int) -> void:
	var st: Node = await _wait_scene("settlement")
	await _hold(2)
	for q in run.quests:
		_check(q["state"]["done"], "%d일차 의뢰 못 끝냄: %s" % [day, q["title"]])
	_check(run.diary_line() != "", "%d일차 일기" % day)
	if day in [2, 4, 7] or day >= 18:
		await _shot("d%02d_settlement" % day)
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
