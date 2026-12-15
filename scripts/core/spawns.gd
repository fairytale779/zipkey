## 낮 탐험 아이템 배치 (§6-4). 순수 함수.
extends RefCounted


## rules: data/spawns_ch1.json. spawn_count: 맵의 스폰 지점 수.
## 반환 [{item, spawn, hidden}]. 그날 고정 스폰이 먼저, 나머지는 가중치 랜덤으로 빈 지점에.
## spot_ids: 고정 스폰이 "spot" 이름으로 적혀 있을 때 번호로 바꾸는 표. closed: 못 쓰는 번호.
## flags: rules.flagged 의 플래그가 있으면 그 물건도 고정 스폰 (예: 매일 생선).
static func roll(rules: Dictionary, spawn_count: int, day: int, rng: RandomNumberGenerator, spot_ids: Array = [], closed: Array = [], flags: Dictionary = {}) -> Array:
	var out := []
	var free := []
	for i in spawn_count:
		if not closed.has(i):
			free.append(i)
	var fixed: Array = rules.get("fixed", {}).get(str(day), []).duplicate()
	for f in rules.get("flagged", []):
		if flags.get(str(f.get("flag", "")), false):
			fixed.append(f)
	for f in fixed:
		var sp := spot_ids.find(f["spot"]) if f.has("spot") else int(f.get("spawn", -1))
		if free.has(sp):
			free.erase(sp)
			out.append({"item": str(f["item"]), "spawn": sp, "hidden": false})
	var count: Array = rules.get("count", [6, 8])
	var total := mini(rng.randi_range(int(count[0]), int(count[1])), spawn_count)
	var hidden_chance := float(rules.get("hiddenChance", 0.0))
	var pool: Array = rules.get("pool", [])
	while out.size() < total and not free.is_empty() and not pool.is_empty():
		var sp: int = free[rng.randi() % free.size()]
		free.erase(sp)
		out.append({"item": weighted_pick(pool, rng), "spawn": sp, "hidden": rng.randf() < hidden_chance})
	return out


## pool: [{item, weight}]
static func weighted_pick(pool: Array, rng: RandomNumberGenerator) -> String:
	var sum := 0.0
	for p in pool:
		sum += float(p.get("weight", 1))
	var r := rng.randf() * sum
	for p in pool:
		r -= float(p.get("weight", 1))
		if r < 0.0:
			return str(p["item"])
	return str(pool[-1]["item"])
