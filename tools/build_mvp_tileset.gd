extends SceneTree

const TEX_PATH := "res://assets/tilesets/mvp/mvp_tiles.png"
const OUT_PATH := "res://resources/mvp_tileset.tres"


func _init() -> void:
	var tex: Texture2D = load(TEX_PATH)
	if tex == null:
		push_error("Cannot load " + TEX_PATH)
		quit(1)
		return

	var ts := TileSet.new()
	ts.tile_size = Vector2i(16, 16)

	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(16, 16)
	ts.add_source(src, 0)

	for ay in range(4):
		for ax in range(8):
			src.create_tile(Vector2i(ax, ay))

	var err := ResourceSaver.save(ts, OUT_PATH)
	if err != OK:
		push_error("Failed saving mvp_tileset.tres: %s" % err)
		quit(1)
		return
	print("Saved MVP TileSet -> ", OUT_PATH)
	quit(0)
