## 퀘스트 (§11). 순수 함수. 씬·오토로드 의존 없음.
## 의뢰 정의(data/quests/*.json) → 그날의 의뢰 인스턴스 → 하루 동안 일어난 일(이벤트)로 진행.
##
## 인스턴스: 정의 복사본(템플릿 채움) + state {count, delivered, given, done, failed} + retries.
## 이벤트: {type: pick|arrive|talk|slot|care|minigame|choice, ...}
extends RefCounted

const WEEKDAYS := ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]


static func weekday(day: int, week_start: String) -> String:
	var start := maxi(0, WEEKDAYS.find(week_start))
	return WEEKDAYS[(start + day - 1) % 7]


## 밖에 안 나가도 되는 목표
const HOME_KINDS := ["minigame", "care", "stay"]


## ctx: {chapter, day, weather, flags, stats, collected, weekday, strays}
static func cond_ok(cond: Dictionary, ctx: Dictionary) -> bool:
	if cond.has("chapter") and int(cond["chapter"]) != int(ctx.get("chapter", 1)):
		return false
	if cond.has("day") and int(cond["day"]) != int(ctx.get("day", 0)):
		return false
	if cond.has("weather") and str(cond["weather"]) != str(ctx.get("weather", "")):
		return false
	if cond.has("notWeather") and str(cond["notWeather"]) == str(ctx.get("weather", "")):
		return false
	var flags: Dictionary = ctx.get("flags", {})
	if cond.has("flag") and not flags.get(str(cond["flag"]), false):
		return false
	if cond.has("notFlag") and flags.get(str(cond["notFlag"]), false):
		return false
	var stats: Dictionary = ctx.get("stats", {})
	for k in cond.get("statMax", {}):
		if int(stats.get(k, 0)) > int(cond["statMax"][k]):
			return false
	for k in cond.get("statMin", {}):
		if int(stats.get(k, 0)) < int(cond["statMin"][k]):
			return false
	if cond.has("weekday") and str(cond["weekday"]) != str(ctx.get("weekday", "")):
		return false
	if cond.has("weekdays") and not cond["weekdays"].has(str(ctx.get("weekday", ""))):
		return false
	if cond.get("uncollected", false) and uncollected_strays(ctx).is_empty():
		return false
	if cond.has("chapterMin") and int(ctx.get("chapter", 1)) < int(cond["chapterMin"]):
		return false
	var rep: Dictionary = ctx.get("rep", {})
	for k in cond.get("repMin", {}):
		if int(rep.get(k, 0)) < int(cond["repMin"][k]):
			return false
	var done: Array = ctx.get("done", [])
	if cond.has("after") and not done.has(str(cond["after"])):
		return false
	if cond.has("afterWeather") and str(cond["afterWeather"]) != str(ctx.get("lastWeather", "")):
		return false
	if cond.get("dailyOnly", false) and not ctx.get("daily", false):
		return false
	if cond.get("anniversary", false) and not ctx.get("anniversary", false):
		return false
	return true


static func uncollected_strays(ctx: Dictionary) -> Array:
	var out := []
	var got: Array = ctx.get("collected", [])
	for n in ctx.get("strays", []):
		if not got.has(n["id"]):
			out.append(n)
	return out


## 정의 → 인스턴스. 템플릿({target}, {targetName})과 place:any 를 채움.
## open_places: 그날 갈 수 있는 장소 id (NPC place:any 용).
static func instance(def: Dictionary, ctx: Dictionary, rng: RandomNumberGenerator, open_places: Array = []) -> Dictionary:
	var q: Dictionary = def.duplicate(true)
	q["base"] = str(def["id"])
	var tpl: Dictionary = def.get("template", {})
	var choices: Array = tpl.get("target", [])
	if tpl.get("fromNpcs", "") == "stray":
		choices = []
		for n in uncollected_strays(ctx):
			choices.append({"id": n["id"], "name": n.get("name", n["id"])})
	if not choices.is_empty():
		var pick: Dictionary = choices[rng.randi() % choices.size()]
		q = _fill(q, {"{target}": str(pick["id"]), "{targetName}": str(pick.get("name", pick["id"]))})
		q["base"] = str(def["id"])
		q["id"] = "%s:%s" % [def["id"], pick["id"]]
	for n in q.get("npcs", []):
		if str(n.get("place", "")) == "any" and not open_places.is_empty():
			n["place"] = open_places[rng.randi() % open_places.size()]
	q["state"] = {"count": 0, "delivered": 0, "given": false, "done": false, "failed": false, "tried": false}
	q["retries"] = int(def.get("retries", 0))
	return q


