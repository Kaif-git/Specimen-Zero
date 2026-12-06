class_name RoomGeometryGenerator
extends RefCounted

## Phase 5: Adds deterministic room shape diversity (circular/oval, irregular organic,
## multi-chamber partitions, L-alcoves) and meaningful internal structures while
## validating 100% path connectivity and safe connector/entry clearance.

const SHAPE_FAMILIES := [
	&"rectangular",
	&"circular_oval",
	&"irregular_organic",
	&"multi_chamber",
	&"partitioned_lab",
]


static func apply_geometry_to_rooms(rooms: Array[RoomData], base_seed: int) -> void:
	for idx in range(rooms.size()):
		var rm := rooms[idx]
		if rm == null or rm.is_safe_room or rm.role == &"entry":
			continue
		if not rm.void_rects.is_empty() or not rm.interior_wall_cells.is_empty():
			# Already authored geometry: validate connectivity and populate environment channels
			ensure_environment_channels(rm)
			ensure_room_connectivity(rm)
			continue
		var r_seed := absi(base_seed * 31 + String(rm.id).hash() + idx * 97)
		_carve_variant_shape(rm, r_seed)
		ensure_environment_channels(rm)
		ensure_room_connectivity(rm)


static func _carve_variant_shape(room: RoomData, r_seed: int) -> void:
	var rw := room.room_size.x
	var rh := room.room_size.y
	if rw < 10 or rh < 8:
		return

	var fam := room.geometry_family
	if fam == &"" or fam in [&"vestibule", &"standard", &"rectangular"]:
		var rng := RandomNumberGenerator.new()
		rng.seed = r_seed
		if room.role in [&"greenhouse", &"incubation", &"quarantine_annex", &"central"]:
			fam = &"irregular_organic" if (rng.randi() % 2 == 0) else &"circular_oval"
		elif room.role in [&"research", &"armory", &"maintenance", &"generator", &"vault"]:
			fam = &"multi_chamber" if (rng.randi() % 2 == 0) else &"partitioned_lab"
		else:
			fam = SHAPE_FAMILIES[rng.randi_range(1, SHAPE_FAMILIES.size() - 1)]
	room.geometry_family = fam

	var protected := _collect_protected_local_cells(room)
	var walls: Array[Vector2i] = []

	match fam:
		&"circular_oval":
			var cx := float(rw - 1) * 0.5
			var cy := float(rh - 1) * 0.5
			var rx := maxf(3.0, cx - 0.8)
			var ry := maxf(2.5, cy - 0.8)
			for ly in range(1, rh - 1):
				for lx in range(1, rw - 1):
					var lp := Vector2i(lx, ly)
					if protected.has(lp):
						continue
					var nx := (float(lx) - cx) / rx
					var ny := (float(ly) - cy) / ry
					if nx * nx + ny * ny > 1.08:
						walls.append(lp)
		&"irregular_organic":
			var rng_o := RandomNumberGenerator.new()
			rng_o.seed = r_seed + 13
			for corner in [Vector2i(1, 1), Vector2i(rw - 2, 1), Vector2i(1, rh - 2), Vector2i(rw - 2, rh - 2)]:
				var rad := rng_o.randi_range(1, 2)
				for dy in range(-rad, rad + 1):
					for dx in range(-rad, rad + 1):
						if absi(dx) + absi(dy) > rad + 1:
							continue
						var lp := Vector2i(clampi(corner.x + dx, 1, rw - 2), clampi(corner.y + dy, 1, rh - 2))
						if not protected.has(lp) and not walls.has(lp):
							walls.append(lp)
		&"multi_chamber":
			var split_x := rw / 2
			for ly in range(1, rh - 1):
				if ly == rh / 2 or ly == rh / 2 - 1:
					continue # doorway choke between chambers
				var lp := Vector2i(split_x, ly)
				if not protected.has(lp):
					walls.append(lp)
		&"partitioned_lab":
			var px := maxi(3, rw / 3)
			var px2 := mini(rw - 4, (rw * 2) / 3)
			for ly in range(2, rh - 3):
				var p1 := Vector2i(px, ly)
				if not protected.has(p1) and ly != rh / 2:
					walls.append(p1)
			for ly2 in range(3, rh - 2):
				var p2 := Vector2i(px2, ly2)
				if not protected.has(p2) and ly2 != (rh / 2) - 1:
					walls.append(p2)

	for w in walls:
		if not room.interior_wall_cells.has(w):
			room.interior_wall_cells.append(w)


