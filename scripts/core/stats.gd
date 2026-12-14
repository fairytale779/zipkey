## 스탯 계산 (§4). 순수 함수만.
extends RefCounted


## deltas × mult (반올림) 를 stats 에 더하고 lo~hi 로 자름. stats 를 직접 바꾸고,
## 실제로 바뀐 양만 { stat: 변화량 } 으로 돌려줌 (0은 빠짐).
static func apply(stats: Dictionary, deltas: Dictionary, mult: float = 1.0, lo: int = 0, hi: int = 100) -> Dictionary:
	var applied := {}
	for k in deltas:
		var d := scaled(int(deltas[k]), mult)
		var before := int(stats.get(k, 0))
		var after := clampi(before + d, lo, hi)
		stats[k] = after
		if after != before:
			applied[k] = after - before
	return applied


## 배율 적용 후 반올림 (0.5는 0에서 먼 쪽으로: 4.5→5, -7.5→-8).
static func scaled(d: int, mult: float) -> int:
	return roundi(d * mult)


## §4-2 유도 성공 확률. delta 는 성격 보정(%p, 예: -0.05).
static func induction_chance(stats: Dictionary, cfg: Dictionary, delta: float = 0.0) -> float:
	var p := float(cfg["base"]) \
		+ int(stats.get("mental", 0)) * float(cfg["mentalWeight"]) \
		+ int(stats.get("bond", 0)) * float(cfg["bondWeight"]) \
		+ delta
	return clampf(p, float(cfg["min"]), float(cfg["max"]))


## 멘탈 구간: "low" | "mid" | "high".
static func mental_band(mental: int, bands: Dictionary) -> String:
	if mental <= int(bands.get("lowMax", 30)):
		return "low"
	if mental <= int(bands.get("midMax", 60)):
		return "mid"
	return "high"


## §4-3 반복 페널티 배율. done_today 는 오늘 밤 이미 한 행동 id 목록(이번 행동 전).
## 같은 날 반복과 직전 밤 반복이 겹치면 곱함.
static func repeat_multiplier(action_id: String, done_today: Array, last_night: Array, cfg: Dictionary) -> float:
	var m := 1.0
	var n := done_today.count(action_id)
	if n == 1:
		m *= float(cfg["sameDaySecond"])
	elif n >= 2:
		m *= float(cfg["sameDayThird"])
	if last_night.has(action_id):
		m *= float(cfg["sameAsLastNight"])
	return m


## total 에 deltas 를 더함 (변화량 누적용).
static func add_into(total: Dictionary, deltas: Dictionary) -> void:
	for k in deltas:
		total[k] = int(total.get(k, 0)) + int(deltas[k])
