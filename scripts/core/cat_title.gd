## 자동 칭호 판정 (§5-2). data/cat_titles.json 을 위에서부터 보고 처음 맞는 것 하나.
##
## 조건 문법 ("when"):
##   "<레이어>": [허용값...]   해당 값이 목록에 있어야 함
##   "marksAny": [마크...]     마크 중 하나라도 있으면 통과
##   "any": [조건, 조건...]     하위 조건 중 하나만 맞으면 통과
##   키끼리는 AND. 빈 조건 {} 은 항상 통과(기본 칭호).
extends RefCounted


static func title_for(cat: Dictionary, titles: Array) -> Dictionary:
	for t in titles:
		if matches(cat, t.get("when", {})):
			return t
	return {}


static func find_by_id(titles: Array, id: String) -> Dictionary:
	for t in titles:
		if t.get("id") == id:
			return t
	return {}


static func matches(cat: Dictionary, cond: Dictionary) -> bool:
	for key in cond:
		var want: Array = cond[key]
		match key:
			"any":
				var ok := false
				for sub in want:
					if matches(cat, sub):
						ok = true
						break
				if not ok:
					return false
			"marksAny":
				var hit := false
				for m in cat.get("marks", []):
					if want.has(m):
						hit = true
						break
				if not hit:
					return false
			_:
				if not want.has(cat.get(key)):
					return false
	return true
