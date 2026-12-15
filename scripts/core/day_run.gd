## 하루 한 판(§3-3)의 진행 상태와 계산. 씬·오토로드 의존 없음.
##   아침(전날 예약 효과) → 낮 탐험(물어오기) → 저녁 배치(§8) → 밤 케어(§9) → 결산(§10)
## 판정에 쓰는 난수는 rng 하나로만 뽑음 (테스트에서 시드 고정).
##
## data: { config, items: Array, slots: Array, actions: Array, personalities: Array,
##         jobs: Dictionary, settlement: Dictionary, reactions: Dictionary }
extends RefCounted

const Stats := preload("res://scripts/core/stats.gd")
const Options := preload("res://scripts/core/options.gd")
const Story := preload("res://scripts/core/story.gd")
const Quests := preload("res://scripts/core/quests.gd")
const Town := preload("res://scripts/core/town.gd")
const Daily := preload("res://scripts/core/daily.gd")
const Events := preload("res://scripts/core/events.gd")
const Diary := preload("res://scripts/core/diary.gd")

var data: Dictionary
var rng: RandomNumberGenerator
var save: Dictionary  ## 시작 시점 저장 데이터 복사본

var day: int
var stats: Dictionary
var start_stats: Dictionary
var coins_earned := 0
var decor_gained: Array = []  ## 의뢰 보상으로 받은 꾸미기 아이템 (결산 때 저장)
var titles_gained: Array = []  ## 의뢰 보상 칭호
var daily := false  ## 일상 모드 하루 (챕터 끝난 뒤)
var carried: Array = []  ## 입에 문 아이템 id
var placed := {}  ## slot id → item id
var inventory: Array = []  ## 보물 상자
var treasures: Array = []  ## 도감용 수집품 id
var applied_items: Array = []  ## 오늘 효과를 이미 적용한 아이템 (§7 하루 1번)
var night_log: Array = []  ## 오늘 밤 한 행동 순서
var next_day := {}  ## 다음 날 아침에 적용할 효과 합
var morning_deltas := {}
var sniff_left := 0
var evening_results: Array = []
var night_results: Array = []
var night_extra: Dictionary = {}  ## 밤 끝 자동 이벤트 결과
var ended := false

## ---- 챕터 스크립트 (M3) ----
var day_def: Dictionary = {}  ## data.story 의 그날 정의
var flags: Dictionary = {}
var collected_cats: Array = []
var check_result := ""  ## "pass" | "fail" | "" (서류 발표 같은 아침 판정)
var repeat_day := false  ## true 면 다음 날로 안 넘어감 (재도전)
var choice_made := ""
var minigame_result: Dictionary = {}

## ---- 퀘스트 (§11) ----
var quests: Array = []  ## 오늘의 의뢰 인스턴스 (Quests.instance)
var rep: Dictionary = {}  ## NPC 호감도
var quest_news: Array = []  ## 방금 끝난 의뢰 (화면이 꺼내서 보여 줌)
var _explore_started := false

## ---- 일상 이벤트·일기 (§12) ----
var event: Dictionary = {}  ## 오늘의 이벤트 (data/events.json). 없으면 {}
var found_treasure := ""  ## 대청소에서 나온 보물
var found_coins := 0
var _diary := ""


