extends Control

const CatArt := preload("res://scripts/art/cat_art.gd")
const SettingsScreen := preload("res://scripts/ui/settings.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")

@onready var _title_label: Label = %TitleLabel
@onready var _cat_sprite: TextureRect = %CatSprite
@onready var _continue_button: Button = %ContinueButton
@onready var _start_button: Button = %StartButton
@onready var _settings_button: Button = %SettingsButton
@onready var _notice_label: Label = %NoticeLabel
@onready var _version_label: Label = %VersionLabel

var _has_save := false
var _confirm_new := false


func _ready() -> void:
	theme = UiTheme.get_theme()
	for c in [_title_label, _continue_button, _start_button, _settings_button, _notice_label, _version_label]:
		UiTheme.apply_text(c, c.get_theme_font_size("font_size"))
	_title_label.text = GameState.t("game_title")
	_version_label.text = "v%s" % GameState.get_config("gameVersion", "?")
	_notice_label.text = ""

	var loaded := false
	_has_save = GameState.has_save()
	if _has_save:
		loaded = GameState.load_game()
		if not loaded:
			_notice_label.text = GameState.t("title.save_corrupt")

	if loaded and GameState.chapter_done():
		var fresh: Array = GameState.Profile.unplayed(GameState.jobs, GameState.profile)
		if not fresh.is_empty():
			_notice_label.text = GameState.t("title.job_ready_fmt") % GameState.jobs[fresh[0]]["name"]

	_continue_button.text = GameState.t("title.continue")
	_continue_button.visible = loaded
	# 이어하기가 없으면 시작 버튼이 주요(노랑) 버튼.
	_start_button.theme_type_variation = &"" if loaded else &"PrimaryButton"
	_start_button.text = GameState.t("title.new_game") if _has_save else GameState.t("title.start")
	_continue_button.pressed.connect(continue_game)
	_start_button.pressed.connect(start_new)
	_settings_button.text = GameState.t("title.settings")
	_settings_button.pressed.connect(open_settings)

	# 저장된 고양이가 있으면 그 고양이를, 없으면 첫 프리셋을 보여줌.
	var cat: Dictionary = GameState.save.get("cat", {}) if loaded else _first_preset()
	if not cat.is_empty():
		_cat_sprite.texture = ImageTexture.create_from_image(CatArt.render(cat, GameState.cat_options))


func continue_visible() -> bool:
	return _continue_button.visible


func open_settings() -> void:
	SettingsScreen.back_to = "title"
	GameState.goto("settings")


func continue_game() -> void:
	GameState.goto("home")


## 기존 기록이 있으면 한 번 더 눌러야 진행.
func start_new() -> void:
	if _has_save and not _confirm_new:
		_confirm_new = true
		_notice_label.text = GameState.t("title.new_game_confirm_done" if GameState.chapter_done() else "title.new_game_confirm")
		return
	# 이야기를 끝냈으면 같은 고양이로 새 집사를 만나는 걸 기본으로
	GameState.draft_cat = GameState.save.get("cat", {}).duplicate(true) if GameState.chapter_done() else {}
	GameState.draft_butler = {}
	GameState.goto("cat_creator")


func _first_preset() -> Dictionary:
	var presets: Array = GameState.cat_options.get("presets", [])
	return presets[0].get("cat", {}) if not presets.is_empty() else {}
