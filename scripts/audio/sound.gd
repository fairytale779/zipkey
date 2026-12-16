## 소리 오토로드. 효과음 Sound.play("id"), 배경음악은 화면이 바뀌면 알아서 (data/audio.json scenes).
## 버튼 소리는 모든 버튼에 자동으로 붙음. 다른 소리를 내는 버튼은 Sound.mute_button(b).
extends Node

const JsonData := preload("res://scripts/core/json_data.gd")
const Settings := preload("res://scripts/core/settings.gd")
const DIR := "res://audio/"
const MUTE_META := "no_tap_sound"

var cfg: Dictionary = {}
var settings: Dictionary = {}
var current_music := ""
var current_ambience := ""
## 테스트용: 마지막으로 낸 효과음들, 설정 파일 경로 바꾸기.
var played: Array = []
var path_override := ""

var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _voices: Array = []
var _next_voice := 0
var _fade: Tween
var _cache := {}
var _web_cb: JavaScriptObject


## _ready 가 아니라 여기서 준비: 첫 화면(타이틀)은 오토로드의 _ready 보다 먼저 트리에 들어옴.
func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cfg = JsonData.as_dict(JsonData.load_data("audio"))
	_music = _player("Music")
	_ambience = _player("Music")
	for i in int(cfg.get("voices", 8)):
		_voices.append(_player("Sfx"))
	load_settings()
	get_tree().node_added.connect(_on_node_added)
	_mute_when_hidden()


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


# ---- 효과음 ----

func play(id: String) -> void:
	var def: Dictionary = cfg.get("sfx", {}).get(id, {})
	if def.is_empty():
		push_error("효과음 없음: %s" % id)
		return
	played.append(id)
	if played.size() > 50:
		played.pop_front()
	if Settings.gain(levels(), settings["sfx"]) <= 0.0:
		return
	var files: Array = def["files"]
	var p: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	p.stream = _stream("sfx/" + str(files[randi() % files.size()]), false)
	p.volume_db = float(def.get("db", 0))
	var vary := float(def.get("vary", 0))
	p.pitch_scale = 1.0 + randf_range(-vary, vary)
	p.play()


## 밤 케어 행동 소리.
func play_action(id: String) -> void:
	play(str(cfg.get("actions", {}).get(id, "page")))


## 이 버튼은 기본 버튼 소리를 안 냄.
func mute_button(b: BaseButton) -> void:
	b.set_meta(MUTE_META, true)


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		n.pressed.connect(_on_button.bind(n))
	elif n.get_parent() == get_tree().root and n.scene_file_path.begins_with("res://scenes/"):
		enter_scene(n.scene_file_path.get_file().get_basename())


func _on_button(b: BaseButton) -> void:
	if not b.has_meta(MUTE_META):
		play("confirm" if b.theme_type_variation == &"PrimaryButton" else "tap")


# ---- 배경음악 ----

## 화면에 맞는 음악·빗소리로 바꿈. 적혀 있지 않은 화면(설정 등)은 나오던 음악 그대로.
func enter_scene(scene: String) -> void:
	var run: RefCounted = GameState.day_run
	var scenes: Dictionary = cfg.get("scenes", {})
	var key := scene
	if run != null and scenes.has("%s@%s" % [scene, run.daytime()]):
		key = "%s@%s" % [scene, run.daytime()]
	if scenes.has(key):
		music(str(scenes[key]))
	var amb: Dictionary = cfg.get("ambience", {}).get(run.weather() if run != null else "", {})
	ambience(str(amb.get("track", "")) if amb.get("scenes", {}).has(scene) else "", float(amb.get("scenes", {}).get(scene, 0)))


func music(id: String) -> void:
	if id == current_music:
		return
	current_music = id
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	var sec := float(cfg.get("fadeSec", 0.5))
	if _music.playing:
		_fade.tween_property(_music, "volume_db", -40.0, sec)
	_fade.tween_callback(_start_music)


func _start_music() -> void:
	_music.stop()
	var def: Dictionary = cfg.get("music", {}).get(current_music, {})
	if def.is_empty():
		return
	_music.stream = _stream("bgm/" + str(def["file"]), true)
	_music.volume_db = float(def.get("db", 0))
	_music.play()


func ambience(id: String, db := 0.0) -> void:
	_ambience.volume_db = db
	if id == current_ambience:
		return
	current_ambience = id
	_ambience.stop()
	var def: Dictionary = cfg.get("music", {}).get(id, {})
	if not def.is_empty():
		_ambience.stream = _stream("bgm/" + str(def["file"]), true)
		_ambience.play()


func _stream(file: String, loop: bool) -> AudioStream:
	if not _cache.has(file):
		var st: AudioStream = load(DIR + file)
		if loop and st is AudioStreamWAV:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = int(round(st.get_length() * st.mix_rate))
		elif loop and "loop" in st:
			st.loop = true  # 나중에 ogg·mp3 로 바꿔도 반복되게
		_cache[file] = st
	return _cache[file]


# ---- 설정 ----

func levels() -> Array:
	return cfg.get("levels", [])


func settings_path() -> String:
	return path_override if path_override != "" else str(cfg.get("settingsPath", "user://settings.json"))


func load_settings() -> void:
	var p := settings_path()
	var text := FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else "{}"
	settings = Settings.from_text(text, levels(), str(cfg.get("defaultLevel", "")))
	_apply()


## key: "music" | "sfx", level: levels 의 id. 바로 적용하고 저장.
func set_level(key: String, level: String) -> Error:
	settings[key] = level
	_apply()
	var f := FileAccess.open(settings_path(), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(settings, "  "))
	return OK


func _apply() -> void:
	for pair in [["music", "Music"], ["sfx", "Sfx"]]:
		var i := AudioServer.get_bus_index(pair[1])
		var g := Settings.gain(levels(), settings[pair[0]])
		AudioServer.set_bus_mute(i, g <= 0.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(g, 0.001)))


## 웹: 다른 탭으로 가거나 폰 화면을 끄면 조용히. (앱은 엔진이 알아서 멈춤)
func _mute_when_hidden() -> void:
	if not OS.has_feature("web"):
		return
	_web_cb = JavaScriptBridge.create_callback(func(_a: Array) -> void:
		AudioServer.set_bus_mute(0, bool(JavaScriptBridge.eval("document.hidden", true))))
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _web_cb)
