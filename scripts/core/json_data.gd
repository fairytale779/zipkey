## res://data/ 의 JSON을 읽는 순수 유틸. 씬·오토로드 의존 없음.
extends RefCounted

const DATA_DIR := "res://data/"


## "config" → res://data/config.json. "dialogues/reactions" 같은 하위 경로도 가능.
static func load_data(name: String) -> Variant:
	return load_file(DATA_DIR + name + ".json")


static func load_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("JSON 파일 없음: %s" % path)
		return null
	return parse(FileAccess.get_file_as_string(path), path)


## 실패하면 null. Godot JSON은 숫자를 전부 float로 주므로 정수값(25.0)은 int(25)로 바꿔 줌.
static func parse(text: String, source: String = "<string>") -> Variant:
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		push_error("JSON 파싱 실패 %s:%d %s" % [source, json.get_error_line(), json.get_error_message()])
		return null
	return intify(json.data)


static func intify(value: Variant) -> Variant:
	if value is float:
		var f: float = value
		if f == floorf(f) and absf(f) < 1e15:
			return int(f)
		return f
	if value is Dictionary:
		var d: Dictionary = value
		for k in d.keys():
			d[k] = intify(d[k])
		return d
	if value is Array:
		var a: Array = value
		for i in a.size():
			a[i] = intify(a[i])
		return a
	return value


static func as_dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}
