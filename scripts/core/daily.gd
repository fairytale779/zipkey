## 일상 모드 (챕터 1 엔딩 뒤, §3-1). 순수 함수.
## 하루 정의를 만들고, 현실 날짜 기준 하루 N판 제한을 셈. save["daily"] = {date: "YYYY-MM-DD", plays: n}
extends RefCounted



static func is_daily_day(day: int, last_day: int) -> bool:
	return day > last_day


## 일상 하루 정의: 날씨(가중치) + 멘탈 구간별 아침 대사 한 세트 (+ 날씨 대사).
static func day_def(daily: Dictionary, cfg: Dictionary, band: String, rng: RandomNumberGenerator, month: int = 0) -> Dictionary:
	var weights: Dictionary = season_weather(cfg, month)
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var r := rng.randf() * total
	var weather := "sunny"
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			weather = str(k)
			break
	var sets: Array = daily.get("morning", {}).get(band, [])
	var lines: Array = []
	if not sets.is_empty():
		lines = (sets[rng.randi() % sets.size()] as Array).duplicate(true)
	var wl: Variant = daily.get("weatherLines", {}).get(weather, null)
	if wl is Dictionary:
		lines.append(wl)
	return {"weather": weather, "morning": lines, "daily": true}


## 현실 달 → 계절 날씨 가중치 (§11-4). month 0 이면 기본 가중치.
static func season_weather(cfg: Dictionary, month: int) -> Dictionary:
	for k in cfg.get("seasons", {}):
		var s: Dictionary = cfg["seasons"][k]
		if s.get("months", []).has(month):
			return s.get("weather", {})
	return cfg.get("weather", {"sunny": 1})


static func season_of(cfg: Dictionary, month: int) -> String:
	for k in cfg.get("seasons", {}):
		if cfg["seasons"][k].get("months", []).has(month):
			return str(k)
	return ""


## 하루 랜덤 의뢰 수.
static func quest_count(cfg: Dictionary, rng: RandomNumberGenerator) -> int:
	var lo := int(cfg.get("questsMin", 1))
	var hi := maxi(lo, int(cfg.get("questsMax", 2)))
	return lo + rng.randi() % (hi - lo + 1)


## 오늘(현실 날짜) 끝낸 판 수.
static func plays_today(save: Dictionary, today: String) -> int:
	var d: Dictionary = save.get("daily", {})
	return int(d.get("plays", 0)) if str(d.get("date", "")) == today else 0


static func can_play(save: Dictionary, today: String, cfg: Dictionary) -> bool:
	return plays_today(save, today) < int(cfg.get("playsPerDay", 3))


## 한 판 끝냄 → 기록.
static func record_play(save: Dictionary, today: String) -> void:
	save["daily"] = {"date": today, "plays": plays_today(save, today) + 1}


## 다음 자정까지 남은 초. now = {hour, minute, second}
static func seconds_to_midnight(now: Dictionary) -> int:
	return maxi(0, 86400 - (int(now.get("hour", 0)) * 3600 + int(now.get("minute", 0)) * 60 + int(now.get("second", 0))))