static func _fill(v: Variant, rep: Dictionary) -> Variant:
	if v is String:
		var s: String = v
		for k in rep:
			s = s.replace(k, rep[k])
		return s
	if v is Array:
		var a := []
		for x in v:
			a.append(_fill(x, rep))
		return a
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _fill(v[k], rep)
		return d
	return v


## 그날의 의뢰 목록.
## carry: 어제 실패해서 넘어온 메인 의뢰(인스턴스). defs: {main: [], pool: []}.
## cfg: config.quests. cooldown: {base id: 다시 나올 수 있는 날}. last_day: 챕터 마지막 날.
static func todays(carry: Array, defs: Dictionary, ctx: Dictionary, cfg: Dictionary, cooldown: Dictionary, last_day: int, rng: RandomNumberGenerator, open_places: Array) -> Array:
	var out: Array = []
	for q in carry:
		var c: Dictionary = q.duplicate(true)
		c["state"] = {"count": 0, "delivered": 0, "given": false, "done": false, "failed": false, "tried": false}
		out.append(c)
	for d in defs.get("main", []):
		if cond_ok(d.get("condition", {}), ctx):
			out.append(instance(d, ctx, rng, open_places))
	var day := int(ctx.get("day", 0))
	var max_active := int(cfg.get("maxActive", 3))
	var daily: bool = cfg.get("daily", false)
	if (not daily and (day < int(cfg.get("poolFromDay", 3)) or day >= last_day)) or out.size() >= max_active:
		return out
	# 랜덤 풀: 종류별로 최대 1개, 남은 칸만큼. 같은 물건을 쓰는 의뢰와 겹치지 않게.
	var used_items := {}
	var used_types := {}
	var load := 0
	for q in out:
		load += mouth_load(q)
		used_items[str(q.get("goal", {}).get("item", ""))] = true
		used_types[str(q.get("type", ""))] = true
	var cands: Array = []
	var rares: Array = []
	var done: Array = ctx.get("done", [])
	for d in defs.get("pool", []):
		if int(cooldown.get(str(d["id"]), 0)) > day:
			continue
		var cond: Dictionary = d.get("condition", {})
		if cond.get("once", false) and done.has(str(d["id"])):
			continue
		# 집에서 보내는 날(주말)엔 밖에 나가야 하는 의뢰를 안 뽑음
		if cfg.get("homeOnly", false) and not str(d.get("goal", {}).get("kind", "")) in HOME_KINDS:
			continue
		if not cond_ok(cond, ctx):
			continue
		if cond.has("chance") and rng.randf() >= float(cond["chance"]):
			continue
		var item := str(d.get("goal", {}).get("item", ""))
		if item != "" and not item.contains("{") and used_items.has(item):
			continue
		if load + mouth_load(d) > int(ctx.get("mouth", 99)):
			continue
		if d.get("rare", false):
			rares.append(d)
		else:
			cands.append(d)
	# 희귀 의뢰: 그날 rareChance 확률로 하나 (§11-9). 냥이 집회 힌트가 있으면 확률 ↑
	var flags: Dictionary = ctx.get("flags", {})
	var rare_p := float(cfg.get("rareHintChance" if flags.get("rare_hint", false) else "rareChance", 0.0))
	if not rares.is_empty() and rng.randf() < rare_p:
		out.append(instance(_weighted(rares, rng), ctx, rng, open_places))
		if out.size() >= max_active:
			return out
	var types: Array = []
	for d in cands:
		if not types.has(d["type"]):
			types.append(d["type"])
	_shuffle(types, rng)
	for t in types:
		if out.size() >= max_active:
			break
		if used_types.has(t) and t != "board":
			continue
		var of_type: Array = cands.filter(func(d: Dictionary) -> bool: return d["type"] == t)
		# 이미 뽑힌 의뢰와 부딪히면(같은 물건·같은 자리 NPC·입 칸 초과) 빼고 다시
		while not of_type.is_empty():
			var d := _weighted(of_type, rng)
			var q := instance(d, ctx, rng, open_places)
			if not clashes(q, out, int(ctx.get("mouth", 99))):
				out.append(q)
				break
			of_type.erase(d)
	return out


## 새 의뢰 q 가 오늘 의뢰들과 같이 못 하는 조합인지. 장소마다 NPC 는 한 명만 설 수 있음.
static func clashes(q: Dictionary, list: Array, mouth: int) -> bool:
	var item := str(q.get("goal", {}).get("item", ""))
	var total := mouth_load(q)
	for o in list:
		total += mouth_load(o)
		if item != "" and item == str(o.get("goal", {}).get("item", "")):
			return true
		for a in q.get("npcs", []):
			for b in o.get("npcs", []):
				if (a["place"] == b["place"]) != (a["id"] == b["id"]):
					return true
	return total > mouth


