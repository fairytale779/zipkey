## 배경 원본(art/bg/src/*.webp, 941x1672)을 게임용 PNG(340x604)로 줄여서 art/bg/ 에 저장.
##   <godot> --headless --path . -s res://tools/import_art.gd
## 원본은 가짜 픽셀아트라서 Lanczos 로 줄임 (부록 A-2: 나중에 픽셀 툴로 정리할 것).
extends SceneTree

const W := 340
const H := 604


func _init() -> void:
	var src := ProjectSettings.globalize_path("res://art/bg/src")
	for f in DirAccess.get_files_at(src):
		if not f.ends_with(".webp"):
			continue
		var img := Image.load_from_file(src.path_join(f))
		if img == null:
			printerr("못 읽음: " + f)
			continue
		img.resize(W, H, Image.INTERPOLATE_LANCZOS)
		var out := "res://art/bg/%s.png" % f.get_basename()
		img.save_png(ProjectSettings.globalize_path(out))
		print("%s → %s" % [f, out])
	quit()
