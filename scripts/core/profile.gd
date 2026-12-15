## 새로 시작해도 남는 기록: 지금까지 본 엔딩 → 직업 해금 (§4-1 "엔딩을 볼 때마다 하나씩").
## profile = {version, endings: [{job, ending}]}. 해금 목록은 저장하지 않고 엔딩 수로 계산함
## (나중에 이야기가 추가되면 이미 본 엔딩만큼 바로 열리도록).
extends RefCounted

const JsonData := preload("res://scripts/core/json_data.gd")


static func empty() -> Dictionary:
	return {"version": 1, "endings": []}


## 이야기가 완성된 직업 (jobs.json 순서).
static func ready_jobs(jobs: Dictionary) -> Array:
	return jobs.keys().filter(func(id: String) -> bool: return jobs[id].get("ready", false))


static func unlocked(jobs: Dictionary, profile: Dictionary) -> Array:
	return ready_jobs(jobs).slice(0, 1 + profile.get("endings", []).size())


## 엔딩 하나 기록. 반환: 이번에 새로 열린 직업 id 목록.
static func add_ending(profile: Dictionary, jobs: Dictionary, job: String, ending: String) -> Array:
	var before := unlocked(jobs, profile)
	if not profile.get("endings") is Array:
		profile["endings"] = []
	profile["endings"].append({"job": job, "ending": ending})
	return unlocked(jobs, profile).filter(func(id: String) -> bool: return not before.has(id))


## 열렸지만 아직 엔딩을 못 본 직업.
static func unplayed(jobs: Dictionary, profile: Dictionary) -> Array:
	var seen: Array = profile.get("endings", []).map(func(e: Dictionary) -> String: return str(e.get("job", "")))
	return unlocked(jobs, profile).filter(func(id: String) -> bool: return not seen.has(id))


static func from_text(text: String) -> Dictionary:
	var p: Variant = JsonData.parse(text, "profile")
	return p if p is Dictionary and p.get("endings") is Array else empty()
