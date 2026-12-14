## 낮 탐험 (§6): 골목·지붕을 돌며 아이템을 물어 옴. 제한 시간이 끝나거나 집 문으로 들어가면 귀가.
## 조작: 좌우 + 점프 (점프 길게 = 웅크리기, 개에게 안 들킴). 키보드: ←→/AD, 스페이스/↑, ↓/S.
extends Node2D

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CatArt := preload("res://scripts/art/cat_art.gd")
const ItemArt := preload("res://scripts/art/item_art.gd")
const Spawns := preload("res://scripts/core/spawns.gd")
const AlleyView := preload("res://scripts/explore/alley_view.gd")

const PICK_DIST := 16.0
const ITEM_SCALE := 2

var run: RefCounted
var map: Dictionary
var cat: CharacterBody2D
var time_left := 0.0
var finished := false

var _sprite: Sprite2D
var _items: Array = []  ## [{id, node: Sprite2D, hidden}]
var _dogs: Array = []  ## [{node, x0, x1, speed, dir}]
var _gravity := 900.0
var _jump_held := -1.0
var _crouch := false
var _dog_cool := 0.0
var _sniff_t := 0.0
var _hud: Dictionary = {}
var _toast_t := 0.0


func _ready() -> void:
	run = GameState.day_run
	if run == null:
		GameState.goto.call_deferred("home")
		return
	map = GameState.day_data["map"]
	_gravity = float(run.cfg("explore.gravity", 900))
	time_left = run.explore_time()
	_build_world()
	_build_cat()
	_spawn_items()
	_build_dogs()
	_build_hud()
	_update_hud()


# ---- 만들기 ----

func _build_world() -> void:
	var view: Node2D = AlleyView.new()
	view.map = map
	add_child(view)
	var w := float(map["size"][0])
	var h := float(map["size"][1])
	var gy := float(map["groundY"])
	_add_block(Rect2(-20, gy, w + 40, 60), false)
	_add_block(Rect2(-20, -200, 20, h + 260), false)
	_add_block(Rect2(w, -200, 20, h + 260), false)
	for p in map.get("platforms", []):
		_add_block(Rect2(p[0], p[1], p[2], 6), true)


func _add_block(r: Rect2, one_way: bool) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	shape.position = r.get_center()
	shape.one_way_collision = one_way
	body.add_child(shape)
	add_child(body)


func _build_cat() -> void:
	cat = CharacterBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(22, 18)
	shape.shape = rect
	shape.position = Vector2(0, -9)
	cat.add_child(shape)
	_sprite = Sprite2D.new()
	_sprite.texture = ImageTexture.create_from_image(CatArt.render(GameState.save["cat"], GameState.cat_options))
	_sprite.centered = true
	_sprite.offset = Vector2(0, -CatArt.H / 2.0 + 1)
	cat.add_child(_sprite)
	var cam := Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(map["size"][0])
	cam.limit_bottom = int(map["size"][1])
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	cam.offset = Vector2(0, 40)
	cat.add_child(cam)
	cat.position = Vector2(map["start"][0], map["start"][1])
	add_child(cat)
	cam.reset_smoothing.call_deferred()


func _spawn_items() -> void:
	var points: Array = map.get("spawns", [])
	for s in Spawns.roll(GameState.day_data["spawns"], points.size(), run.day, run.rng):
		var p: Array = points[s["spawn"]]
		_add_item(str(s["item"]), Vector2(p[0], float(p[1]) - 12), bool(s["hidden"]))


func _add_item(id: String, pos: Vector2, hidden: bool) -> void:
	var sp := Sprite2D.new()
	sp.texture = ImageTexture.create_from_image(ItemArt.render(id))
	sp.scale = Vector2(ITEM_SCALE, ITEM_SCALE)
	sp.position = pos
	sp.visible = not hidden
	add_child(sp)
	_items.append({"id": id, "node": sp, "hidden": hidden, "base_y": pos.y})