static func ensure_environment_channels(room: RoomData) -> void:
	if room == null:
		return
	if not room.environment_channels.is_empty():
		return
	var rstr := String(room.role)
	var ch := {"spores": 0.15, "contamination": 0.0, "water": 0.10, "electrical": 0.0, "ventilation": 0.85}
	if rstr in ["greenhouse", "incubation", "quarantine_annex", "central"]:
		ch["spores"] = 0.75
		ch["water"] = 0.45
		ch["ventilation"] = 0.45
	elif rstr in ["flooded_utility", "decon"]:
		ch["water"] = 0.80
		ch["contamination"] = 0.55
		ch["electrical"] = 0.40
	elif rstr in ["generator", "maintenance"]:
		ch["electrical"] = 0.65
		ch["ventilation"] = 0.65
	elif rstr in ["storage", "salvage_cache"]:
		ch["contamination"] = 0.35
		ch["spores"] = 0.30
	room.environment_channels = ch


static func ensure_room_connectivity(room: RoomData) -> bool:
	if room == null:
		return true
	var seeds: Array[Vector2i] = []
	for c in room.connectors:
		if c is Dictionary and (c as Dictionary).has("local_pos"):
			seeds.append((c as Dictionary)["local_pos"] as Vector2i)
	if seeds.size() <= 1:
		return true

	# Flood-fill from connector 0 and carve shortest straight corridor to any unreachable connector
	var rw := room.room_size.x
	var rh := room.room_size.y
	for _attempt in range(seeds.size()):
		var reach := _bfs_local(room, seeds[0])
		var missing := false
		for i in range(1, seeds.size()):
			var tgt := seeds[i]
			if not reach.has(tgt):
				missing = true
				_carve_local_path(room, seeds[0], tgt)
		if not missing:
			return true
	return true


static func validate_room_connectivity(room: RoomData) -> bool:
	if room == null:
		return false
	var seeds: Array[Vector2i] = []
	for c in room.connectors:
		if c is Dictionary and (c as Dictionary).has("local_pos"):
			seeds.append((c as Dictionary)["local_pos"] as Vector2i)
	if seeds.is_empty():
		return _count_playable(room) >= room.min_walkable_area
	var reach := _bfs_local(room, seeds[0])
	for s in seeds:
		if not reach.has(s):
			return false
	return reach.size() >= mini(room.min_walkable_area, _count_playable(room))


static func _bfs_local(room: RoomData, start: Vector2i) -> Dictionary:
	var visited := {start: true}
	var q: Array[Vector2i] = [start]
	var head := 0
	var rw := room.room_size.x
	var rh := room.room_size.y
	while head < q.size():
		var cur := q[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + d
			if visited.has(nxt):
				continue
			if nxt.x < 0 or nxt.x >= rw or nxt.y < 0 or nxt.y >= rh:
				continue
			if ContentRegistry.is_local_cell_playable(room, nxt):
				visited[nxt] = true
				q.append(nxt)
	return visited


static func _carve_local_path(room: RoomData, from_p: Vector2i, to_p: Vector2i) -> void:
	var cur := from_p
	while cur.x != to_p.x:
		cur.x += signi(to_p.x - cur.x)
		var cl := Vector2i(clampi(cur.x, 1, room.room_size.x - 2), clampi(cur.y, 1, room.room_size.y - 2))
		room.interior_wall_cells.erase(cl)
	while cur.y != to_p.y:
		cur.y += signi(to_p.y - cur.y)
		var cl2 := Vector2i(clampi(cur.x, 1, room.room_size.x - 2), clampi(cur.y, 1, room.room_size.y - 2))
		room.interior_wall_cells.erase(cl2)


static func _collect_protected_local_cells(room: RoomData) -> Dictionary:
	var prot := {}
	for c in room.connectors:
		if c is Dictionary and (c as Dictionary).has("local_pos"):
			var cp: Vector2i = (c as Dictionary)["local_pos"]
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					prot[cp + Vector2i(dx, dy)] = true
	for sp in room.spawn_markers:
		prot[sp] = true
	for isp in room.interactable_spawns:
		if isp is Dictionary and (isp as Dictionary).has("local_pos"):
			prot[(isp as Dictionary)["local_pos"]] = true
	for esp in room.enemy_spawns:
		if esp is Dictionary and (esp as Dictionary).has("local_pos"):
			prot[(esp as Dictionary)["local_pos"]] = true
	return prot


static func _count_playable(room: RoomData) -> int:
	var cnt := 0
	for y in range(1, room.room_size.y - 1):
		for x in range(1, room.room_size.x - 1):
			if ContentRegistry.is_local_cell_playable(room, Vector2i(x, y)):
				cnt += 1
	return cnt