func _init(p_save: Dictionary, p_data: Dictionary, p_rng: RandomNumberGenerator) -> void:
	save = p_save.duplicate(true)
	data = p_data
	rng = p_rng
	day = int(save["progress"]["day"])
	stats = save["stats"].duplicate(true)
	start_stats = stats.duplicate(true)
	inventory = save.get("inventory", []).duplicate()
	treasures = save.get("collection", {}).get("treasures", []).duplicate()
	sniff_left = int(save.get("upgrades", {}).get("sniff", data["config"]["explore"]["sniffPerDay"]))
	day_def = Story.day_def(data.get("story", {}), day)
	daily = Daily.is_daily_day(day, Story.last_day(data.get("story", {})))
	if daily:
		day_def = Daily.day_def(data.get("daily", {}), cfg("daily", {}), Stats.mental_band(int(stats.get("mental", 0)), cfg("night.mentalBands", {})), rng,
			int(save.get("clock", {}).get("month", 0)))
	flags = save.get("flags", {}).duplicate(true)
	collected_cats = save.get("collection", {}).get("cats", []).duplicate()
	rep = save.get("npcRep", {}).duplicate(true)
	if daily:
		event = Events.pick(data.get("events", []), quest_ctx(), save.get("events", {}), rng)
		if not event.is_empty():
			day_def = Events.apply_to(day_def, event, data.get("daily", {}).get("weatherLines", {}).get(weather(), null), rng)
	var qs: Dictionary = save.get("quests", {})
	var qcfg: Dictionary = cfg("quests", {}).duplicate()
	if daily:
		qcfg["homeOnly"] = daytime() == "home"
		qcfg["daily"] = true
		qcfg["maxActive"] = Daily.quest_count(cfg("daily", {}), rng)
	var defs: Dictionary = data.get("quests", {}).duplicate()
	defs["pool"] = defs.get("pool", []).filter(reachable)
	quests = Quests.todays(qs.get("active", []), defs, quest_ctx(), qcfg, qs.get("cooldown", {}),
		Story.last_day(data.get("story", {})), rng, open_places())
	var eq: Array = event.get("quests", [])
	if not eq.is_empty():
		quests.push_front(Quests.instance(eq[rng.randi() % eq.size()], quest_ctx(), rng, open_places()))


# ---- 공통 ----

func cfg(path: String, fallback: Variant = null) -> Variant:
	var node: Variant = data["config"]
	for k in path.split("."):
		if node is Dictionary and node.has(k):
			node = node[k]
		else:
			return fallback
	return node


func personality() -> Dictionary:
	return Options.find(data["personalities"], save["cat"].get("personality"))


func peffect(key: String, fallback: float) -> float:
	return float(personality().get("effects", {}).get(key, fallback))


func item_def(id: String) -> Dictionary:
	return Options.find(data["items"], id)


func action_def(id: String) -> Dictionary:
	return Options.find(data["actions"], id)


func _apply(deltas: Dictionary, mult: float = 1.0) -> Dictionary:
	return Stats.apply(stats, deltas, mult, int(cfg("stats.min", 0)), int(cfg("stats.max", 100)))


func induction_chance() -> float:
	return Stats.induction_chance(stats, data["config"]["induction"], peffect("inductionDelta", 0.0))


func _roll_induction() -> bool:
	return rng.randf() < induction_chance()


func mental_band() -> String:
	return Stats.mental_band(int(stats.get("mental", 0)), cfg("night.mentalBands", {}))


# ---- 아침 ----

## 전날 밤에 예약된 효과(골골송·우다다 등)를 적용. 한 번만.
func begin_morning() -> Dictionary:
	var pending: Dictionary = save.get("pending", {})
	morning_deltas = _apply(pending)
	save["pending"] = {}
	var me: Dictionary = day_def.get("morningEffects", {})
	var alt: Dictionary = day_def.get("morningEffectsIf", {})
	if not alt.is_empty() and flags.get(str(alt.get("flag", "")), false):
		me = alt.get("effects", {})
	Stats.add_into(morning_deltas, _apply(me))
	if event.get("find", "") == "treasure":
		var missing := Events.missing_treasures(data["items"], treasures)
		if missing.is_empty():
			found_coins = int(event.get("findCoins", 0))
			coins_earned += found_coins
		else:
			found_treasure = missing[rng.randi() % missing.size()]
			treasures.append(found_treasure)
			inventory.append(found_treasure)
	var check: Dictionary = day_def.get("check", {})
	if not check.is_empty():
		var ok := int(stats.get(str(check["stat"]), 0)) >= int(check["min"])
		check_result = "pass" if ok else "fail"
		var branch: Dictionary = check.get(check_result, {})
		if branch.has("flag"):
			flags[str(branch["flag"])] = true
		repeat_day = bool(branch.get("repeat", false))
		Stats.add_into(morning_deltas, _apply(branch.get("effects", {})))
	return morning_deltas


