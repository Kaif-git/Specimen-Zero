class_name CatacombsGenerator
extends RefCounted

const TEST_SCENE_PATH := "res://scenes/test_catacombs_scene.tscn"


static func build_from_test_map(
	floor_layer: TileMapLayer,
	decal_layer: TileMapLayer,
	wall_layer: TileMapLayer,
	decor_layer: TileMapLayer,
	props_root: Node2D
) -> Dictionary:
	_clear_layers(floor_layer, decal_layer, wall_layer, decor_layer, props_root)

	var packed: PackedScene = load(TEST_SCENE_PATH)
	var src_scene := packed.instantiate()
	_copy_layer(src_scene.get_node("FloorLayer") as TileMapLayer, floor_layer)
	_copy_layer(src_scene.get_node("DecalLayer") as TileMapLayer, decal_layer)
	_copy_layer(src_scene.get_node("WallLayer") as TileMapLayer, wall_layer)
	_copy_layer(src_scene.get_node("DecorLayer") as TileMapLayer, decor_layer)

	var src_props := src_scene.get_node("AnimatedProps")
	for child in src_props.get_children():
		if child is AnimatedSprite2D:
			var dup := child.duplicate() as AnimatedSprite2D
			props_root.add_child(dup)
	src_scene.free()

	# Curated roguelike spawns inside the iconic reference map layout
	return {
		"width": 40,
		"height": 30,
		"player_start": Vector2i(4, 3),
		"stairs_pos": Vector2i(2, 2),
		"enemy_spawns": [
			{"pos": Vector2i(12, 11), "kind": "bat"},
			{"pos": Vector2i(6, 20), "kind": "skeleton"},
			{"pos": Vector2i(16, 21), "kind": "skeleton"},
			{"pos": Vector2i(24, 21), "kind": "bat"},
			{"pos": Vector2i(32, 12), "kind": "skeleton"},
			{"pos": Vector2i(36, 18), "kind": "warden"},
			{"pos": Vector2i(35, 6), "kind": "skeleton"},
		],
		"item_spawns": [
			{"pos": Vector2i(10, 4), "kind": "potion"},
			{"pos": Vector2i(18, 22), "kind": "relic"},
			{"pos": Vector2i(35, 3), "kind": "potion"},
			{"pos": Vector2i(32, 21), "kind": "relic"},
		],
		"trap_spawns": [
			Vector2i(12, 16),
			Vector2i(27, 22),
		],
	}