## 마감 직전 방문 의뢰: 그 장소에 이미 서 있고 시간이 됐는지.
static func late_visit_due(list: Array, place: String, time_left: float) -> bool:
	for q in active(list):
		var g: Dictionary = q.get("goal", {})
		if g.has("lateSec") and str(g.get("place", "")) == place and time_left <= float(g["lateSec"]):
			return true
	return false


## 이 의뢰로 입에 물어야 하는 물건 수 (입 슬롯을 넘는 조합은 안 뽑음).
static func mouth_load(q: Dictionary) -> int:
	var g: Dictionary = q.get("goal", {})
	if str(g.get("kind", "")) in ["fetch", "find", "deliver"]:
		return maxi(1, int(g.get("count", 1)))
	return 0


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: Variant = a[i]
		a[i] = a[j]
		a[j] = tmp


static func _weighted(list: Array, rng: RandomNumberGenerator) -> Dictionary:
	var sum := 0.0
	for d in list:
		sum += float(d.get("weight", 1))
	var r := rng.randf() * sum
	for d in list:
		r -= float(d.get("weight", 1))
		if r < 0.0:
			return d
	return list[-1]


static func need(q: Dictionary) -> int:
	return maxi(1, int(q.get("goal", {}).get("count", 1)))


## 진행도 [지금, 목표]. 표시용.
static func progress(q: Dictionary) -> Array:
	var g: Dictionary = q.get("goal", {})
	var st: Dictionary = q["state"]
	if st["done"]:
		return [need(q), need(q)]
	match str(g.get("kind", "")):
		"fetch", "find":
			return [mini(maxi(int(st["count"]), int(st["delivered"])), need(q)), need(q)]
		"care", "stay":
			return [mini(int(st["count"]), need(q)), need(q)]
	return [0, 1]


## 아직 진행 중인 의뢰.
static func active(list: Array) -> Array:
	return list.filter(func(q: Dictionary) -> bool: return not q["state"]["done"] and not q["state"]["failed"])


## 오늘 탐험 시작 때 깔 물건: [{key: "장소.곳"|"any", item, sniff}]. 진행 중 의뢰만.
static func spawns(list: Array) -> Array:
	var out := []
	for q in active(list):
		var g: Dictionary = q.get("goal", {})
		for s in g.get("spawn", []):
			out.append({"key": str(s.get("spot", "any")), "item": str(s.get("item", g.get("item", ""))), "sniff": bool(s.get("sniff", false)), "quest": q["id"]})
	return out


## 탐험 시작 때 입에 물고 나갈 물건.
static func start_items(list: Array) -> Array:
	var out := []
	for q in active(list):
		var g: Dictionary = q.get("goal", {})
		if g.get("start", false):
			out.append(str(g["item"]))
	return out


## 그 장소에 나타날 NPC id 들.
static func npcs_at(list: Array, place: String) -> Array:
	var out := []
	for q in active(list):
		for n in q.get("npcs", []):
			if str(n.get("place", "")) == place and not out.has(n["id"]):
				out.append(str(n["id"]))
	return out


## 그 장소에 개가 꼭 나오게 하는 의뢰 (몰래 통과). 없으면 -1.
static func dog_chance_at(list: Array, place: String) -> float:
	var c := -1.0
	for q in active(list):
		var g: Dictionary = q.get("goal", {})
		if str(g.get("kind", "")) == "sneak" and str(g.get("place", "")) == place:
			c = maxf(c, float(g.get("dogChance", 1.0)))
	return c


## 아직 안 한 미니게임 id (아침 → 탐험 사이에 할 것). 메인 먼저.
static func pending_minigames(list: Array) -> Array:
	var out := []
	for q in active(list):
		var g: Dictionary = q.get("goal", {})
		if str(g.get("kind", "")) == "minigame" and not q["state"]["tried"]:
			out.append(str(g["minigame"]))
	return out