## 아침 판정 결과 대사 (없으면 []).
func check_lines() -> Array:
	if check_result == "":
		return []
	return day_def.get("check", {}).get(check_result, {}).get("lines", [])


func daytime() -> String:
	return Story.daytime(day_def)


func weather() -> String:
	return str(day_def.get("weather", "sunny"))


## 퀘스트 조건 판정에 쓰는 오늘 상황.
func quest_ctx() -> Dictionary:
	var strays := []
	for n in data.get("npcs", []):
		if n.get("stray", false):
			strays.append(n)
	return {"chapter": int(save.get("progress", {}).get("chapter", 1)), "day": day, "weather": weather(), "flags": flags,
		"stats": stats, "collected": collected_cats, "weekday": Quests.weekday(day, str(cfg("quests.weekStart", "mon"))), "strays": strays,
		"mouth": mouth_slots(), "rep": rep, "done": save.get("quests", {}).get("done", []), "daily": daily,
		"lastWeather": str(save.get("progress", {}).get("lastWeather", "")), "anniversary": is_anniversary()}


## 현실 날짜가 집사와 만난 날(save.metDate)과 같은 달·일이고 그날이 아니면 기념일.
func is_anniversary() -> bool:
	var met := str(save.get("metDate", ""))
	var today := str(save.get("clock", {}).get("date", ""))
	return met.length() >= 10 and today.length() >= 10 and met != today and met.substr(5) == today.substr(5)


## 물건이 놓이는 자리가 지금 점프력으로 다 닿는지. 아니면 깰 수 없으니 랜덤 의뢰에서 뺌.
func reachable(def: Dictionary) -> bool:
	var level := int(save.get("upgrades", {}).get("jump", 1))
	for s in def.get("goal", {}).get("spawn", []):
		var key := str(s.get("spot", ""))
		for sp in Town.place(data.get("map", {}), key.get_slice(".", 0)).get("spots", []):
			if sp["id"] == key.get_slice(".", 1) and not Town.can_reach(sp, level):
				return false
	return true


## 오늘 갈 수 있는 장소 (집·배달 전용·비에 닫힌 곳 빼고). NPC place:any 용.
func open_places() -> Array:
	var out := []
	var m: Dictionary = data.get("map", {})
	for p in m.get("places", []):
		if p.get("deliveryOnly", false) or p["id"] == str(m.get("home", "home")):
			continue
		if weather() == "rain" and p.get("outdoor", false):
			continue
		out.append(str(p["id"]))
	return out


func npc_def(id: String) -> Dictionary:
	return Options.find(data.get("npcs", []), id)


## 이벤트를 퀘스트에 전달하고 끝난 의뢰의 보상을 줌.
func quest_event(ev: Dictionary) -> Dictionary:
	var res := Quests.on_event(quests, ev, carried, mouth_slots())
	for q in res["completed"]:
		_quest_reward(q)
		quest_news.append(q)
	return res


## 보상: 스탯·코인(냥이 의뢰는 성격 보정)·플래그·호감도·도감.
func _quest_reward(q: Dictionary) -> void:
	var r: Dictionary = q.get("reward", {})
	var d := {}
	for k in r:
		if stats.has(k) or k in cfg("stats.order", []) or k == "bond":
			d[k] = int(r[k])
	var gained := {"deltas": _apply(d), "coins": 0}
	if r.has("coins"):
		var mul := peffect("requestRewardMul", 1.0) if q.get("type", "") == "npc" else 1.0
		gained["coins"] = roundi(int(r["coins"]) * mul)
		coins_earned += int(gained["coins"])
	for f in r.get("flags", []):
		flags[str(f)] = true
	var rep_max := int(cfg("quests.repMax", 5))
	for n in r.get("rep", {}):
		rep[n] = mini(rep_max, int(rep.get(n, 0)) + int(r["rep"][n]))
	if r.has("collect") and not collected_cats.has(str(r["collect"])):
		collected_cats.append(str(r["collect"]))
	for f in r.get("clearFlags", []):
		flags.erase(str(f))
	# 받은 물건은 입에 (자리가 있을 때만)
	for it in r.get("items", []):
		if can_carry():
			carried.append(str(it))
	if r.has("decor"):
		var owned: Array = save.get("home", {}).get("owned", [])
		if owned.has(str(r["decor"])) or decor_gained.has(str(r["decor"])):
			gained["coins"] = int(gained["coins"]) + int(r.get("decorCoins", 0))
			coins_earned += int(r.get("decorCoins", 0))
		else:
			decor_gained.append(str(r["decor"]))
	if r.has("title"):
		titles_gained.append(str(r["title"]))
	q["gained"] = gained


