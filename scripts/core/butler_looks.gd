## 상태에 따른 집사 외형 (§4-4). 순수 함수. 커스텀 외형 위에 덮어쓸 표시 목록을 돌려줌.
##   tired: 멘탈 낮음 (다크서클·부스스 머리·처진 입)
##   scruffy: 생활력 낮음 (수염 자국·늘어난 티)
##   blush: 연애운 이벤트 당일
##   suit: 엔딩 의상
extends RefCounted


static func looks(stats: Dictionary, cfg: Dictionary, love_event := false, suit := false) -> Array:
	var out := []
	if int(stats.get("mental", 100)) <= int(cfg.get("tiredMentalMax", 30)):
		out.append("tired")
	if int(stats.get("life", 100)) <= int(cfg.get("scruffyLifeMax", 20)):
		out.append("scruffy")
	if love_event:
		out.append("blush")
	if suit:
		out.append("suit")
	return out
