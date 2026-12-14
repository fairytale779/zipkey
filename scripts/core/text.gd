## 대사 치환·고르기. 순수 함수.
extends RefCounted


## "{butler}가 {item}을…" 의 {키} 를 vars 값으로 바꿈.
static func fill(text: String, vars: Dictionary) -> String:
	var out := text
	for k in vars:
		out = out.replace("{%s}" % k, str(vars[k]))
	return out


## 문자열 또는 문자열 배열에서 하나. 비면 "".
static func pick(v: Variant, rng: RandomNumberGenerator) -> String:
	if v is Array:
		return "" if v.is_empty() else str(v[rng.randi() % v.size()])
	return "" if v == null else str(v)


## 밤 행동 반응 대사 (§9): reactions[action][success|fail][band]
static func reaction(reactions: Dictionary, action_id: String, success: bool, band: String, rng: RandomNumberGenerator) -> String:
	var by_result: Dictionary = reactions.get(action_id, {}).get("success" if success else "fail", {})
	return pick(by_result.get(band, by_result.get("mid", [])), rng)