## 화면이 보여 줄 새로 끝난 의뢰를 꺼냄.
func pop_quest_news() -> Array:
	var out := quest_news.duplicate()
	quest_news.clear()
	return out


## 아직 안 한 미니게임 (아침 뒤에 할 것). 없으면 "".
func next_minigame() -> String:
	var l := Quests.pending_minigames(quests)
	return str(l[0]) if not l.is_empty() else ""


## 탐험 시작: 의뢰 물건을 입에 물고 나감 (한 번만).
func begin_explore() -> void:
	if _explore_started:
		return
	_explore_started = true
	for it in Quests.start_items(quests):
		if can_carry():
			carried.append(it)


## 장소 도착 (개를 피했으면 safe).
func arrive(place: String, safe: bool, time_left: float = 999.0) -> Dictionary:
	return quest_event({"type": "arrive", "place": place, "safe": safe, "timeLeft": time_left})


## NPC 에게 말 걸기. 반환 {lines, completed, gave, full}
func talk(npc: String) -> Dictionary:
	var res := quest_event({"type": "talk", "npc": npc})
	var lines: Array = []
	for q in res["completed"]:
		lines.append_array(q.get("lines", {}).get("done", []))
	for g in res["gave"]:
		lines.append_array(g["quest"].get("lines", {}).get("give", []))
	if lines.is_empty() and not res["full"]:
		for q in Quests.active(quests):
			if q.get("giver", "") == npc or q.get("goal", {}).get("npc", "") == npc:
				lines.append_array(q.get("lines", {}).get("talk", []))
				break
		if lines.is_empty():
			for l in npc_def(npc).get("chat", []):
				lines.append({"who": "npc", "npc": npc, "text": l})
	res["lines"] = lines
	return res


## 결산용 의뢰 결과 [{title, type, done}]
func quest_report() -> Array:
	var out := []
	for q in quests:
		out.append({"title": str(q.get("title", "")), "type": str(q.get("type", "")), "done": bool(q["state"]["done"]), "q": q})
	return out


## 선택 이벤트 (예: 9일차 친구 방문). 반환 {deltas, line}
func choose(option_id: String) -> Dictionary:
	if choice_made != "":
		return {}
	for o in day_def.get("choice", {}).get("options", []):
		if o["id"] == option_id:
			choice_made = option_id
			if o.has("flag"):
				flags[str(o["flag"])] = true
			var deltas := _apply(o.get("effects", {}))
			quest_event({"type": "choice", "id": option_id})
			return {"deltas": deltas, "line": str(o.get("line", ""))}
	return {}


# ---- 낮 탐험 (§6) ----

func explore_time() -> float:
	return float(save.get("upgrades", {}).get("exploreTime", cfg("explore.baseTimeSec", 90)))


func mouth_slots() -> int:
	var base := int(save.get("upgrades", {}).get("mouth", cfg("explore.baseMouthSlots", 3)))
	return maxi(1, base + int(peffect("mouthSlotDelta", 0)))


## 이동 속도 배율 (활발 +20%). 길 시간을 이것으로 나눔.
func move_speed() -> float:
	return float(cfg("explore.moveSpeed", 1.0)) * peffect("exploreSpeedMul", 1.0)