## 이벤트 하나 처리. carried 는 입에 문 물건 (배달하면 여기서 뺌).
## 반환 {completed: [인스턴스], gave: [{quest, item}], full: bool}
static func on_event(list: Array, ev: Dictionary, carried: Array, mouth_max: int = 99) -> Dictionary:
	var res := {"completed": [], "gave": [], "full": false, "returned": []}
	var t := str(ev.get("type", ""))
	for q in active(list):
		var g: Dictionary = q.get("goal", {})
		var st: Dictionary = q["state"]
		var kind := str(g.get("kind", ""))
		var item := str(g.get("item", ""))
		var dest := str(g.get("deliverTo", ""))
		match t:
			"pick":
				if (kind == "fetch" or kind == "find") and str(ev.get("item", "")) == item:
					st["count"] = int(st["count"]) + 1
					if dest == "" and int(st["count"]) >= need(q):
						_complete(q, res)
			"arrive":
				var place := str(ev.get("place", ""))
				if dest == "place:" + place and _has(carried, item, need(q)):
					_take_from(carried, item, need(q))
					_complete(q, res)
				elif kind == "visit" and str(g.get("place", "")) == place and (not g.has("lateSec") or float(ev.get("timeLeft", 999.0)) <= float(g["lateSec"])):
					_complete(q, res)
				elif kind == "sneak" and str(g.get("place", "")) == place and ev.get("safe", false):
					_complete(q, res)
			"talk":
				var npc := str(ev.get("npc", ""))
				if (kind == "talk" or kind == "lure") and str(g.get("npc", "")) == npc:
					_complete(q, res)
				elif dest == "npc:" + npc and _has(carried, item, need(q)):
					_take_from(carried, item, need(q))
					_complete(q, res)
				elif str(g.get("giveFrom", "")) == npc and not st["given"]:
					if carried.size() >= mouth_max:
						res["full"] = true
					else:
						carried.append(item)
						st["given"] = true
						res["gave"].append({"quest": q, "item": item})
			"drop":
				# 내려놓거나 개한테 뺏김 → 모은 수 되돌림. 받은 물건(콩이 등)은 주인에게 돌아감
				if str(ev.get("item", "")) == item:
					if g.has("giveFrom") and st["given"]:
						st["given"] = false
						res["returned"].append(q)
					elif kind == "fetch" or kind == "find":
						st["count"] = maxi(0, int(st["count"]) - 1)
			"slot":
				var sid := str(ev.get("slot", ""))
				if dest.begins_with("slot:") and str(ev.get("item", "")) == item and (dest == "slot:any" or dest == "slot:" + sid):
					st["delivered"] = int(st["delivered"]) + 1
					if int(st["delivered"]) >= need(q):
						_complete(q, res)
			"care":
				if (kind == "care" or kind == "stay") and str(g.get("action", "")) == str(ev.get("action", "")):
					st["count"] = int(st["count"]) + 1
					if int(st["count"]) >= need(q):
						_complete(q, res)
			"minigame":
				if (kind == "minigame" or kind == "timed") and str(g.get("minigame", "")) == str(ev.get("id", "")):
					st["tried"] = true
					if ev.get("success", false):
						_complete(q, res)
					elif kind == "timed":
						st["failed"] = true
			"choice":
				if kind == "choice":
					_complete(q, res)
	return res


static func _complete(q: Dictionary, res: Dictionary) -> void:
	q["state"]["done"] = true
	res["completed"].append(q)


static func _has(carried: Array, item: String, n: int) -> bool:
	return item != "" and carried.count(item) >= n


static func _take_from(carried: Array, item: String, n: int) -> void:
	for i in n:
		carried.erase(item)


## 하루 끝. 못 끝낸 의뢰 정리.
## 반환 {carry: [다음 날로 넘길 메인], failed: [인스턴스], mental: 실패 페널티 합, lose_items: [], cooldown: {base: 날}}
static func end_of_day(list: Array, day: int, cfg: Dictionary) -> Dictionary:
	var out := {"carry": [], "failed": [], "mental": 0, "lose_items": [], "cooldown": {}}
	var cd := int(cfg.get("cooldownDays", 7))
	for q in list:
		var st: Dictionary = q["state"]
		if str(q["base"]).begins_with("pool_"):
			out["cooldown"][str(q["base"])] = day + cd
		if st["done"]:
			continue
		st["failed"] = true
		out["failed"].append(q)
		var of: Dictionary = q.get("onFail", {})
		out["lose_items"].append_array(of.get("loseItems", []))
		if q.get("type", "") == "main" and of.get("retry", false):
			out["mental"] += int(of.get("mental", cfg.get("failMental", -5)))
			if int(q.get("retries", 0)) < int(cfg.get("retryMax", 1)):
				var c: Dictionary = q.duplicate(true)
				c["retries"] = int(q.get("retries", 0)) + 1
				c["retry"] = true
				out["carry"].append(c)
	return out
