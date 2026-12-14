## 집사 꾸미기 값 정규화 (§5-4).
extends RefCounted

const Options := preload("res://scripts/core/options.gd")

const LAYERS: Array[String] = ["hair", "hairColor", "skin", "outfitColor"]


static func normalize(butler: Dictionary, options: Dictionary, jobs: Dictionary) -> Dictionary:
	var layers: Dictionary = options.get("layers", {})
	var out := {}
	out["name"] = str(butler.get("name", "")).strip_edges().left(int(options.get("nameMaxLength", 6)))
	out["job"] = butler.get("job") if jobs.has(butler.get("job")) else default_job(jobs)
	for layer in LAYERS:
		out[layer] = Options.pick(Options.layer_options(layers, layer), butler.get(layer))
	var acc: Dictionary = options.get("accessories", {})
	out["accessories"] = Options.filter_multi(acc.get("options", []), butler.get("accessories", []), int(options.get("maxAccessories", 2)))
	return out


## 이름이 비어 있으면 "집사".
static func display_name(butler: Dictionary, options: Dictionary) -> String:
	var n := str(butler.get("name", ""))
	return n if not n.is_empty() else str(options.get("defaultName", ""))


static func default_job(jobs: Dictionary) -> String:
	for id in jobs:
		if jobs[id].get("default", false):
			return id
	return jobs.keys()[0] if not jobs.is_empty() else ""