func travel_sec(base_sec: float) -> float:
	return base_sec / maxf(0.1, move_speed())


## 점프력 단계 (상점). 높은 곳 뒤지기에 씀.
func jump_level() -> int:
	return int(save.get("upgrades", {}).get("jump", 1))


func can_carry() -> bool:
	return carried.size() < mouth_slots()


## 아이템에 닿았을 때. 반환 "coin" | "carried" | "full" | "unknown".
func pick(id: String, place: String = "") -> String:
	var def := item_def(id)
	if def.is_empty():
		return "unknown"
	if def.has("coins"):
		coins_earned += int(def["coins"])
		return "coin"
	if not can_carry():
		return "full"
	carried.append(id)
	if def.has("flagOnPick"):
		flags[str(def["flagOnPick"])] = true
	if def.get("treasure", false) and not treasures.has(id):
		treasures.append(id)
	quest_event({"type": "pick", "item": id, "place": place})
	return "carried"


## 개와 닿았을 때 들켰는지 (§6-2, 새침 -50%).
func dog_detects() -> bool:
	return rng.randf() < float(cfg("explore.dogDetectChance", 1.0)) * peffect("dogDetectMul", 1.0)


## 들고 있던 아이템 1개를 랜덤으로 떨어뜨림. 없으면 "".
func drop_random() -> String:
	if carried.is_empty():
		return ""
	return str(drop_at(rng.randi() % carried.size()).get("id", ""))


## 입에 문 i번째 물건을 내려놓음. 반환 {id, returned: 의뢰인에게 돌아갔으면 true}.
func drop_at(i: int) -> Dictionary:
	if i < 0 or i >= carried.size():
		return {}
	var id: String = carried[i]
	carried.remove_at(i)
	var r := quest_event({"type": "drop", "item": id})
	return {"id": id, "returned": not r["returned"].is_empty()}


func use_sniff() -> bool:
	if sniff_left <= 0:
		return false
	sniff_left -= 1
	return true


# ---- 저녁 배치 (§8) ----

func placeable(id: String) -> bool:
	return bool(item_def(id).get("placeable", false))


## carried 의 아이템을 슬롯에 놓음. 슬롯에 있던 건 다시 carried 로.
func place(slot_id: String, item_id: String) -> bool:
	if not carried.has(item_id) or not placeable(item_id) or Options.find(data["slots"], slot_id).is_empty():
		return false
	unplace(slot_id)
	carried.erase(item_id)
	placed[slot_id] = item_id
	return true


func unplace(slot_id: String) -> void:
	if placed.has(slot_id):
		carried.append(placed[slot_id])
		placed.erase(slot_id)


## 집사 귀가 → 슬롯 순서대로 발견 판정 → 유도 판정 → 효과.
## 발견 못 한 아이템과 배치 안 한 아이템은 보물 상자로.
## 결과 [{slot, item, found, success, deltas}]
func resolve_evening() -> Array:
	evening_results = []
	for slot in data["slots"]:
		var sid: String = slot["id"]
		if not placed.has(sid):
			continue
		var item: String = placed[sid]
		quest_event({"type": "slot", "slot": sid, "item": item})
		var r := {"slot": sid, "item": item, "found": false, "success": false, "deltas": {}, "repeat": false}
		if rng.randf() < float(slot.get("findChance", 1.0)):
			r["found"] = true
			var res := _item_effect(item, true)
			r.merge(res, true)
		else:
			inventory.append(item)
		evening_results.append(r)
	placed.clear()
	_stash_carried()
	return evening_results


## 입에 남은 물건 → 보물 상자. 의뢰 전용 물건(콩이·우산 등)은 버림.
func _stash_carried() -> void:
	for id in carried:
		if not item_def(id).get("questOnly", false):
			inventory.append(id)
	carried.clear()


