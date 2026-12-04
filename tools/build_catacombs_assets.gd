extends SceneTree

const TILE_SIZE := Vector2i(16, 16)
const MAIN_TEX_PATH := "res://assets/tilesets/catacombs/mainlevbuild.png"
const DECO_TEX_PATH := "res://assets/tilesets/catacombs/decorative.png"
const TILESET_OUT_PATH := "res://resources/catacombs_tileset.tres"
const TEST_JSON_PATH := "res://data/test_catacombs_map.json"
const TEST_SCENE_OUT_PATH := "res://scenes/test_catacombs_scene.tscn"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://resources")
	DirAccess.make_dir_recursive_absolute("res://scenes")

	var tileset := _build_tileset()
	var err := ResourceSaver.save(tileset, TILESET_OUT_PATH)
	if err != OK:
		push_error("Failed to save tileset: %s" % err)
		quit(1)
		return
	print("Saved TileSet -> ", TILESET_OUT_PATH)

	# Reload from disk so PackedScene references external .tres cleanly
	var saved_tileset: TileSet = load(TILESET_OUT_PATH)
	var ok := _build_test_scene(saved_tileset)
	if not ok:
		quit(1)
		return
	print("Saved Test Scene -> ", TEST_SCENE_OUT_PATH)
	quit(0)


func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = TILE_SIZE

	# Physics Layer 0 for wall/prop collision
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 1)

	# Occlusion Layer 0 for wall light blocking
	ts.add_occlusion_layer()
	ts.set_occlusion_layer_light_mask(0, 1)

	# Custom Data Layers for traditional roguelike grid logic & FOV
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "blocks_movement")
	ts.set_custom_data_layer_type(0, TYPE_BOOL)

	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(1, "blocks_sight")
	ts.set_custom_data_layer_type(1, TYPE_BOOL)

	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(2, "tile_kind")
	ts.set_custom_data_layer_type(2, TYPE_STRING)

	# Terrain Set 0 for brush painting in editor
	ts.add_terrain_set()
	ts.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_CORNERS_AND_SIDES)
	ts.add_terrain(0)
	ts.set_terrain_name(0, 0, "Slate Floor")
	ts.set_terrain_color(0, 0, Color(0.24, 0.36, 0.42))
	ts.add_terrain(0)
	ts.set_terrain_name(0, 1, "Purple Floor")
	ts.set_terrain_color(0, 1, Color(0.38, 0.27, 0.38))
	ts.add_terrain(0)
	ts.set_terrain_name(0, 2, "Crypt Wall")
	ts.set_terrain_color(0, 2, Color(0.45, 0.34, 0.25))

	var full_poly := PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)
	])
	var occ_poly := OccluderPolygon2D.new()
	occ_poly.polygon = full_poly

	# Source 0: mainlevbuild.png (1024x640 -> 64x40 tiles)
	var main_tex: Texture2D = load(MAIN_TEX_PATH)
	var main_img: Image = main_tex.get_image()
	var src_main := TileSetAtlasSource.new()
	src_main.texture = main_tex
	src_main.texture_region_size = TILE_SIZE
	ts.add_source(src_main, 0)

	var main_created := 0
	for ay in range(40):
		for ax in range(64):
			var coords := Vector2i(ax, ay)
			if not _has_visible_pixels(main_img, ax, ay):
				continue
			src_main.create_tile(coords)
			main_created += 1
			var td := src_main.get_tile_data(coords, 0)
			var info := _classify_main_tile(ax, ay)
			td.set_custom_data("blocks_movement", info.blocks_movement)
			td.set_custom_data("blocks_sight", info.blocks_sight)
			td.set_custom_data("tile_kind", info.kind)
			if info.blocks_movement:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, full_poly)
			if info.blocks_sight:
				td.add_occluder_polygon(0)
				td.set_occluder_polygon(0, 0, occ_poly)
			if info.terrain >= 0:
				td.terrain_set = 0
				td.terrain = info.terrain

	# Source 1: decorative.png (256x256 -> 16x16 tiles)
	var deco_tex: Texture2D = load(DECO_TEX_PATH)
	var deco_img: Image = deco_tex.get_image()
	var src_deco := TileSetAtlasSource.new()
	src_deco.texture = deco_tex
	src_deco.texture_region_size = TILE_SIZE
	ts.add_source(src_deco, 1)

	var deco_created := 0
	for ay in range(16):
		for ax in range(16):
			var coords := Vector2i(ax, ay)
			if not _has_visible_pixels(deco_img, ax, ay):
				continue
			src_deco.create_tile(coords)
			deco_created += 1
			var td := src_deco.get_tile_data(coords, 0)
			var info := _classify_deco_tile(ax, ay)
			td.set_custom_data("blocks_movement", info.blocks_movement)
			td.set_custom_data("blocks_sight", info.blocks_sight)
			td.set_custom_data("tile_kind", info.kind)
			if info.blocks_movement:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, full_poly)

	print("Registered main tiles: %d, deco tiles: %d" % [main_created, deco_created])
	return ts


