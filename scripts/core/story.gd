## 챕터 스크립트·엔딩 판정 (§11). 순수 함수.
extends RefCounted


## 그날 정의. 없으면 {} (기본 아침 대사를 씀).
static func day_def(story: Dictionary, day: int) -> Dictionary:
	return story.get("days", {}).get(str(day), {})


## 그날 낮 활동: "explore" | "interview" | "delivery"
static func daytime(def: Dictionary) -> String:
	return str(def.get("daytime", "explore"))


static func last_day(story: Dictionary) -> int:
	return int(story.get("lastDay", 14))


## 엔딩 점수 (§11).
static func ending_score(stats: Dictionary, flags: Dictionary, score_cfg: Dictionary) -> float:
	var usb: bool = flags.get(str(score_cfg.get("usbFlag", "usb_delivered")), false)
	return int(stats.get("social", 0)) * float(score_cfg.get("socialWeight", 1.0)) \
		+ int(stats.get("work", 0)) * float(score_cfg.get("workWeight", 0.5)) \
		+ int(stats.get("mental", 0)) * float(score_cfg.get("mentalWeight", 0.3)) \
		+ float(score_cfg.get("usbBonus", 20) if usb else score_cfg.get("usbPenalty", -20))


## 반환 {ending: 정의, score, bonus: bool}
static func ending(stats: Dictionary, flags: Dictionary, data: Dictionary) -> Dictionary:
	var score := ending_score(stats, flags, data.get("score", {}))
	var chosen: Dictionary = {}
	for e in data.get("endings", []):
		if score >= float(e.get("minScore", -999)):
			chosen = e
			break
	var b: Dictionary = data.get("bonus", {})
	var bonus: bool = not b.is_empty() and chosen.get("id") == b.get("needEnding") \
		and int(stats.get(str(b.get("stat", "love")), 0)) >= int(b.get("min", 40))
	return {"ending": chosen, "score": score, "bonus": bonus}