## 아이템 효과 적용. 효과가 없는 아이템(병뚜껑 등)은 보물 상자로 돌아감.
## roll=false 면 유도 판정 없이 적용 (선물 놓기).
func _item_effect(item: String, roll: bool) -> Dictionary:
	var def := item_def(item)
	var effects: Dictionary = def.get("effects", {})
	if effects.is_empty():
		inventory.append(item)
		return {"success": true, "deltas": {}}
	if applied_items.has(item):
		return {"success": true, "deltas": {}, "repeat": true}
	var ok := _roll_induction() if roll else true
	if not ok:
		return {"success": false, "deltas": {}}
	applied_items.append(item)
	var mult := peffect("fishEffectMul", 1.0) if def.get("tags", []).has("fish") else 1.0
	return {"success": true, "deltas": _apply(effects, mult)}


# ---- 밤 케어 (§9) ----

func night_ap_max() -> int:
	return int(data["jobs"].get(save["butler"].get("job", ""), {}).get("nightActions", 3))


func ap_left() -> int:
	return night_ap_max() - night_log.size()


## 선물로 줄 수 있는 아이템 (보물 상자 안, 효과 있는 것).
func gift_items() -> Array:
	var out := []
	for id in inventory:
		if not item_def(id).get("effects", {}).is_empty() and not out.has(id):
			out.append(id)
	return out


func action_available(id: String) -> bool:
	var a := action_def(id)
	if a.is_empty() or ap_left() <= 0 or ended:
		return false
	if a.has("days") and not a["days"].has(day) and not day_def.get("nightActions", []).has(id):
		return false
	if a.get("firstOnly", false) and not night_log.is_empty():
		return false
	if a.has("maxPerNight") and night_log.count(id) >= int(a["maxPerNight"]):
		return false
	if a.get("judge") == "item" and gift_items().is_empty():
		return false
	return true


## 행동 실행. 결과 {id, success, deltas, next_day, mult, band, item}
func do_action(id: String, item_id: String = "") -> Dictionary:
	if not action_available(id):
		return {}
	var a := action_def(id)
	var band := mental_band()
	var last_night: Array = save.get("history", {}).get("lastNightActions", [])
	var mult := Stats.repeat_multiplier(id, night_log, last_night, data["config"]["repeatPenalty"])
	var tags: Array = a.get("tags", [])
	if tags.has("emotion"):
		mult *= peffect("emotionCareMul", 1.0)
	if tags.has("cute"):
		mult *= peffect("cuteActionMul", 1.0)
	mult *= float(day_def.get("actionMult", {}).get(id, 1.0))
	var r := {"id": id, "success": true, "deltas": {}, "next_day": {}, "mult": mult, "band": band, "item": ""}
	night_log.append(id)
	match str(a.get("judge", "always")):
		"induction":
			r["success"] = _roll_induction()
		"item":
			if not inventory.has(item_id):
				item_id = gift_items()[0]
			inventory.erase(item_id)
			r["item"] = item_id
			r.merge(_item_effect(item_id, false), true)
			night_results.append(r)
			return r
	quest_event({"type": "care", "action": id, "success": r["success"]})
	if r["success"]:
		r["deltas"] = _apply(a.get("effects", {}), mult)
		for k in a.get("nextDay", {}):
			var d := Stats.scaled(int(a["nextDay"][k]), mult)
			r["next_day"][k] = d
			next_day[k] = int(next_day.get(k, 0)) + d
	night_results.append(r)
	return r


## 잠들기. 활발 성격은 확률로 새벽 우다다 자동 발생 (§5-3).
func end_night() -> Dictionary:
	ended = true
	night_extra = {}
	var chance := peffect("nightZoomiesChance", 0.0)
	if chance > 0.0 and rng.randf() < chance:
		night_extra = {"autoZoomies": true, "deltas": _apply({"mental": int(peffect("nightZoomiesMental", 0))})}
	return night_extra


# ---- 미니게임 (M3) ----

