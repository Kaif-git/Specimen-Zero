extends SceneTree

func _init() -> void:
	ContentRegistry.ensure_loaded()

	var room_specs := {
		"annex_entry": {"size": Vector2i(12, 10), "class": &"compact", "feature": &"safe_entry"},
		"annex_entry_b": {"size": Vector2i(12, 10), "class": &"compact", "feature": &"safe_entry"},
		"annex_requisition": {"size": Vector2i(12, 10), "class": &"compact", "feature": &"safe_shop"},
		"annex_salvage_cache": {"size": Vector2i(10, 8), "class": &"compact", "feature": &"choke"},
		"annex_abandoned_infirmary": {"size": Vector2i(14, 10), "class": &"standard", "feature": &"choke", "extra_spawns": [Vector2i(10, 4), Vector2i(11, 7)]},

		"annex_decon": {"size": Vector2i(24, 8), "class": &"long_hall", "feature": &"long_sightline", "extra_walls": [Vector2i(14, 2), Vector2i(18, 5)], "extra_spawns": [Vector2i(16, 2), Vector2i(21, 5)]},
		"annex_decon_b": {"size": Vector2i(26, 8), "class": &"long_hall", "feature": &"long_sightline", "extra_walls": [Vector2i(15, 2), Vector2i(20, 5)], "extra_spawns": [Vector2i(17, 4), Vector2i(23, 3)]},
		"annex_transit": {"size": Vector2i(26, 9), "class": &"long_hall", "feature": &"long_sightline", "extra_walls": [Vector2i(16, 3), Vector2i(20, 5)], "extra_spawns": [Vector2i(18, 2), Vector2i(23, 6)]},
		"annex_transit_b": {"size": Vector2i(28, 9), "class": &"long_hall", "feature": &"choke", "extra_walls": [Vector2i(17, 2), Vector2i(17, 6)], "extra_spawns": [Vector2i(21, 3), Vector2i(25, 6)]},
		"annex_armory_a": {"size": Vector2i(24, 10), "class": &"long_hall", "feature": &"long_sightline", "extra_walls": [Vector2i(15, 3), Vector2i(15, 6)], "extra_spawns": [Vector2i(18, 3), Vector2i(21, 7)]},

		"annex_greenhouse_a": {"size": Vector2i(22, 16), "class": &"large", "feature": &"pillars", "extra_walls": [Vector2i(15, 4), Vector2i(15, 11)], "extra_spawns": [Vector2i(18, 5), Vector2i(18, 12)]},
		"annex_greenhouse_b": {"size": Vector2i(20, 15), "class": &"large", "feature": &"pillars", "extra_walls": [Vector2i(14, 5), Vector2i(14, 10)], "extra_spawns": [Vector2i(17, 4), Vector2i(17, 11)]},
		"annex_containment_a": {"size": Vector2i(22, 16), "class": &"large", "feature": &"void_split", "extra_walls": [Vector2i(16, 4), Vector2i(16, 11)], "extra_spawns": [Vector2i(18, 5), Vector2i(19, 12)]},
		"annex_containment_b": {"size": Vector2i(21, 15), "class": &"large", "feature": &"pillars", "extra_walls": [Vector2i(15, 4), Vector2i(15, 10)], "extra_spawns": [Vector2i(18, 4), Vector2i(18, 11)]},
		"annex_flooded_utility": {"size": Vector2i(21, 14), "class": &"large", "feature": &"conductive_floor", "extra_walls": [Vector2i(15, 4), Vector2i(15, 9)], "extra_spawns": [Vector2i(18, 4), Vector2i(18, 10)]},

		"annex_research": {"size": Vector2i(24, 16), "class": &"multi_chamber", "feature": &"subrooms", "extra_walls": [Vector2i(16, 1), Vector2i(16, 2), Vector2i(16, 4), Vector2i(16, 9), Vector2i(16, 10)], "extra_spawns": [Vector2i(19, 3), Vector2i(20, 12)]},
		"annex_research_b": {"size": Vector2i(24, 17), "class": &"multi_chamber", "feature": &"subrooms", "extra_walls": [Vector2i(16, 2), Vector2i(16, 3), Vector2i(16, 11), Vector2i(16, 12)], "extra_spawns": [Vector2i(19, 4), Vector2i(20, 13)]},
		"annex_maintenance_a": {"size": Vector2i(22, 16), "class": &"multi_chamber", "feature": &"subrooms", "extra_walls": [Vector2i(14, 3), Vector2i(14, 4), Vector2i(14, 11), Vector2i(14, 12)], "extra_spawns": [Vector2i(18, 4), Vector2i(18, 12)]},
		"annex_maintenance_b": {"size": Vector2i(24, 16), "class": &"multi_chamber", "feature": &"subrooms", "extra_walls": [Vector2i(15, 3), Vector2i(15, 4), Vector2i(15, 11), Vector2i(15, 12)], "extra_spawns": [Vector2i(19, 4), Vector2i(20, 12)]},
		"annex_observation_theatre": {"size": Vector2i(22, 16), "class": &"multi_chamber", "feature": &"subrooms", "extra_walls": [Vector2i(14, 4), Vector2i(14, 11)], "extra_spawns": [Vector2i(18, 4), Vector2i(18, 12)]},
		"annex_quarantine_annex": {"size": Vector2i(22, 16), "class": &"multi_chamber", "feature": &"subrooms", "extra_walls": [Vector2i(15, 4), Vector2i(15, 11)], "extra_spawns": [Vector2i(18, 4), Vector2i(18, 12)]},

		"annex_storage_a": {"size": Vector2i(16, 12), "class": &"standard", "feature": &"pillars", "extra_spawns": [Vector2i(13, 5)]},
		"annex_storage_b": {"size": Vector2i(16, 12), "class": &"standard", "feature": &"pillars", "extra_spawns": [Vector2i(13, 6)]},
		"annex_incubation_a": {"size": Vector2i(16, 12), "class": &"standard", "feature": &"void_split", "extra_spawns": [Vector2i(13, 4)]},
		"annex_incubation_b": {"size": Vector2i(16, 12), "class": &"standard", "feature": &"void_split", "extra_spawns": [Vector2i(13, 3)]},
		"annex_generator_a": {"size": Vector2i(17, 13), "class": &"standard", "feature": &"conductive_floor", "extra_spawns": [Vector2i(14, 6)]},
		"annex_generator_b": {"size": Vector2i(17, 13), "class": &"standard", "feature": &"conductive_floor", "extra_spawns": [Vector2i(14, 7)]},
		"annex_checkpoint_a": {"size": Vector2i(16, 12), "class": &"standard", "feature": &"choke", "extra_spawns": [Vector2i(13, 6)]},
		"annex_checkpoint_b": {"size": Vector2i(16, 12), "class": &"standard", "feature": &"choke", "extra_spawns": [Vector2i(13, 6)]},
		"annex_armory_b": {"size": Vector2i(14, 10), "class": &"standard", "feature": &"pillars", "extra_spawns": [Vector2i(11, 3)]},
		"annex_vault": {"size": Vector2i(16, 12), "class": &"standard", "feature": &"pillars", "extra_spawns": [Vector2i(13, 5), Vector2i(13, 9)]},

		"annex_central": {"size": Vector2i(22, 16), "class": &"large", "feature": &"boss_arena"},
		"annex_central_b": {"size": Vector2i(22, 16), "class": &"large", "feature": &"boss_arena"},
		"annex_central_c": {"size": Vector2i(22, 16), "class": &"large", "feature": &"boss_arena"},
	}

	for rid in room_specs.keys():
		var path := "res://data/rooms/%s.tres" % rid
		var r := load(path) as RoomData
		if r == null:
			push_error("Missing room: " + path)
			continue
		var spec: Dictionary = room_specs[rid]
		r.room_size = spec["size"]
		r.size_class = spec["class"]
		r.tactical_feature = spec["feature"]
		for ew in spec.get("extra_walls", []):
			if not r.interior_wall_cells.has(ew):
				var blocked := false
				for isp in r.interactable_spawns:
					if isp.get("local_pos") == ew:
						blocked = true
				for sp in r.spawn_markers:
					if sp == ew:
						blocked = true
				if not blocked:
					r.interior_wall_cells.append(ew)
		for es in spec.get("extra_spawns", []):
			if not r.spawn_markers.has(es) and ContentRegistry.is_local_cell_playable(r, es):
				r.spawn_markers.append(es)
		if r.role == &"central":
			for isp in r.interactable_spawns:
				if isp.get("def_id") == &"extraction_door":
					isp["local_pos"] = Vector2i(9, r.room_size.y - 1)
			for conn in r.connectors:
				if String(conn.get("target_room", "")) == "":
					conn["local_pos"] = Vector2i(9, r.room_size.y - 1)
		ResourceSaver.save(r, path)
		print("Updated room %s -> %s (%s, %d spawns)" % [rid, r.room_size, r.size_class, r.spawn_markers.size()])

	# Mark enc_decon_2 as tutorial_suitable
	var ed2 := load("res://data/encounters/enc_decon_2.tres") as EncounterData
	if ed2 != null:
		ed2.tutorial_suitable = true
		ResourceSaver.save(ed2, "res://data/encounters/enc_decon_2.tres")

	quit(0)
