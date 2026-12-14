## 일지 종이 배경: 크림색 + 옅은 가로 줄.
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const LINE_GAP := 16


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.PAPER)
	var y := LINE_GAP
	while y < size.y:
		draw_rect(Rect2(0, y, size.x, 1), UiTheme.PAPER_LINE)
		y += LINE_GAP