## 면접 연습 결과 적용 (12일차).
func apply_interview(correct: int, wrong: int, cfg: Dictionary) -> Dictionary:
	var d := {}
	for i in correct:
		Stats.add_into(d, cfg.get("perCorrect", {}))
	for i in wrong:
		Stats.add_into(d, cfg.get("perWrong", {}))
	minigame_result = {"type": "interview", "correct": correct, "wrong": wrong, "deltas": _apply(d)}
	minigame_result["success"] = correct >= int(cfg.get("successMin", 2))
	quest_event({"type": "minigame", "id": "interview", "success": minigame_result["success"]})
	return minigame_result


## 타이밍 미니게임 (사냥 놀이·월요병 퇴치). hits 번 맞힘.
func apply_timing(id: String, hits: int, cfg: Dictionary) -> Dictionary:
	var ok := hits >= int(cfg.get("need", 1))
	minigame_result = {"type": id, "hits": hits, "success": ok, "line": str(cfg.get("success" if ok else "fail", "")), "deltas": {}}
	if not ok:
		minigame_result["deltas"] = _apply(cfg.get("failEffects", {}))
	quest_event({"type": "minigame", "id": id, "success": ok})
	return minigame_result


## USB 배달 결과 적용 (14일차).
func apply_delivery(success: bool, cfg: Dictionary) -> Dictionary:
	var branch: Dictionary = cfg.get("success" if success else "fail", {})
	if success:
		flags[str(cfg.get("flag", "usb_delivered"))] = true
	minigame_result = {"type": "delivery", "success": success, "deltas": _apply(branch.get("effects", {})), "line": str(branch.get("line", ""))}
	quest_event({"type": "minigame", "id": "delivery", "success": success})
	return minigame_result


## 챕터 마지막 날이고 재도전이 아니면 결산 뒤 엔딩.
func is_chapter_end() -> bool:
	return not repeat_day and day == Story.last_day(data.get("story", {}))


# ---- 결산 (§10) ----

## {deltas: 보이는 스탯 변화, bond: 친밀도 변화, coins}
func settlement() -> Dictionary:
	var deltas := {}
	for k in cfg("stats.order", []):
		deltas[k] = int(stats.get(k, 0)) - int(start_stats.get(k, 0))
	return {
		"deltas": deltas,
		"bond": int(stats.get("bond", 0)) - int(start_stats.get("bond", 0)),
		"coins": coins_earned,
	}


## 친밀도 변화 → 한 줄 힌트 (숫자 대신).
func bond_hint() -> String:
	var b := int(settlement()["bond"])
	if int(stats.get("bond", 0)) >= int(cfg("stats.max", 100)) and b >= 0:
		b = 999  # 이미 꽉 차서 더 안 오르는 날도 좋은 날
	for h in data["settlement"].get("bondHints", []):
		if b >= int(h["min"]):
			return str(h["text"])
	return ""


## 오늘 있었던 일 태그 (일기 고르기용, data/diary.json note 참고).
func diary_tags() -> Array:
	var t := ["always", "weather:" + weather(), "mental" + mental_band().capitalize()]
	if daily:
		t.append("daily")
	if not event.is_empty():
		t.append("event:" + str(event["id"]))
	for r in night_results:
		if str(r["id"]) == "gift":
			t.append("gift")
		elif r["success"]:
			t.append("night:" + str(r["id"]))
	if str(minigame_result.get("type", "")) == "delivery":
		t.append("delivered" if minigame_result["success"] else "deliveryFailed")
	elif night_log.is_empty():
		t.append("nightNone")
	for r in evening_results:
		if r["found"] and r["success"]:
			t.append("item:" + str(r["item"]))
	for q in quests:
		if q["state"]["done"]:
			t.append("questDone")
			t.append("quest:" + str(q["base"]))
	if not quests.is_empty() and quests.all(func(q: Dictionary) -> bool: return q["state"]["done"]):
		t.append("questAll")
	var d: Dictionary = settlement()["deltas"]
	if int(d.get("mental", 0)) != 0:
		t.append("mentalUp" if int(d["mental"]) > 0 else "mentalDown")
	if int(settlement()["bond"]) > 0:
		t.append("bondUp")
	if coins_earned > 0:
		t.append("coins")
	return t