static func generate_procedural(
	depth: int,
	width: int,
	height: int,
	floor_layer: TileMapLayer,
	decal_layer: TileMapLayer,
	wall_layer: TileMapLayer,
	decor_layer: TileMapLayer,
	props_root: Node2D
) -> Dictionary:
	_clear_layers(floor_layer, decal_layer, wall_layer, decor_layer, props_root)

	var rng := RandomNumberGenerator.new()
	rng.randomize()

	# Grid state: 0 = void, 1 = slate floor, 2 = purple floor
	var floor_grid: Array = []
	for y in range(height):
		var row: Array = []
		row.resize(width)
		row.fill(0)
		floor_grid.append(row)

	var rooms: Array[Rect2i] = []
	var room_themes: Array[int] = []
	var attempts := 0
	while rooms.size() < 7 and attempts < 140:
		attempts += 1
		var rw := rng.randi_range(5, 9)
		var rh := rng.randi_range(4, 6)
		var rx := rng.randi_range(2, width - rw - 3)
		var ry := rng.randi_range(4, height - rh - 3)
		var rect := Rect2i(rx, ry, rw, rh)
		# Keep at least 3 tiles horizontal and 4 tiles vertical gap for 3-tile crypt north facades
		var padded := Rect2i(rx - 3, ry - 4, rw + 6, rh + 8)
		var overlaps := false
		for r in rooms:
			if padded.intersects(r):
				overlaps = true
				break
		if overlaps:
			continue
		rooms.append(rect)
		var theme := 1 if (rx < width / 2 or rng.randf() < 0.55) else 2
		room_themes.append(theme)
		_carve_rect(floor_grid, rect, theme)

	# Connect rooms sequentially with 2-wide corridors
	for i in range(1, rooms.size()):
		var a := _room_center(rooms[i - 1])
		var b := _room_center(rooms[i])
		var theme := room_themes[i]
		if rng.randf() < 0.5:
			_carve_h_corridor(floor_grid, a.x, b.x, a.y, theme)
			_carve_v_corridor(floor_grid, a.y, b.y, b.x, theme)
		else:
			_carve_v_corridor(floor_grid, a.y, b.y, a.x, theme)
			_carve_h_corridor(floor_grid, a.x, b.x, b.y, theme)

	# Paint floor tiles
	for y in range(height):
		for x in range(width):
			var ftype: int = floor_grid[y][x]
			if ftype == 1:
				var coords := Vector2i(52 + (x % 2), 13 + (y % 3)) if ((x * 7 + y * 11) % 9 == 0) else Vector2i(52 + (x % 2), 20 + (y % 2))
				floor_layer.set_cell(Vector2i(x, y), 0, coords)
			elif ftype == 2:
				floor_layer.set_cell(Vector2i(x, y), 0, Vector2i(46 + (x % 4), 26 + (y % 4)))

	# Paint walls & borders around floor cells
	for y in range(1, height - 1):
		for x in range(1, width - 1):
			if floor_grid[y][x] != 0:
				continue
			var south_floor: int = floor_grid[y + 1][x] if y + 1 < height else 0
			var north_floor: int = floor_grid[y - 1][x] if y - 1 >= 0 else 0
			var west_floor: int = floor_grid[y][x - 1] if x - 1 >= 0 else 0
			var east_floor: int = floor_grid[y][x + 1] if x + 1 < width else 0

			if south_floor != 0:
				# South-facing crypt wall facade (only if 3 tiles above are void)
				if y >= 3 and floor_grid[y - 1][x] == 0 and floor_grid[y - 2][x] == 0 and floor_grid[y - 3][x] == 0:
					if (x % 4) == 0:
						wall_layer.set_cell(Vector2i(x, y - 2), 0, Vector2i(25, 7))
						wall_layer.set_cell(Vector2i(x, y - 1), 0, Vector2i(25, 8))
						wall_layer.set_cell(Vector2i(x, y), 0, Vector2i(25, 9))
					else:
						var is_purple := (south_floor == 2)
						var base_y := 26 if is_purple else 13
						var bx := 5 + (x % 4)
						wall_layer.set_cell(Vector2i(x, y - 2), 0, Vector2i(bx, 7))
						wall_layer.set_cell(Vector2i(x, y - 1), 0, Vector2i(bx, base_y + 1))
						wall_layer.set_cell(Vector2i(x, y), 0, Vector2i(bx, base_y + 2))
				else:
					wall_layer.set_cell(Vector2i(x, y), 0, Vector2i(41 if (x % 2 == 0) else 43, 1))
			elif north_floor != 0:
				wall_layer.set_cell(Vector2i(x, y), 0, Vector2i(41 if (x % 2 == 0) else 43, 1))
			elif east_floor != 0:
				wall_layer.set_cell(Vector2i(x, y), 0, Vector2i(15, 4 + (y % 2)))
			elif west_floor != 0:
				wall_layer.set_cell(Vector2i(x, y), 0, Vector2i(2, 4 + (y % 2)))

	var torch_frames: SpriteFrames = load("res://resources/anim_torch.tres")
	var candle_frames: SpriteFrames = load("res://resources/anim_candle_a.tres")

	# Decorate each room with grates, grime, torches, coffins/crates/pots
	for i in range(rooms.size()):
		var r := rooms[i]
		# Optional 2x2 grate near room center
		if r.size.x >= 6 and r.size.y >= 5 and rng.randf() < 0.7:
			var gx := r.position.x + 1 + rng.randi_range(0, r.size.x - 4)
			var gy := r.position.y + 1 + rng.randi_range(0, r.size.y - 4)
			for dy in range(2):
				for dx in range(2):
					decal_layer.set_cell(Vector2i(gx + dx, gy + dy), 0, Vector2i(31 + dx, 18 + dy))
		# Optional wall torch on north wall
		if wall_layer.get_cell_source_id(Vector2i(r.position.x + r.size.x / 2, r.position.y - 1)) != -1:
			var tx := r.position.x + r.size.x / 2
			_spawn_anim_prop(props_root, torch_frames, Vector2(tx * 16, (r.position.y - 1) * 16))
		# Occasional candle / pot / crate in corners (skip room 0 center)
		if i > 0 and rng.randf() < 0.65:
			var px := r.position.x + (r.size.x - 1 if rng.randf() < 0.5 else 0)
			var py := r.position.y
			if floor_grid[py][px] != 0:
				decor_layer.set_cell(Vector2i(px, py), 1, Vector2i(10, 9))
		if rng.randf() < 0.55:
			var cx := r.position.x + rng.randi_range(1, r.size.x - 2)
			var cy := r.position.y + rng.randi_range(1, r.size.y - 2)
			_spawn_anim_prop(props_root, candle_frames, Vector2(cx * 16 + 4, cy * 16))

	# Player start in room 0, stairs down in farthest room
	var start_pos := _room_center(rooms[0])
	var far_idx := 0
	var best_dist := -1
	for i in range(1, rooms.size()):
		var c := _room_center(rooms[i])
		var d := absi(c.x - start_pos.x) + absi(c.y - start_pos.y)
		if d > best_dist:
			best_dist = d
			far_idx = i

	var stairs_room := rooms[far_idx]
	var stairs_center := _room_center(stairs_room)
	# Stamp 3x3 staircase down on wall/decal layer (walkable stairs_down)
	for dy in range(3):
		for dx in range(3):
			var sp := Vector2i(stairs_center.x - 1 + dx, stairs_center.y - 1 + dy)
			if sp.x >= 0 and sp.x < width and sp.y >= 0 and sp.y < height:
				decal_layer.set_cell(sp, 0, Vector2i(46 + dx, 3 + dy))

	var used := {start_pos: true, stairs_center: true}
	var enemies: Array = []
	var items: Array = []
	var traps: Array = []

	var enemy_count := mini(12, 4 + depth * 2)
	for _e in range(enemy_count):
		var r_idx := rng.randi_range(1, rooms.size() - 1)
		var p := _pick_free_cell(rooms[r_idx], used, rng)
		if p.x < 0:
			continue
		used[p] = true
		var roll := rng.randf()
		var kind := "skeleton"
		if roll < 0.32:
			kind = "bat"
		elif depth >= 2 and roll > 0.80:
			kind = "warden"
		enemies.append({"pos": p, "kind": kind})

	for _it in range(3 + rng.randi_range(0, 2)):
		var r_idx := rng.randi_range(0, rooms.size() - 1)
		var p := _pick_free_cell(rooms[r_idx], used, rng)
		if p.x < 0:
			continue
		used[p] = true
		items.append({"pos": p, "kind": "potion" if rng.randf() < 0.55 else "relic"})

	for _tr in range(2 + mini(4, depth)):
		var r_idx := rng.randi_range(1, rooms.size() - 1)
		var p := _pick_free_cell(rooms[r_idx], used, rng)
		if p.x < 0:
			continue
		used[p] = true
		traps.append(p)

	return {
		"width": width,
		"height": height,
		"player_start": start_pos,
		"stairs_pos": stairs_center,
		"enemy_spawns": enemies,
		"item_spawns": items,
		"trap_spawns": traps,
	}