func _build_dogs() -> void:
	var gy := float(map["groundY"])
	var tex := ImageTexture.create_from_image(ItemArt.render_dog())
	for d in map.get("dogs", []):
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.scale = Vector2(2, 2)
		sp.offset = Vector2(0, -tex.get_height() / 2.0)
		sp.position = Vector2(d["x0"], gy)
		add_child(sp)
		_dogs.append({"node": sp, "x0": float(d["x0"]), "x1": float(d["x1"]), "speed": float(d["speed"]), "dir": 1.0})


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	layer.add_child(root)

	# 윗줄: 시간 막대 · 코인 · 입 슬롯 · 킁킁
	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 6
	top.offset_right = -6
	top.offset_top = 6
	root.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	top.add_child(row)
	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_theme_constant_override("separation", 1)
	row.add_child(tcol)
	var tl := UiKit.label("", 8, HORIZONTAL_ALIGNMENT_LEFT)
	tcol.add_child(tl)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = time_left
	bar.custom_minimum_size = Vector2(0, 6)
	bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.YELLOW, UiTheme.INK, 0, 0, 0, 0))
	tcol.add_child(bar)
	var coins := UiKit.label("", 8)
	row.add_child(coins)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 2)
	row.add_child(slots)
	var slot_icons: Array = []
	for i in run.mouth_slots():
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(22, 22)
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		box.add_child(icon)
		slots.add_child(box)
		slot_icons.append(icon)
	var sniff := UiKit.button("", 8)
	sniff.pressed.connect(sniff_now)
	row.add_child(sniff)

	var toast := UiKit.label("", 10)
	toast.theme_type_variation = "HeaderLabel"
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.offset_top = 52
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast.visible = false
	root.add_child(toast)

	var home := UiKit.primary_button(GameState.t("explore.home"), 12)
	home.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	home.grow_horizontal = Control.GROW_DIRECTION_BOTH
	home.grow_vertical = Control.GROW_DIRECTION_BEGIN
	home.offset_bottom = -92
	home.custom_minimum_size = Vector2(110, 28)
	home.visible = false
	home.pressed.connect(finish)
	root.add_child(home)

	var hint := UiKit.label(GameState.t("explore.hint"), 8)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_bottom = -8
	hint.add_theme_color_override("font_color", UiTheme.CARD)
	root.add_child(hint)

	# 터치 버튼 (멀티터치 되도록 TouchScreenButton)
	var vh := 640.0
	_touch_button(layer, "◀", Vector2(14, vh - 76), "move_left")
	_touch_button(layer, "▶", Vector2(80, vh - 76), "move_right")
	_touch_button(layer, GameState.t("explore.jump"), Vector2(360 - 74, vh - 76), "jump")
	_hud = {"time": tl, "bar": bar, "coins": coins, "slots": slot_icons, "sniff": sniff, "toast": toast, "home": home}


func _touch_button(layer: CanvasLayer, text: String, pos: Vector2, action: String) -> void:
	var size := 60
	var b := TouchScreenButton.new()
	b.texture_normal = _circle_tex(size, UiTheme.CARD)
	b.texture_pressed = _circle_tex(size, UiTheme.YELLOW)
	b.action = action
	b.position = pos
	var shape := CircleShape2D.new()
	shape.radius = size / 2.0
	b.shape = shape
	b.shape_centered = true
	var l := UiKit.label(text, 12 if text.length() <= 1 else 10)
	l.size = Vector2(size, size)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", UiTheme.INK)
	b.add_child(l)
	layer.add_child(b)


static func _circle_tex(size: int, fill: Color) -> ImageTexture:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size / 2.0 - 0.5, size / 2.0 - 0.5)
	var r := size / 2.0 - 1
	for y in size:
		for x in size:
			var d := Vector2(x, y).distance_to(c)
			if d <= r - 2:
				img.set_pixel(x, y, Color(fill, 0.85))
			elif d <= r:
				img.set_pixel(x, y, UiTheme.INK)
	return ImageTexture.create_from_image(img)


# ---- 진행 ----

func _physics_process(delta: float) -> void:
	if finished or cat == null:
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		toast(GameState.t("explore.timeup"))
		finish()
		return
	_move_cat(delta)
	_move_dogs(delta)
	_check_items()
	_check_dogs(delta)
	_tick_effects(delta)
	_update_hud()


func _move_cat(delta: float) -> void:
	var on_floor := cat.is_on_floor()
	if Input.is_action_just_pressed("jump"):
		_jump_held = 0.0
	if _jump_held >= 0.0:
		_jump_held += delta
		if _jump_held >= float(run.cfg("explore.crouchHoldSec", 0.35)) and on_floor:
			_crouch = true
	if Input.is_action_just_released("jump"):
		if not _crouch and on_floor and _jump_held >= 0.0:
			cat.velocity.y = -run.jump_velocity()
		_jump_held = -1.0
		_crouch = false
	var hiding := is_hiding()
	var dir := 0.0 if hiding else Input.get_axis("move_left", "move_right")
	cat.velocity.x = move_toward(cat.velocity.x, dir * run.move_speed(), 900 * delta) if absf(cat.velocity.x) > run.move_speed() else dir * run.move_speed()
	cat.velocity.y += _gravity * delta
	cat.move_and_slide()
	if dir != 0.0:
		_sprite.flip_h = dir > 0.0
	_sprite.scale = Vector2(1.0, 0.72) if hiding else Vector2.ONE
	_sprite.position.y = 4.0 if hiding else 0.0
	_sprite.modulate = Color(0.8, 0.8, 0.9) if hiding else Color.WHITE


