## E2E 시작 씬. 드라이버를 루트에 붙여서 화면 전환 후에도 살아 있게 함.
extends Node

const Driver := preload("res://tests/e2e/home_driver.gd")


func _ready() -> void:
	get_tree().root.add_child.call_deferred(Driver.new())
