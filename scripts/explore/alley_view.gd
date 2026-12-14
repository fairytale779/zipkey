## 낮 탐험 맵 그림 (플레이스홀더): 하늘, 건물, 지붕 발판, 바닥, 집 문.
extends Node2D

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

var map: Dictionary = {}


func _draw() -> void:
	var w := float(map["size"][0])
	var h := float(map["size"][1])
	var gy := float(map["groundY"])
	var ink := UiTheme.INK
	# 하늘 (위로 갈수록 진하게)
	var bands := 8
	for i in bands:
		var t := float(i) / bands
		draw_rect(Rect2(0, h * t, w, h / bands + 1), Color("#8fd0ee").lerp(Color("#e3f5fb"), t))
	draw_circle(Vector2(w - 60, 120), 16, Color("#ffe066"))
	# 먼 건물 실루엣
	var far := Color("#cfe6f0")
	for b in [[0, 520], [70, 440], [150, 560], [230, 400], [300, 480]]:
		draw_rect(Rect2(b[0], b[1], 60, gy - b[1]), far)
	# 건물 (발판 아래로 벽)
	for b in map.get("buildings", []):
		var r := Rect2(b[0], b[1], b[2], gy - float(b[1]))
		draw_rect(r, Color(str(b[3])))
		draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), Color(str(b[3])).darkened(0.15))
		draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), Color(str(b[3])).darkened(0.15))
		var wy := r.position.y + 22
		while wy < gy - 30:
			var wx := r.position.x + 14
			while wx < r.end.x - 20:
				draw_rect(Rect2(wx, wy, 12, 14), Color(str(b[3])).darkened(0.12))
				draw_rect(Rect2(wx + 1, wy + 1, 10, 12), Color("#fdf3d8"))
				draw_rect(Rect2(wx + 6, wy + 1, 1, 12), Color(str(b[3])).darkened(0.12))
				wx += 34
			wy += 48
	# 발판 (지붕·난간)
	for p in map.get("platforms", []):
		var r := Rect2(p[0], p[1], p[2], 6)
		draw_rect(r.grow(1), ink)
		draw_rect(r, Color("#d0614c"))
		var x := r.position.x
		while x < r.end.x:
			draw_rect(Rect2(x, r.position.y + 3, 2, 1), Color("#a9443a"))
			x += 5
	# 바닥 (골목길)
	draw_rect(Rect2(0, gy, w, h - gy), Color("#8a8f99"))
	draw_rect(Rect2(0, gy, w, 2), ink)
	var sx := 6.0
	while sx < w:
		draw_rect(Rect2(sx, gy + 18, 14, 2), Color("#f2f2f2"))
		sx += 30
	# 우리 집 문
	var d: Array = map["door"]
	var door := Rect2(d[0], d[1], d[2], d[3])
	draw_rect(Rect2(door.position.x - 8, door.position.y - 20, door.size.x + 16, door.size.y + 20), Color("#f6e3c8"))
	draw_rect(door.grow(1), ink)
	draw_rect(door, Color("#8a5a3b"))
	draw_circle(door.position + Vector2(door.size.x - 7, door.size.y * 0.55), 2, Color("#ffd95e"))
	draw_rect(Rect2(door.position.x - 4, door.position.y - 14, door.size.x + 8, 10), Color("#ffcc4d"))
	draw_rect(Rect2(door.position.x - 4, door.position.y - 14, door.size.x + 8, 10), ink, false, 1.0)
