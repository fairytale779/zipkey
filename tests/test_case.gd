## 테스트 스위트 베이스. 각 test_*.gd 는 이걸 extends 함.
extends RefCounted

var failures: Array[String] = []


func assert_true(cond: bool, msg: String = "expected true") -> void:
	if not cond:
		failures.append(msg)


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual != expected:
		failures.append("%s expected <%s> got <%s>" % [msg, str(expected), str(actual)])


func assert_almost(actual: float, expected: float, eps: float = 0.0001, msg: String = "") -> void:
	if absf(actual - expected) > eps:
		failures.append("%s expected ~%s got %s" % [msg, expected, actual])
