## 웹(특히 모바일)에서 LineEdit 위에 진짜 HTML <input>을 겹쳐 띄움.
## Godot 웹은 엔진 쪽 입력칸을 눌러도 폰 키보드가 잘 안 뜨고, 한글 조합도 불안정함.
## 브라우저 입력칸을 직접 누르게 하면 키보드·한글 입력이 브라우저 기본 동작으로 됨.
## 사용: LineEdit 에 자식으로 붙이기. 웹이 아니면 아무 일도 안 함.
extends Node

static var _next_id := 0

var _edit: LineEdit
var _id := ""
var _dom_value := ""
var _last_rect := Rect2()
var _shown := false


func _ready() -> void:
	_edit = get_parent() as LineEdit
	if _edit == null or not OS.has_feature("web"):
		set_process(false)
		return
	_next_id += 1
	_id = "zk-input-%d" % _next_id
	_edit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edit.focus_mode = Control.FOCUS_NONE
	_dom_value = _edit.text
	JavaScriptBridge.eval("""
(function(){
  var el = document.createElement('input');
  el.id = %s; el.type = 'text'; el.autocomplete = 'off'; el.spellcheck = false;
  el.maxLength = %d; el.placeholder = %s; el.value = %s;
  var s = el.style;
  s.position = 'fixed'; s.zIndex = 10; s.boxSizing = 'border-box'; s.margin = '0';
  s.border = '2px solid #2d2a3e'; s.borderRadius = '4px'; s.background = '#ffffff';
  s.color = '#2d2a3e'; s.padding = '0 6px'; s.outline = 'none'; s.display = 'none';
  s.fontFamily = 'system-ui, sans-serif';
  el.addEventListener('keydown', function(e){ if (e.key === 'Enter') el.blur(); });
  document.body.appendChild(el);
})();
""" % [JSON.stringify(_id), _edit.max_length if _edit.max_length > 0 else 64,
		JSON.stringify(_edit.placeholder_text), JSON.stringify(_edit.text)])
	tree_exiting.connect(_remove)


func _process(_delta: float) -> void:
	var visible := _edit.is_visible_in_tree()
	if visible:
		var xf := _edit.get_viewport().get_screen_transform() * _edit.get_global_transform_with_canvas()
		var rect := Rect2(xf * Vector2.ZERO, xf.basis_xform(_edit.size))
		if rect != _last_rect or not _shown:
			_last_rect = rect
			_place(rect)
	elif _shown:
		_shown = false
		JavaScriptBridge.eval("var e=document.getElementById(%s); if(e){e.style.display='none'; e.blur();}" % JSON.stringify(_id))
	var v: Variant = JavaScriptBridge.eval("(function(){var e=document.getElementById(%s);return e?e.value:'';})()" % JSON.stringify(_id))
	if v is String and v != _dom_value:
		_dom_value = v
		if _edit.text != v:
			_edit.text = v
			_edit.text_changed.emit(v)
	elif _edit.text != _dom_value:
		# Godot 쪽에서 바뀐 값(프리셋 등)을 입력칸에 반영
		_dom_value = _edit.text
		JavaScriptBridge.eval("var e=document.getElementById(%s); if(e){e.value=%s;}" % [JSON.stringify(_id), JSON.stringify(_dom_value)])


## rect: 창(캔버스 픽셀) 좌표 → CSS 좌표로 바꿔서 배치.
func _place(rect: Rect2) -> void:
	_shown = true
	JavaScriptBridge.eval("""
(function(){
  var e = document.getElementById(%s); var c = document.getElementById('canvas');
  if (!e || !c) return;
  var r = c.getBoundingClientRect(); var k = r.width / c.width;
  var s = e.style; s.display = 'block';
  s.left = (r.left + %f * k) + 'px'; s.top = (r.top + %f * k) + 'px';
  // 글자가 16px 보다 작으면 아이폰이 화면을 확대해 버림 → 크게 만든 뒤 통째로 줄임
  var w = %f * k, h = %f * k, font = h * 0.55, z = Math.min(1, font / 16);
  s.width = (w / z) + 'px'; s.height = (h / z) + 'px';
  s.fontSize = (font / z) + 'px'; s.lineHeight = 'normal';
  s.transformOrigin = '0 0'; s.transform = 'scale(' + z + ')';
})();
""" % [JSON.stringify(_id), rect.position.x, rect.position.y, rect.size.x, rect.size.y])


func _remove() -> void:
	JavaScriptBridge.eval("var e=document.getElementById(%s); if(e){e.remove();}" % JSON.stringify(_id))
