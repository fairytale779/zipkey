extends "res://tests/test_case.gd"

const Decor := preload("res://scripts/core/decor.gd")
const JsonData := preload("res://scripts/core/json_data.gd")


func _decor() -> Dictionary:
	return JsonData.as_dict(JsonData.load_data("decor"))


func test_defaults_placed() -> void:
	var d := _decor()
	var p := Decor.placed({}, d)
	assert_eq(p.size(), d["slots"].size(), "칸마다 기본값")
	assert_eq(p["theme"], "room_basic", "기본 방")
	assert_eq(p["bed"], "bed_check", "기본 침대")
	assert_eq(p["furniture"], "furn_none", "기본 가구 없음")
	assert_eq(p["window"], "curtain_yellow", "기본 커튼")


func test_buy_and_place() -> void:
	var d := _decor()
	var s := {"coins": 20}
	assert_true(not Decor.place(s, d, "room_tulip"), "안 산 건 못 놓음")
	assert_true(not Decor.buy(s, d, "tower"), "코인 모자람")
	assert_true(Decor.buy(s, d, "room_tulip"), "민트 벽지 구매")
	assert_eq(int(s["coins"]), 5, "가격만큼 줄어듦")
	assert_eq(Decor.placed(s, d)["theme"], "room_tulip", "사면 바로 놓음")
	assert_true(not Decor.buy(s, d, "room_tulip"), "두 번 못 삼")
	assert_true(Decor.place(s, d, "room_basic"), "기본으로 되돌림")
	assert_true(Decor.place(s, d, "room_tulip"), "산 건 다시 놓음")
	assert_eq(Decor.resolved(s, d)["theme"]["rooms"]["day"], "room_tulip", "그림용 정의")


func test_data_integrity() -> void:
	var d := _decor()
	var slots := {}
	for sl in d["slots"]:
		slots[sl["id"]] = 0
	for it in d["items"]:
		assert_true(slots.has(it["slot"]), "없는 칸: %s" % it["id"])
		if it.get("default", false):
			slots[it["slot"]] += 1
	for k in slots:
		assert_eq(slots[k], 1, "칸마다 기본값 하나: %s" % k)


func test_art_files_exist() -> void:
	for it in _decor()["items"]:
		if it.has("art"):
			assert_true(ResourceLoader.exists("res://art/decor/%s.png" % it["art"]), "그림 없음: %s" % it["art"])
		for m in it.get("rooms", {}):
			assert_true(ResourceLoader.exists("res://art/room/%s.png" % it["rooms"][m]), "방 그림 없음: %s" % it["id"])


## 방에 놓을 수 있는 가구는 다 눌렀을 때 반응이 있어야 함.
func test_every_furniture_reacts() -> void:
	var data: Dictionary = preload("res://scripts/core/day_data.gd").load_all()
	var f: Dictionary = data["home"]["furniture"]
	for it in data["decor"]["items"]:
		if not it.has("art"):
			continue
		var def: Dictionary = f.get(it["id"], f.get(it["slot"], {}))
		assert_true(not def.get("talks", []).is_empty(), "반응 없음: %s" % it["id"])
