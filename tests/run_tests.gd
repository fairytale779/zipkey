## 의존성 없는 미니 테스트 러너.
## 실행: godot --headless --path . -s res://tests/run_tests.gd
## tests/ 의 test_*.gd 파일에서 test_ 로 시작하는 메서드를 전부 실행함.
extends SceneTree

const TestCase := preload("res://tests/test_case.gd")


func _initialize() -> void:
	var passed := 0
	var failed := 0
	var dir := DirAccess.open("res://tests")
	var files: Array[String] = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			files.append(f)
	files.sort()

	for f in files:
		var script: GDScript = load("res://tests/" + f)
		var suite: TestCase = script.new()
		for m in suite.get_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			suite.failures.clear()
			suite.call(name)
			if suite.failures.is_empty():
				passed += 1
				print("  PASS  %s::%s" % [f, name])
			else:
				failed += 1
				print("  FAIL  %s::%s" % [f, name])
				for msg in suite.failures:
					print("        - " + msg)

	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
