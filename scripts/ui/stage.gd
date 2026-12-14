## 캐릭터를 세워 두는 작은 방: 하늘색 벽 + 나무 바닥 + 잉크 테두리.
## 자식(스프라이트 줄)은 바닥에 발이 닿도록 아래 정렬해서 넣는다.
extends MarginContainer

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

## 바닥 높이(px).
var floor_h := 20


func _ready() -> void:
	for side in ["left", "right", "top"]:
		add_theme_constant_override("margin_" + side, 4)
	add_theme_constant_override("margin_bottom", floor_h / 2)
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var floor_y := h - floor_h
	draw_rect(Rect2(0, 0, w, floor_y), UiTheme.WALL)
	# 벽 세로 줄무늬(벽지)
	var x := 8.0
	while x < w:
		draw_rect(Rect2(x, 0, 1, floor_y), UiTheme.WALL_LINE)
		x += 16.0
	draw_rect(Rect2(0, floor_y, w, floor_h), UiTheme.FLOOR)
	draw_rect(Rect2(0, floor_y, w, 1), UiTheme.INK)
	draw_rect(Rect2(0, floor_y + floor_h / 2, w, 1), UiTheme.FLOOR_LINE)
	# 테두리 (아래 2px)
	draw_rect(Rect2(0, 0, w, 1), UiTheme.INK)
	draw_rect(Rect2(0, 0, 1, h), UiTheme.INK)
	draw_rect(Rect2(w - 1, 0, 1, h), UiTheme.INK)
	draw_rect(Rect2(0, h - 2, w, 2), UiTheme.INK)