## 오늘 밤 집사 일기 한 줄 (한 번 정하면 그대로). {cat}·{butler} 는 화면에서 채움.
func diary_line() -> String:
	if _diary == "":
		var dd: Dictionary = data.get("diary", {})
		_diary = Diary.pick(dd.get("rules", []), diary_tags(), Diary.recent_lines(save.get("diary", []), int(dd.get("recent", 0))), rng)
	return _diary


## 결산 확정: 다음 날로 넘긴 새 저장 데이터.
func commit() -> Dictionary:
	var s := save.duplicate(true)
	if not s.has("progress"):
		s["progress"] = {}
	s["progress"]["lastWeather"] = weather()
	var line := diary_line()
	if line != "":
		var diary: Array = s.get("diary", [])
		diary.append({"day": day, "weather": weather(), "text": line})
		s["diary"] = diary.slice(maxi(0, diary.size() - int(data.get("diary", {}).get("max", 100))))
	if not event.is_empty():
		var ev_cd: Dictionary = s.get("events", {})
		ev_cd[str(event["id"])] = day + int(event.get("cooldownDays", 1))
		s["events"] = ev_cd
	if not decor_gained.is_empty():
		if not s.has("home"):
			s["home"] = {"owned": [], "placed": {}}
		for d in decor_gained:
			if not s["home"]["owned"].has(d):
				s["home"]["owned"].append(d)
	var tp := Events.treasure_progress(data["items"], treasures)
	if int(tp["total"]) > 0 and int(tp["have"]) == int(tp["total"]):
		titles_gained.append(str(cfg("daily.treasureTitle", "")))
	if not titles_gained.is_empty():
		if not s.has("collection"):
			s["collection"] = {}
		var titles: Array = s["collection"].get("titles", [])
		for ttl in titles_gained:
			if not titles.has(ttl):
				titles.append(ttl)
		s["collection"]["titles"] = titles
	s["stats"] = stats.duplicate(true)
	s["coins"] = int(s.get("coins", 0)) + coins_earned
	_stash_carried()
	var qend := Quests.end_of_day(quests, day, cfg("quests", {}))
	for it in qend["lose_items"]:
		while inventory.has(it):
			inventory.erase(it)
	if int(qend["mental"]) != 0:
		next_day["mental"] = int(next_day.get("mental", 0)) + int(qend["mental"])
	var qs: Dictionary = s.get("quests", {}).duplicate(true)
	var done_ids: Array = qs.get("done", [])
	for q in quests:
		if q["state"]["done"] and not done_ids.has(q["id"]):
			done_ids.append(q["id"])
	var cooldown: Dictionary = qs.get("cooldown", {})
	cooldown.merge(qend["cooldown"], true)
	var failed_ids: Array = qs.get("failed", [])
	for q in qend["failed"]:
		if not q.get("type", "") == "main" or not q.get("onFail", {}).get("retry", false) or int(q.get("retries", 0)) >= int(cfg("quests.retryMax", 1)):
			failed_ids.append(q["id"])
	var log: Array = qs.get("log", [])
	for q in quests:
		log.append({"day": day, "id": q["id"], "title": str(q.get("title", "")), "type": str(q.get("type", "")), "done": bool(q["state"]["done"])})
	s["quests"] = {"active": qend["carry"], "done": done_ids, "failed": failed_ids, "cooldown": cooldown, "log": log}
	s["npcRep"] = rep.duplicate(true)
	s["inventory"] = inventory.duplicate()
	if not s.has("collection"):
		s["collection"] = {}
	s["collection"]["treasures"] = treasures.duplicate()
	if not s.has("history"):
		s["history"] = {}
	s["history"]["lastNightActions"] = night_log.duplicate()
	s["pending"] = next_day.duplicate()
	s["flags"] = flags.duplicate(true)
	s["collection"]["cats"] = collected_cats.duplicate()
	s["progress"]["day"] = day if repeat_day else day + 1
	return s
