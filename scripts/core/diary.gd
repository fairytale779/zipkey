## 집사 일기 (§12): 매일 밤 한 줄. 그날 있었던 일(태그)에 맞는 줄을 고름. 순수 함수.
extends RefCounted


## 규칙 [{when: [태그…], weight, lines: [..]}] 중 태그가 다 맞는 것에서 가중치로 한 줄.
## recent: 최근에 쓴 줄 (다른 줄이 있으면 피함).
static func pick(rules: Array, tags: Array, recent: Array, rng: RandomNumberGenerator) -> String:
	var all := []
	for r in rules:
		if not r.get("when", []).all(func(t: String) -> bool: return tags.has(t)):
			continue
		for l in r.get("lines", []):
			var c := {"line": str(l), "weight": float(r.get("weight", 1)) / r["lines"].size()}
			all.append(c)
	if all.is_empty():
		return ""
	# 고를 줄이 모자라면 오래된 것부터 다시 허용 (어제 줄은 마지막까지 피함)
	var from: Array = []
	for skip in recent.size() + 1:
		var avoid := recent.slice(skip)
		from = all.filter(func(c: Dictionary) -> bool: return not avoid.has(c["line"]))
		if not from.is_empty():
			break
	var sum := 0.0
	for c in from:
		sum += c["weight"]
	var x := rng.randf() * sum
	for c in from:
		x -= c["weight"]
		if x < 0.0:
			return c["line"]
	return from[-1]["line"]


## 일기장 최근 n줄의 글.
static func recent_lines(diary: Array, n: int) -> Array:
	return diary.slice(maxi(0, diary.size() - n)).map(func(e: Dictionary) -> String: return str(e.get("text", "")))