static func _clear_layers(
	floor_layer: TileMapLayer,
	decal_layer: TileMapLayer,
	wall_layer: TileMapLayer,
	decor_layer: TileMapLayer,
	props_root: Node2D
) -> void:
	floor_layer.clear()
	decal_layer.clear()
	wall_layer.clear()
	decor_layer.clear()
	for child in props_root.get_children():
		child.queue_free()


static func _copy_layer(src: TileMapLayer, dst: TileMapLayer) -> void:
	for coords in src.get_used_cells():
		dst.set_cell(
			coords,
			src.get_cell_source_id(coords),
			src.get_cell_atlas_coords(coords),
			src.get_cell_alternative_tile(coords)
		)


static func _spawn_anim_prop(root: Node2D, frames: SpriteFrames, pos: Vector2) -> void:
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = frames
	spr.animation = &"default"
	spr.autoplay = "default"
	spr.centered = false
	spr.position = pos
	root.add_child(spr)


static func _carve_rect(grid: Array, rect: Rect2i, val: int) -> void:
	for y in range(rect.position.y, rect.position.y + rect.size.y):
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			grid[y][x] = val


static func _carve_h_corridor(grid: Array, x0: int, x1: int, y: int, val: int) -> void:
	for x in range(mini(x0, x1), maxi(x0, x1) + 1):
		grid[y][x] = val
		if y + 1 < grid.size() - 1:
			grid[y + 1][x] = val


static func _carve_v_corridor(grid: Array, y0: int, y1: int, x: int, val: int) -> void:
	for y in range(mini(y0, y1), maxi(y0, y1) + 1):
		grid[y][x] = val
		if x + 1 < grid[0].size() - 1:
			grid[y][x + 1] = val


static func _room_center(r: Rect2i) -> Vector2i:
	return Vector2i(r.position.x + r.size.x / 2, r.position.y + r.size.y / 2)


static func _pick_free_cell(r: Rect2i, used: Dictionary, rng: RandomNumberGenerator) -> Vector2i:
	for _i in range(20):
		var p := Vector2i(
			rng.randi_range(r.position.x, r.position.x + r.size.x - 1),
			rng.randi_range(r.position.y, r.position.y + r.size.y - 1)
		)
		if not used.has(p):
			return p
	return Vector2i(-1, -1)