func _has_visible_pixels(img: Image, ax: int, ay: int) -> bool:
	var x0 := ax * 16
	var y0 := ay * 16
	for y in range(y0, y0 + 16):
		for x in range(x0, x0 + 16):
			if img.get_pixel(x, y).a > 0.01:
				return true
	return false


func _classify_main_tile(ax: int, ay: int) -> Dictionary:
	# Floors & floor grime patches on the right side (ax >= 46, ay >= 13)
	if ax >= 46 and ay >= 13:
		var terrain := -1
		if ax in [52, 53] and ay in [13, 14, 15, 20, 21]:
			terrain = 0
		elif ax in [46, 47, 48, 49] and ay in [26, 27, 28, 29]:
			terrain = 1
		return {"blocks_movement": false, "blocks_sight": false, "kind": "floor", "terrain": terrain}

	# Grates (ax 30..35, ay 12..22)
	if ax >= 30 and ax <= 35 and ay >= 12 and ay <= 22:
		return {"blocks_movement": false, "blocks_sight": false, "kind": "grate", "terrain": -1}

	# Rubble floor tiles (ax 18..27, ay 21..28)
	if ax >= 18 and ax <= 27 and ay >= 21 and ay <= 28:
		return {"blocks_movement": false, "blocks_sight": false, "kind": "floor", "terrain": -1}

	# Staircases (top right)
	if ax >= 46 and ax <= 58 and ay <= 6:
		var is_step := (ay >= 3 and ay <= 5 and ((ax >= 46 and ax <= 48) or (ax >= 50 and ax <= 52) or (ax >= 55 and ax <= 58)))
		if is_step:
			return {"blocks_movement": false, "blocks_sight": false, "kind": "stairs_down", "terrain": -1}
		return {"blocks_movement": true, "blocks_sight": true, "kind": "wall", "terrain": 2}

	# Floor shadow strips along base of walls (ay == 11, ax <= 29)
	if ay == 11 and ax <= 29:
		return {"blocks_movement": false, "blocks_sight": false, "kind": "floor", "terrain": -1}

	# Archway passages (including overhead lintel tiles so units walk under arches!)
	if (ax >= 20 and ax <= 22 and ay >= 1 and ay <= 6) or (ax >= 26 and ax <= 28 and ay >= 1 and ay <= 3):
		return {"blocks_movement": false, "blocks_sight": false, "kind": "arch", "terrain": -1}

	# Everything else in mainlevbuild is solid wall / pillar / rim
	return {"blocks_movement": true, "blocks_sight": true, "kind": "wall", "terrain": 2}


