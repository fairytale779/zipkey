## 동네 탐색 (낮, OPEN_QUESTIONS #28). 순수 함수: 장소·뒤질 곳·길 찾기.
extends RefCounted


static func place(map: Dictionary, id: String) -> Dictionary:
	for p in map.get("places", []):
		if p["id"] == id:
			return p
	return {}


## 뒤질 곳 전체 id ("장소.곳") — 스폰 번호 순서.
static func spot_ids(map: Dictionary) -> Array:
	var out := []
	for p in map.get("places", []):
		for s in p.get("spots", []):
			out.append("%s.%s" % [p["id"], s["id"]])
	return out


## 오늘 갈 수 없는 장소. 비: outdoor 장소. 배달 날이 아니면 deliveryOnly 장소.
static func closed_places(map: Dictionary, rain: bool, delivery: bool) -> Array:
	var out := []
	for p in map.get("places", []):
		if (rain and p.get("outdoor", false)) or (not delivery and p.get("deliveryOnly", false)):
			out.append(p["id"])
	return out


## 가장 빠른 길 (다익스트라). 반환 {path: [출발 제외 장소들], sec}. 못 가면 {}.
static func route(map: Dictionary, from: String, to: String, closed: Array = []) -> Dictionary:
	if from == to:
		return {"path": [], "sec": 0.0}
	if closed.has(to):
		return {}
	var dist := {from: 0.0}
	var prev := {}
	var todo := [from]
	while not todo.is_empty():
		var best: String = todo[0]
		for n in todo:
			if dist[n] < dist[best]:
				best = n
		todo.erase(best)
		if best == to:
			break
		for l in map.get("links", []):
			var other := ""
			if l[0] == best:
				other = l[1]
			elif l[1] == best:
				other = l[0]
			if other == "" or closed.has(other):
				continue
			var d: float = dist[best] + float(l[2])
			if not dist.has(other) or d < dist[other]:
				dist[other] = d
				prev[other] = best
				if not todo.has(other):
					todo.append(other)
	if not dist.has(to):
		return {}
	var path := [to]
	while prev.get(path[0], from) != from:
		path.push_front(prev[path[0]])
	return {"path": path, "sec": dist[to]}


## 구간 하나의 시간.
static func link_sec(map: Dictionary, a: String, b: String) -> float:
	for l in map.get("links", []):
		if (l[0] == a and l[1] == b) or (l[0] == b and l[1] == a):
			return float(l[2])
	return 0.0


## 점프력 단계로 이 곳을 뒤질 수 있는지.
static func can_reach(spot: Dictionary, jump_level: int) -> bool:
	return jump_level >= int(spot.get("reach", 1))
