class_name AssetRegistry
extends RefCounted

static var _loaded: bool = false
static var manifest_entries: Dictionary = {} # canonical_id -> Dictionary
static var missing_assets: Array[String] = []
static var _placeholder_tex: Texture2D = null


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	manifest_entries.clear()
	missing_assets.clear()
	var path := "res://assets/asset_manifest.csv"
	if not FileAccess.file_exists(path):
		push_warning("AssetRegistry: missing res://assets/asset_manifest.csv")
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var header := f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 2 or String(row[0]).strip_edges() == "":
			continue
		var entry := {}
		for i in range(mini(header.size(), row.size())):
			entry[String(header[i]).strip_edges()] = String(row[i]).strip_edges()
		var cid := String(entry.get("canonical_id", ""))
		if cid != "":
			manifest_entries[cid] = entry
	f.close()


static func has_asset(canonical_id: String) -> bool:
	ensure_loaded()
	if manifest_entries.has(canonical_id):
		var st := String(manifest_entries[canonical_id].get("status", ""))
		if st == "mapped" or st == "procedural_fallback":
			return true
	var mvp_path := "res://assets/tilesets/mvp/sprites/%s.png" % canonical_id
	if ResourceLoader.exists(mvp_path):
		return true
	return PixelSprites.has_builtin_sprite(canonical_id)


static func resolve_texture(canonical_id: String) -> Texture2D:
	ensure_loaded()
	if manifest_entries.has(canonical_id):
		var entry: Dictionary = manifest_entries[canonical_id]
		var src := String(entry.get("asset_source", ""))
		var atlas_str := String(entry.get("atlas_region", ""))
		if src.begins_with("res://") and ResourceLoader.exists(src):
			var tex: Texture2D = load(src)
			if tex != null:
				if atlas_str != "":
					var parts := atlas_str.split(",")
					if parts.size() == 4:
						var at := AtlasTexture.new()
						at.atlas = tex
						at.region = Rect2(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]))
						return at
				return tex
	if PixelSprites.has_builtin_sprite(canonical_id) or ResourceLoader.exists("res://assets/tilesets/mvp/sprites/%s.png" % canonical_id):
		return PixelSprites.get_sprite(canonical_id)

	if not missing_assets.has(canonical_id):
		missing_assets.append(canonical_id)
		push_warning("AssetRegistry: missing sprite mapping for '%s' (using explicit missing placeholder, never spider fallback)." % canonical_id)
	return get_missing_placeholder()


static func get_missing_placeholder() -> Texture2D:
	if _placeholder_tex != null:
		return _placeholder_tex
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.75, 0.12, 0.65, 1.0))
	for y in range(16):
		for x in range(16):
			if x == 0 or y == 0 or x == 15 or y == 15:
				img.set_pixel(x, y, Color(0.98, 0.86, 0.22, 1.0))
			elif ((x / 4) + (y / 4)) % 2 == 0:
				img.set_pixel(x, y, Color(0.22, 0.08, 0.26, 1.0))
	_placeholder_tex = ImageTexture.create_from_image(img)
	return _placeholder_tex


static func generate_missing_report() -> Array[String]:
	ensure_loaded()
	var report: Array[String] = []
	for cid in manifest_entries.keys():
		var st := String(manifest_entries[cid].get("status", ""))
		if st == "missing" or st == "needs_frames":
			report.append("%s (%s)" % [cid, st])
	for ma in missing_assets:
		if not report.has(ma):
			report.append(ma)
	return report
