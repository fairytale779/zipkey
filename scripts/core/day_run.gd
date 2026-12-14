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

var data: Dictionary
var rng: RandomNumberGenerator
var save: Dictionary  ## 시작 시점 저장 데이터 복사본

var day: int
var stats: Dictionary
var start_stats: Dictionary
var coins_earned := 0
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
var request_state := ""  ## "" 없음 | "none" 아직 | "active" 받음 | "done" 완료
var minigame_result: Dictionary = {}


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
	flags = save.get("flags", {}).duplicate(true)
	collected_cats = save.get("collection", {}).get("cats", []).duplicate()
	if day_def.has("request"):
		request_state = "none"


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
	Stats.add_into(morning_deltas, _apply(day_def.get("morningEffects", {})))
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
	return str(day_def.get("weather", ""))


## 선택 이벤트 (예: 9일차 친구 방문). 반환 {deltas, line}
func choose(option_id: String) -> Dictionary:
	if choice_made != "":
		return {}
	for o in day_def.get("choice", {}).get("options", []):
		if o["id"] == option_id:
			choice_made = option_id
			if o.has("flag"):
				flags[str(o["flag"])] = true
			return {"deltas": _apply(o.get("effects", {})), "line": str(o.get("line", ""))}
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
func pick(id: String) -> String:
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
	return "carried"


## 동네 냥이 의뢰 (§6-2). 말 걸기 → 처음엔 의뢰 받음("ask"), 의뢰 물건을 물고 있으면 완료("done").
## 완료 시 코인 보상 (성격 보정). 물건은 그대로 입에 남음 (집사에게 가져가라는 의뢰).
func talk_npc() -> String:
	var req: Dictionary = day_def.get("request", {})
	if req.is_empty() or request_state == "done":
		return ""
	if carried.has(str(req["item"])):
		request_state = "done"
		coins_earned += request_reward()
		if req.has("flag"):
			flags[str(req["flag"])] = true
		if req.has("collect") and not collected_cats.has(req["collect"]):
			collected_cats.append(req["collect"])
		return "done"
	request_state = "active"
	return "ask"


func request_reward() -> int:
	return roundi(int(day_def.get("request", {}).get("reward", 0)) * peffect("requestRewardMul", 1.0))


## 개와 닿았을 때 들켰는지 (§6-2, 새침 -50%).
func dog_detects() -> bool:
	return rng.randf() < float(cfg("explore.dogDetectChance", 1.0)) * peffect("dogDetectMul", 1.0)


## 들고 있던 아이템 1개를 랜덤으로 떨어뜨림. 없으면 "".
func drop_random() -> String:
	if carried.is_empty():
		return ""
	var i := rng.randi() % carried.size()
	var id: String = carried[i]
	carried.remove_at(i)
	return id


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
		var r := {"slot": sid, "item": item, "found": false, "success": false, "deltas": {}, "repeat": false}
		if rng.randf() < float(slot.get("findChance", 1.0)):
			r["found"] = true
			var res := _item_effect(item, true)
			r.merge(res, true)
		else:
			inventory.append(item)
		evening_results.append(r)
	placed.clear()
	inventory.append_array(carried)
	carried.clear()
	return evening_results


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
	if a.has("days") and not a["days"].has(day):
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
	return minigame_result


## USB 배달 결과 적용 (14일차).
func apply_delivery(success: bool, cfg: Dictionary) -> Dictionary:
	var branch: Dictionary = cfg.get("success" if success else "fail", {})
	if success:
		flags[str(cfg.get("flag", "usb_delivered"))] = true
	minigame_result = {"type": "delivery", "success": success, "deltas": _apply(branch.get("effects", {})), "line": str(branch.get("line", ""))}
	return minigame_result


## 챕터 마지막 날이고 재도전이 아니면 결산 뒤 엔딩.
func is_chapter_end() -> bool:
	return not repeat_day and day >= Story.last_day(data.get("story", {}))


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
	for h in data["settlement"].get("bondHints", []):
		if b >= int(h["min"]):
			return str(h["text"])
	return ""


## 결산 확정: 다음 날로 넘긴 새 저장 데이터.
func commit() -> Dictionary:
	var s := save.duplicate(true)
	s["stats"] = stats.duplicate(true)
	s["coins"] = int(s.get("coins", 0)) + coins_earned
	inventory.append_array(carried)
	carried.clear()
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
