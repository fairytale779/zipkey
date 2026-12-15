## 일상 이벤트 (§12, data/events.json): 하루에 많아야 하나. 순수 함수.
## save["events"] = {이벤트 id: 다시 나올 수 있는 날}
extends RefCounted

const Quests := preload("res://scripts/core/quests.gd")


## 위에서부터 보고 조건·확률·재등장 금지를 통과한 첫 이벤트. 없으면 {}.
static func pick(defs: Array, ctx: Dictionary, cooldown: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var day := int(ctx.get("day", 0))
	for e in defs:
		if int(cooldown.get(str(e["id"]), 0)) > day:
			continue
		var cond: Dictionary = e.get("condition", {})
		if not Quests.cond_ok(cond, ctx):
			continue
		if cond.has("chance") and rng.randf() >= float(cond["chance"]):
			continue
		return e
	return {}


## 이벤트를 하루 정의에 얹음: 아침 대사 교체(날씨 대사는 유지), 낮 활동, 아침 효과, 밤 행동.
static func apply_to(day_def: Dictionary, e: Dictionary, weather_line: Variant, rng: RandomNumberGenerator) -> Dictionary:
	var d := day_def.duplicate(true)
	d["event"] = str(e["id"])
	var sets: Array = e.get("morning", [])
	if not sets.is_empty():
		d["morning"] = (sets[rng.randi() % sets.size()] as Array).duplicate(true)
		if weather_line is Dictionary and e.get("weatherLine", true):
			d["morning"].append(weather_line)
	if e.has("daytime"):
		d["daytime"] = str(e["daytime"])
	if e.has("effects"):
		d["morningEffects"] = e["effects"]
	d["nightActions"] = e.get("nightActions", [])
	return d


## 아직 못 모은 보물 (희귀는 빼고). 대청소에서 나올 것.
static func missing_treasures(items: Array, owned: Array) -> Array:
	var out := []
	for i in items:
		if i.get("treasure", false) and not i.get("rare", false) and not owned.has(i["id"]):
			out.append(str(i["id"]))
	return out


## 보물 상자 완성도 {have, total, percent}.
static func treasure_progress(items: Array, owned: Array) -> Dictionary:
	var total := 0
	var have := 0
	for i in items:
		if i.get("treasure", false):
			total += 1
			if owned.has(i["id"]):
				have += 1
	return {"have": have, "total": total, "percent": floori(100.0 * have / total) if total > 0 else 0}