func _classify_deco_tile(ax: int, ay: int) -> Dictionary:
	# Coffins & sarcophagi (ax 0..6, ay 4..15)
	if ax <= 6 and ay >= 4:
		return {"blocks_movement": true, "blocks_sight": false, "kind": "prop"}
	# Crates (ax 8..13, ay 4..6)
	if ax >= 8 and ax <= 13 and ay >= 4 and ay <= 6:
		return {"blocks_movement": true, "blocks_sight": false, "kind": "prop"}
	# Wooden posts (ax 0..4, ay 1..3) -> base (ay 3) blocks movement
	if ax <= 4 and ay >= 1 and ay <= 3:
		return {"blocks_movement": (ay == 3), "blocks_sight": false, "kind": "prop"}
	# Sconces, chains, candles, pots -> non-blocking decor
	return {"blocks_movement": false, "blocks_sight": false, "kind": "prop"}


func _build_test_scene(tileset: TileSet) -> bool:
	var f := FileAccess.open(TEST_JSON_PATH, FileAccess.READ)
	if f == null:
		push_error("Cannot open " + TEST_JSON_PATH)
		return false
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()

	var root := Node2D.new()
	root.name = "TestCatacombsScene"

	var floor_layer := TileMapLayer.new()
	floor_layer.name = "FloorLayer"
	floor_layer.tile_set = tileset
	floor_layer.z_index = 0
	root.add_child(floor_layer)
	floor_layer.owner = root

	var decal_layer := TileMapLayer.new()
	decal_layer.name = "DecalLayer"
	decal_layer.tile_set = tileset
	decal_layer.z_index = 1
	root.add_child(decal_layer)
	decal_layer.owner = root

	var wall_layer := TileMapLayer.new()
	wall_layer.name = "WallLayer"
	wall_layer.tile_set = tileset
	wall_layer.z_index = 2
	root.add_child(wall_layer)
	wall_layer.owner = root

	var decor_layer := TileMapLayer.new()
	decor_layer.name = "DecorLayer"
	decor_layer.tile_set = tileset
	decor_layer.z_index = 3
	root.add_child(decor_layer)
	decor_layer.owner = root

	_populate_layer(floor_layer, data["floor"])
	_populate_layer(decal_layer, data["decal"])
	_populate_layer(wall_layer, data["wall"])
	_populate_layer(decor_layer, data["decor"])

	var props := Node2D.new()
	props.name = "AnimatedProps"
	props.z_index = 4
	root.add_child(props)
	props.owner = root

	var torch_frames: SpriteFrames = load("res://resources/anim_torch.tres")
	var candle_frames: SpriteFrames = load("res://resources/anim_candle_a.tres")

	var idx := 0
	for pos_arr in data["torches"]:
		var spr := AnimatedSprite2D.new()
		spr.name = "Torch_%d" % idx
		spr.sprite_frames = torch_frames
		spr.animation = &"default"
		spr.autoplay = "default"
		spr.centered = false
		spr.position = Vector2(float(pos_arr[0]), float(pos_arr[1]))
		props.add_child(spr)
		spr.owner = root
		idx += 1

	idx = 0
	for pos_arr in data["candles"]:
		var spr := AnimatedSprite2D.new()
		spr.name = "Candle_%d" % idx
		spr.sprite_frames = candle_frames
		spr.animation = &"default"
		spr.autoplay = "default"
		spr.centered = false
		spr.position = Vector2(float(pos_arr[0]), float(pos_arr[1]))
		props.add_child(spr)
		spr.owner = root
		idx += 1

	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.position = Vector2(320, 240)
	cam.enabled = true
	root.add_child(cam)
	cam.owner = root

	var packed := PackedScene.new()
	var pack_err := packed.pack(root)
	if pack_err != OK:
		push_error("Failed to pack test scene: %s" % pack_err)
		return false
	var save_err := ResourceSaver.save(packed, TEST_SCENE_OUT_PATH)
	root.free()
	if save_err != OK:
		push_error("Failed to save test scene: %s" % save_err)
		return false
	return true


func _populate_layer(layer: TileMapLayer, grid: Array) -> void:
	for y in range(grid.size()):
		var row: Array = grid[y]
		for x in range(row.size()):
			var cell = row[x]
			if cell == null:
				continue
			layer.set_cell(Vector2i(x, y), int(cell[0]), Vector2i(int(cell[1]), int(cell[2])))
