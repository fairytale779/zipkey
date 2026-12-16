## 기기 설정 (소리 크기). 게임 기록과 따로 저장해서 새로 시작해도 남음. 순수 로직.
extends RefCounted

const VERSION := 1
const KEYS := ["music", "sfx"]


## levels: data/audio.json 의 크기 단계 목록 [{id, name, gain}], fallback: 처음 값.
static func defaults(fallback: String) -> Dictionary:
	var s := {"version": VERSION}
	for k in KEYS:
		s[k] = fallback
	return s


## 저장된 글 → 설정. 깨졌거나 모르는 값은 처음 값으로.
static func from_text(text: String, levels: Array, fallback: String) -> Dictionary:
	var s := defaults(fallback)
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return s
	for k in KEYS:
		var v := str(json.data.get(k, ""))
		if levels.any(func(l: Dictionary) -> bool: return l["id"] == v):
			s[k] = v
	return s


## 단계 id → 크기 배율 (0 = 끔).
static func gain(levels: Array, id: String) -> float:
	for l in levels:
		if l["id"] == id:
			return float(l["gain"])
	return 1.0
