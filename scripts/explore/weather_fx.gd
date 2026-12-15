## 장소 그림 위 날씨 효과 (날씨 그림이 없는 장소는 색까지 덧그림). weather: rain | snow | heat | 그 밖은 없음.
extends Control

var weather := "":
	set(v):
		weather = v
		visible = v in ["rain", "snow", "heat"]
		queue_redraw()

## 그림에 이미 날씨가 그려져 있으면 true: 색 덧칠·쌓인 눈 없이 빗줄기·눈송이·아지랑이만.
var light := false

var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true  # 햇빛·빗줄기가 그림 밖으로 안 번지게


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	match weather:
		"rain":
			if not light:
				draw_rect(Rect2(0, 0, w, h), Color(0.35, 0.45, 0.6, 0.22))
			for i in 60:
				var x := fposmod(i * 53.7 + _t * 60.0, w + 40) - 20
				var y := fposmod(i * 97.3 + _t * 420.0, h + 30) - 30
				draw_line(Vector2(x, y), Vector2(x - 4, y + 14), Color(0.85, 0.92, 1.0, 0.55), 1.0)
		"snow":
			if not light:
				draw_rect(Rect2(0, 0, w, h), Color(0.86, 0.92, 1.0, 0.32))
			# 바닥 눈 쌓임 (울퉁불퉁)
			var pts := PackedVector2Array([Vector2(0, h)])
			for x in range(0, int(w) + 10, 10):
				pts.append(Vector2(x, h - 64 + sin(x * 0.07) * 5.0 + cos(x * 0.19) * 3.0))
			pts.append(Vector2(w, h))
			if not light:
				draw_colored_polygon(pts, Color(0.97, 0.98, 1.0, 0.82))
			for i in 55:
				var x := fposmod(i * 61.3 + sin(_t + i) * 10.0, w)
				var y := fposmod(i * 83.1 + _t * (30.0 + i % 4 * 8.0), h)
				var r := 1.5 + (i % 3) * 0.7
				draw_circle(Vector2(x, y), r, Color(1, 1, 1, 0.85))
		"heat":
			if not light:
				draw_rect(Rect2(0, 0, w, h), Color(1.0, 0.78, 0.35, 0.24))
			# 해 눈부심
			for i in 5:
				draw_circle(Vector2(w - 20, 18), 90.0 - i * 16.0, Color(1.0, 0.95, 0.7, 0.1))
			for row in 5:
				var y := h - 30 - row * 22
				var pts := PackedVector2Array()
				for x in range(0, int(w) + 8, 8):
					pts.append(Vector2(x, y + sin(x * 0.08 + _t * 3.0 + row) * 2.0))
				draw_polyline(pts, Color(1, 1, 1, 0.18), 1.5)