## 웅크린 상태 (개 시야에서 은신).
func is_hiding() -> bool:
	return _crouch or (Input.is_action_pressed("crouch") and cat.is_on_floor())


func at_door() -> bool:
	var d: Array = map["door"]
	return Rect2(float(d[0]) - 6, float(d[1]), float(d[2]) + 12, float(d[3]) + 2).has_point(cat.position + Vector2(0, -4))


func _move_dogs(delta: float) -> void:
	for d in _dogs:
		var n: Sprite2D = d["node"]
		n.position.x += d["dir"] * d["speed"] * delta
		if n.position.x > d["x1"]:
			d["dir"] = -1.0
		elif n.position.x < d["x0"]:
			d["dir"] = 1.0
		n.flip_h = d["dir"] < 0.0


func _check_items() -> void:
	for it in _items.duplicate():
		var n: Sprite2D = it["node"]
		if not it["hidden"]:
			n.position.y = it["base_y"] + roundf(sin(Time.get_ticks_msec() / 300.0 + n.position.x) * 1.5)
		if cat.position.distance_to(n.position + Vector2(0, 10)) < PICK_DIST + 6:
			_try_pick(it)


func _try_pick(it: Dictionary) -> void:
	var id: String = it["id"]
	match run.pick(id):
		"coin":
			toast(GameState.t("explore.coin"))
		"carried":
			toast(GameState.t("explore.got_fmt") % _item_name(id))
		"full":
			if _toast_t <= 0.0:
				toast(GameState.t("explore.full"))
			return
		_:
			return
	it["node"].queue_free()
	_items.erase(it)


func _check_dogs(delta: float) -> void:
	_dog_cool -= delta
	if _dog_cool > 0.0:
		return
	for d in _dogs:
		var n: Sprite2D = d["node"]
		if absf(n.position.x - cat.position.x) < 26 and absf(n.position.y - cat.position.y) < 18:
			_dog_cool = float(run.cfg("explore.dogCooldownSec", 1.0))
			if is_hiding():
				return
			if not run.dog_detects():
				toast(GameState.t("explore.dog_missed"))
				return
			var dropped: String = run.drop_random()
			if dropped != "":
				toast(GameState.t("explore.dropped_fmt") % _item_name(dropped))
				_add_item(dropped, n.position + Vector2(-d["dir"] * 4, -14), false)
			var away := signf(cat.position.x - n.position.x)
			cat.velocity = Vector2((away if away != 0.0 else -1.0) * float(run.cfg("explore.dogKnockback", 140)), -160)
			return


func _tick_effects(delta: float) -> void:
	if _sniff_t > 0.0:
		_sniff_t -= delta
		if _sniff_t <= 0.0:
			for it in _items:
				if it["hidden"]:
					it["node"].visible = false
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_hud["toast"].visible = false


func _update_hud() -> void:
	if _hud.is_empty():
		return
	_hud["time"].text = GameState.t("explore.time_fmt") % ceili(time_left)
	_hud["bar"].value = time_left
	_hud["coins"].text = GameState.t("explore.coins_fmt") % run.coins_earned
	var icons: Array = _hud["slots"]
	for i in icons.size():
		var tr: TextureRect = icons[i]
		tr.texture = ImageTexture.create_from_image(ItemArt.render(run.carried[i])) if i < run.carried.size() else null
	_hud["sniff"].text = GameState.t("explore.sniff_fmt") % run.sniff_left
	_hud["sniff"].disabled = run.sniff_left <= 0
	_hud["home"].visible = at_door()


func toast(text: String) -> void:
	if _hud.is_empty():
		return
	_hud["toast"].text = text
	_hud["toast"].visible = true
	_toast_t = 1.4


func _item_name(id: String) -> String:
	return str(run.item_def(id).get("name", id))


# ---- 조작 (버튼·E2E) ----

## 냄새 맡기: 숨은 아이템을 잠깐 보여 줌 (하루 1회).
func sniff_now() -> void:
	if not run.use_sniff():
		return
	_sniff_t = float(run.cfg("explore.sniffShowSec", 5))
	for it in _items:
		if it["hidden"]:
			it["node"].visible = true
	toast(GameState.t("explore.sniffing"))


## 맵에 있는 아이템 목록 (E2E용).
func item_ids() -> Array:
	var out := []
	for it in _items:
		out.append(it["id"])
	return out


## 아이템 줍기를 바로 실행 (E2E용). 맵에 없어도 run 에 넣음.
func debug_pick(id: String) -> String:
	for it in _items:
		if it["id"] == id:
			var before := _items.size()
			_try_pick(it)
			return "carried" if _items.size() < before else "full"
	return run.pick(id)


## 귀가 → 저녁 배치.
func finish() -> void:
	if finished:
		return
	finished = true
	GameState.goto("evening")
