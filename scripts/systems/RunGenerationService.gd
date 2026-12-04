class_name RunGenerationService
extends RefCounted

const GENERATION_VERSION := 1


static func stable_hash(parts: Array) -> int:
	var joined := PackedStringArray()
	for p in parts:
		joined.append(str(p))
	var payload := "|".join(joined)
	var digest := payload.sha256_buffer()
	var acc: int = 0
	for i in range(7):
		acc = (acc << 8) | int(digest[i])
	return acc & 0x7FFFFFFFFFFFFFFF


static func derive_seed(run_seed: int, subsystem: String) -> int:
	return stable_hash([run_seed, subsystem, GENERATION_VERSION])


static func generate_manifest(campaign_id: String, expedition_index: int, recent_history: Array[Dictionary], fixed_seed: int = -1, preferred_order_id: String = "") -> Dictionary:
	ContentRegistry.ensure_loaded()
	var run_seed := fixed_seed if fixed_seed >= 0 else stable_hash([campaign_id, expedition_index, GENERATION_VERSION])
	var graph_seed := derive_seed(run_seed, "graph")
	var room_seed := derive_seed(run_seed, "room")
	var encounter_seed := derive_seed(run_seed, "encounter")
	var incident_seed := derive_seed(run_seed, "incident")
	var loot_seed := derive_seed(run_seed, "loot")
	var order_seed := derive_seed(run_seed, "order")

	var last_topo := ""
	var last_incident := ""
	var last_optional := ""
	var last_arena := ""
	var last_order := ""
	if not recent_history.is_empty():
		var prev: Dictionary = recent_history[recent_history.size() - 1]
		last_topo = String(prev.get("topology_id", ""))
		last_incident = String(prev.get("incident_id", ""))
		last_optional = String(prev.get("primary_optional_role", ""))
		last_arena = String(prev.get("boss_arena_template_id", ""))
		last_order = String(prev.get("field_order_id", ""))

	# 1. Select Topology (with anti-repeat)
	var all_topos := ContentRegistry.get_all_topologies()
	var topo: DungeonTopologyData = null
	if not all_topos.is_empty():
		var candidates: Array[DungeonTopologyData] = []
		for t in all_topos:
			if String(t.id) != last_topo or all_topos.size() == 1:
				candidates.append(t)
		var g_rng := RandomNumberGenerator.new()
		g_rng.seed = graph_seed
		topo = candidates[g_rng.randi_range(0, candidates.size() - 1)]

	var topo_id := String(topo.id) if topo != null else "topology_split_branch"
	var topo_name := topo.display_name if topo != null else "Split Branch / Reconnection"

	# 2. Select Incident (with anti-repeat, excluding routine fallback unless needed)
	var i_rng := RandomNumberGenerator.new()
	i_rng.seed = incident_seed
	var inc_pool: Array[FacilityIncidentData] = []
	for inc: FacilityIncidentData in ContentRegistry.get_all_incidents():
		if inc.id == &"incident_routine_operations":
			continue
		if topo != null and not topo.compatible_incident_ids.is_empty() and not topo.compatible_incident_ids.has(inc.id):
			continue
		if String(inc.id) != last_incident:
			inc_pool.append(inc)
	if inc_pool.is_empty():
		for inc: FacilityIncidentData in ContentRegistry.get_all_incidents():
			if inc.id != &"incident_routine_operations":
				inc_pool.append(inc)
	var chosen_inc: FacilityIncidentData = inc_pool[i_rng.randi_range(0, inc_pool.size() - 1)] if not inc_pool.is_empty() else ContentRegistry.get_incident(&"incident_routine_operations")
	var incident_id := String(chosen_inc.id) if chosen_inc != null else "incident_routine_operations"

	# 3. Select Optional Room(s) keeping total room count 12..14
	var opt_pool: Array[StringName] = [&"salvage_cache", &"vault", &"observation_theatre", &"flooded_utility", &"quarantine_annex", &"abandoned_infirmary"]
	if topo != null and not topo.optional_roles.is_empty():
		opt_pool = topo.optional_roles.duplicate()
	var filtered_opt: Array[StringName] = []
	for orole in opt_pool:
		if String(orole) != last_optional or opt_pool.size() == 1:
			filtered_opt.append(orole)
	if filtered_opt.is_empty():
		filtered_opt = opt_pool.duplicate()

	var o_rng := RandomNumberGenerator.new()
	o_rng.seed = derive_seed(run_seed, "optional_room")
	var picked_optional: StringName = filtered_opt[o_rng.randi_range(0, filtered_opt.size() - 1)]

	# Build room_sequence (base 13 core rooms + 1 optional = 14 rooms max)
	var core_roles: Array[StringName] = [
		&"entry", &"decon", &"storage", &"incubation", &"greenhouse",
		&"maintenance", &"armory", &"research", &"generator", &"shop",
		&"checkpoint", &"containment", &"central"
	]
	if topo != null and not topo.mandatory_roles.is_empty():
		core_roles = topo.mandatory_roles.duplicate()
		for br in topo.branch_a_roles:
			if not core_roles.has(br): core_roles.append(br)
		for mr in topo.branch_b_roles:
			if not core_roles.has(mr): core_roles.append(mr)

	var room_sequence: Array[StringName] = core_roles.duplicate()
	if not room_sequence.has(picked_optional) and room_sequence.size() < 14:
		room_sequence.append(picked_optional)

	# 4. Select Room Templates + Prop Variants + Boss Arena Variant (enforce size_class & geometry_family diversity)
	var r_rng := RandomNumberGenerator.new()
	r_rng.seed = room_seed
	var room_assignments: Dictionary = {}
	var prev_tpl := ""
	var prev_geom := ""
	var seen_size_classes: Dictionary = {}
	for role in room_sequence:
		if role == &"central":
			continue
		var variants := ContentRegistry.get_rooms_by_role(role)
		if variants.is_empty():
			continue
		var valid_vars: Array[RoomData] = []
		for vr in variants:
			if String(vr.id) != prev_tpl or variants.size() == 1:
				valid_vars.append(vr)
		var geom_diverse: Array[RoomData] = []
		for vr in valid_vars:
			if String(vr.geometry_family) != prev_geom:
				geom_diverse.append(vr)
		if not geom_diverse.is_empty():
			valid_vars = geom_diverse
		var size_diverse: Array[RoomData] = []
		for vr in valid_vars:
			if not seen_size_classes.has(String(vr.size_class)):
				size_diverse.append(vr)
		if not size_diverse.is_empty():
			valid_vars = size_diverse

		var picked_room: RoomData = valid_vars[r_rng.randi_range(0, valid_vars.size() - 1)]
		prev_tpl = String(picked_room.id)
		prev_geom = String(picked_room.geometry_family)
		seen_size_classes[String(picked_room.size_class)] = true
		var pv_count := picked_room.prop_variants.size()
		var pv_idx := r_rng.randi_range(0, maxi(0, pv_count - 1)) if pv_count > 0 else 0
		room_assignments[String(role)] = {
			"template_id": String(picked_room.id),
			"prop_variant_idx": pv_idx,
			"geometry_family": String(picked_room.geometry_family),
			"size_class": String(picked_room.size_class),
			"is_optional": not core_roles.has(role) or (topo_id == "topology_service_spine" and role in [&"incubation", &"greenhouse", &"armory"]),
		}

	# Select one of 3 Boss Arena variants for central
	var boss_variants := ContentRegistry.get_rooms_by_role(&"central")
	var valid_boss: Array[RoomData] = []
	for bv in boss_variants:
		if String(bv.id) != last_arena or boss_variants.size() == 1:
			valid_boss.append(bv)
	var picked_boss: RoomData = valid_boss[r_rng.randi_range(0, valid_boss.size() - 1)] if not valid_boss.is_empty() else ContentRegistry.get_room(&"annex_central")
	if picked_boss != null:
		room_assignments["central"] = {
			"template_id": String(picked_boss.id),
			"prop_variant_idx": 0,
			"geometry_family": String(picked_boss.geometry_family),
			"is_optional": false,
		}

	# 5. Build Corridor Edges dynamically for the chosen topology + active optional room
	var edges := _build_topology_edges(topo_id, room_sequence)

	# 6. Assign Incident rooms (1-2 compatible non-safe rooms, never entry/shop/central)
	var incident_affected: Array[String] = []
	if chosen_inc != null and chosen_inc.effect_kind != &"none":
		var eligible_inc_roles: Array[String] = []
		for role in room_sequence:
			if role in [&"entry", &"shop", &"central"]:
				continue
			if chosen_inc.allowed_room_roles.is_empty() or chosen_inc.allowed_room_roles.has(role):
				eligible_inc_roles.append(String(role))
		if eligible_inc_roles.is_empty():
			# Fallback to routine operations cleanly
			incident_id = "incident_routine_operations"
		else:
			var want_n := mini(chosen_inc.affected_room_max, eligible_inc_roles.size())
			var start_idx := i_rng.randi_range(0, eligible_inc_roles.size() - 1)
			for k in range(want_n):
				incident_affected.append(eligible_inc_roles[(start_idx + k) % eligible_inc_roles.size()])

	# 7. Encounter Director (compatible packs, threat budget, anti-repeat, 16-22 population target + diagnostics)
	var e_rng := RandomNumberGenerator.new()
	e_rng.seed = encounter_seed
	var encounter_assignments: Dictionary = {}
	var encounter_diagnostics: Dictionary = {}
	var last_pack_id := ""
	var prev_dom_roles: Array[String] = []
	var prev_comps: Array[String] = []
	var total_reg_enemies := 0
	var is_first_expedition := (expedition_index == 0)

	var all_packs := ContentRegistry.get_all_encounters()
	for role in room_sequence:
		var rstr := String(role)
		if not room_assignments.has(rstr):
			continue
		var rdata := ContentRegistry.get_room(StringName(room_assignments[rstr]["template_id"]))
		if rdata == null or rdata.is_safe_room or role == &"central" or rdata.spawn_markers.is_empty():
			continue
		var tier_budget := _room_threat_budget(role, is_first_expedition)
		var max_spawns := rdata.spawn_markers.size()
		var compat: Array[EncounterData] = []
		var rejected: Array[Dictionary] = []
		for enc in all_packs:
			var matches_role := (enc.room_role == role) or enc.allowed_room_roles.has(role) or rdata.allowed_encounters.has(enc.id)
			if not matches_role:
				continue
			if not _check_room_tag_compatibility(enc, rdata):
				rejected.append({"id": String(enc.id), "reason": "incompatible_room_tags"})
				continue
			if is_first_expedition and role == &"decon" and not enc.tutorial_suitable and enc.enemy_ids.size() > 1:
				rejected.append({"id": String(enc.id), "reason": "tutorial_pacing_reserved"})
				continue
			if enc.enemy_ids.size() > max_spawns:
				rejected.append({"id": String(enc.id), "reason": "insufficient_markers (%d > %d)" % [enc.enemy_ids.size(), max_spawns]})
				continue
			if not _all_enemies_exist(enc):
				rejected.append({"id": String(enc.id), "reason": "unavailable_enemy"})
				continue
			var pthreat := _calc_pack_threat(enc)
			if pthreat <= tier_budget:
				compat.append(enc)
			else:
				rejected.append({"id": String(enc.id), "reason": "over_threat_budget (%d > %d)" % [pthreat, tier_budget]})
		if compat.is_empty():
			for eid in rdata.allowed_encounters:
				var e0 := ContentRegistry.get_encounter(eid)
				if e0 != null and e0.enemy_ids.size() <= max_spawns and _all_enemies_exist(e0):
					compat.append(e0)
		encounter_diagnostics[rstr] = {"compatible_count": compat.size(), "rejected": rejected}
		if compat.is_empty():
			continue

		var non_rep: Array[EncounterData] = []
		for enc in compat:
			var comp_sig := _comp_signature(enc.enemy_ids)
			var dom := String(enc.dominant_role)
			var rep_pack := String(enc.id) == last_pack_id
			var rep_dom := prev_dom_roles.size() >= 2 and prev_dom_roles[-1] == dom and prev_dom_roles[-2] == dom
			var rep_comp := prev_comps.size() >= 2 and prev_comps[-1] == comp_sig and prev_comps[-2] == comp_sig
			if not rep_pack and not rep_dom and not rep_comp:
				non_rep.append(enc)
		var pool_use := non_rep if not non_rep.is_empty() else compat
		# Prefer 2-4 enemy mixed packs when budget allows (except tutorial Decon)
		var multi_pool: Array[EncounterData] = []
		if not (is_first_expedition and role == &"decon"):
			for enc in pool_use:
				if enc.enemy_ids.size() >= 2:
					multi_pool.append(enc)
		var pick_pool := multi_pool if not multi_pool.is_empty() else pool_use
		var chosen_enc: EncounterData = pick_pool[e_rng.randi_range(0, pick_pool.size() - 1)]

		# Keep total regular enemies within 16..22 cleanly without collapsing all rooms to 1 enemy
		if total_reg_enemies + chosen_enc.enemy_ids.size() > 22:
			var smaller: EncounterData = _find_smaller_pack(compat, chosen_enc.enemy_ids.size())
			if smaller != null:
				chosen_enc = smaller

		last_pack_id = String(chosen_enc.id)
		prev_dom_roles.append(String(chosen_enc.dominant_role))
		prev_comps.append(_comp_signature(chosen_enc.enemy_ids))
		var e_strs: Array[String] = []
		for aid in chosen_enc.enemy_ids:
			e_strs.append(String(aid))
		total_reg_enemies += e_strs.size()
		encounter_assignments[rstr] = {
			"encounter_id": String(chosen_enc.id),
			"enemies": e_strs,
			"formation_id": String(chosen_enc.formation_id),
			"threat_cost": _calc_pack_threat(chosen_enc),
		}

	# Down-balance if > 22 by swapping to genuine smaller compatible packs (never altering enemy_ids of a pack!)
	for pass_i in range(2):
		if total_reg_enemies <= 22:
			break
		for role in room_sequence:
			if total_reg_enemies <= 21:
				break
			var rstr := String(role)
			if not encounter_assignments.has(rstr):
				continue
			var rdata := ContentRegistry.get_room(StringName(room_assignments[rstr]["template_id"]))
			if rdata == null:
				continue
			var cur_list: Array = encounter_assignments[rstr]["enemies"]
			var min_sz := 3 if pass_i == 0 else 2
			if cur_list.size() < min_sz:
				continue
			var compat_r: Array[EncounterData] = []
			for enc in all_packs:
				if (enc.room_role == role) or enc.allowed_room_roles.has(role) or rdata.allowed_encounters.has(enc.id):
					if enc.enemy_ids.size() <= rdata.spawn_markers.size():
						compat_r.append(enc)
			var sm_pack := _find_smaller_pack(compat_r, cur_list.size())
			if sm_pack != null:
				total_reg_enemies -= (cur_list.size() - sm_pack.enemy_ids.size())
				var es_new: Array[String] = []
				for aid in sm_pack.enemy_ids:
					es_new.append(String(aid))
				encounter_assignments[rstr]["encounter_id"] = String(sm_pack.id)
				encounter_assignments[rstr]["enemies"] = es_new
				encounter_assignments[rstr]["formation_id"] = String(sm_pack.formation_id)
				encounter_assignments[rstr]["threat_cost"] = _calc_pack_threat(sm_pack)

	# If population fell under 16 (rare edge case), boost eligible 1-enemy/2-enemy rooms from compat pools
	if total_reg_enemies < 16:
		for role in room_sequence:
			if total_reg_enemies >= 17:
				break
			var rstr := String(role)
			if not encounter_assignments.has(rstr):
				continue
			var rdata := ContentRegistry.get_room(StringName(room_assignments[rstr]["template_id"]))
			if rdata == null or rdata.spawn_markers.size() < 2:
				continue
			for eid in rdata.allowed_encounters:
				var e0 := ContentRegistry.get_encounter(eid)
				if e0 != null and e0.enemy_ids.size() <= rdata.spawn_markers.size() and e0.enemy_ids.size() > (encounter_assignments[rstr]["enemies"] as Array).size():
					total_reg_enemies += e0.enemy_ids.size() - (encounter_assignments[rstr]["enemies"] as Array).size()
					var es2: Array[String] = []
					for a2 in e0.enemy_ids: es2.append(String(a2))
					encounter_assignments[rstr]["encounter_id"] = String(e0.id)
					encounter_assignments[rstr]["enemies"] = es2
					break

	# 8. Deterministic Loot Selection for optional/discovery rooms
	var l_rng := RandomNumberGenerator.new()
	l_rng.seed = loot_seed
	var loot_assignments: Dictionary = {}
	for role in room_sequence:
		var lt := ContentRegistry.get_loot_table_for_role(role)
		if lt == null:
			continue
		var items_out: Array[Dictionary] = []
		for ge in lt.guaranteed_entries:
			var iid := String(ge.get("item_id", ""))
			if iid != "archive_tablet" and iid != "core_specimen" and iid != "":
				items_out.append({"item_id": iid, "qty": int(ge.get("qty", 1))})
		if not lt.weighted_entries.is_empty():
			var total_w := 0
			for we in lt.weighted_entries:
				total_w += maxi(1, int(we.get("weight", 1)))
			for _b in range(lt.bonus_roll_count):
				var roll := l_rng.randi_range(1, total_w)
				var cum := 0
				for we in lt.weighted_entries:
					cum += maxi(1, int(we.get("weight", 1)))
					if roll <= cum:
						var iid := String(we.get("item_id", ""))
						if iid != "archive_tablet" and iid != "core_specimen" and iid != "":
							var qmin := int(we.get("qty_min", 1))
							var qmax := int(we.get("qty_max", qmin))
							items_out.append({"item_id": iid, "qty": l_rng.randi_range(qmin, maxi(qmin, qmax))})
						break
		loot_assignments[String(role)] = items_out

	# 9. Field Order Offer Pool (3 distinct compatible orders, excluding incompatible incident or missing room roles)
	var fo_rng := RandomNumberGenerator.new()
	fo_rng.seed = order_seed
	var elig_orders: Array[FieldOrderData] = []
	for fo: FieldOrderData in ContentRegistry.get_all_field_orders():
		if fo.incompatible_incident_ids.has(StringName(incident_id)):
			continue
		if fo.target_room_role != &"" and not room_sequence.has(fo.target_room_role):
			continue
		elig_orders.append(fo)

	var non_rep_orders: Array[FieldOrderData] = []
	for fo in elig_orders:
		if String(fo.id) != last_order:
			non_rep_orders.append(fo)
	var pool_fo := non_rep_orders if non_rep_orders.size() >= 3 else elig_orders

	var offered_order_ids: Array[String] = []
	var temp_pool := pool_fo.duplicate()
	while offered_order_ids.size() < 3 and not temp_pool.is_empty():
		var pick_i := fo_rng.randi_range(0, temp_pool.size() - 1)
		offered_order_ids.append(String(temp_pool[pick_i].id))
		temp_pool.remove_at(pick_i)
	for fo in elig_orders:
		if offered_order_ids.size() >= 3:
			break
		if not offered_order_ids.has(String(fo.id)):
			offered_order_ids.append(String(fo.id))

	var sel_order := ""
	if preferred_order_id != "" and offered_order_ids.has(preferred_order_id):
		sel_order = preferred_order_id

	var seq_strs: Array[String] = []
	for role in room_sequence:
		seq_strs.append(String(role))

	return {
		"generation_version": GENERATION_VERSION,
		"run_seed": run_seed,
		"expedition_index": expedition_index,
		"topology_id": topo_id,
		"topology_name": topo_name,
		"selected_branch_id": "",
		"room_sequence": seq_strs,
		"room_assignments": room_assignments,
		"primary_optional_role": String(picked_optional),
		"edges": edges,
		"encounter_assignments": encounter_assignments,
		"encounter_diagnostics": encounter_diagnostics,
		"incident_id": incident_id,
		"incident_affected_roles": incident_affected,
		"offered_order_ids": offered_order_ids,
		"field_order_id": sel_order,
		"loot_assignments": loot_assignments,
		"boss_arena_template_id": String(picked_boss.id) if picked_boss != null else "annex_central_a",
		"boss_arena_variant_id": String(picked_boss.boss_arena_variant_id) if (picked_boss != null and picked_boss.boss_arena_variant_id != &"") else "arena_conduit_floor",
		"validation_ok": true,
	}


static func _build_topology_edges(topo_id: String, room_sequence: Array[StringName]) -> Array[Dictionary]:
	var edges: Array[Dictionary] = []
	var has_role := func(r: StringName) -> bool: return room_sequence.has(r)

	match topo_id:
		"topology_research_loop":
			# Entry -> Decon -> Storage -> Research Hub (early!) -> Bio/Mech Loops -> Generator -> Shop -> [Transit] -> Checkpoint -> Containment -> Central
			edges.append({"from_role": "entry", "to_role": "decon", "has_door": true, "branch": ""})
			edges.append({"from_role": "decon", "to_role": "storage", "has_door": true, "branch": ""})
			edges.append({"from_role": "storage", "to_role": "research", "has_door": true, "branch": ""})
			# Biological Loop off Research Hub
			edges.append({"from_role": "research", "to_role": "greenhouse", "has_door": true, "branch": "biological"})
			edges.append({"from_role": "greenhouse", "to_role": "incubation", "has_door": true, "branch": "biological"})
			edges.append({"from_role": "incubation", "to_role": "storage", "has_door": true, "branch": "biological"})
			# Mechanical Loop off Research Hub
			edges.append({"from_role": "research", "to_role": "armory", "has_door": true, "branch": "mechanical"})
			edges.append({"from_role": "armory", "to_role": "maintenance", "has_door": true, "branch": "mechanical"})
			edges.append({"from_role": "maintenance", "to_role": "storage", "has_door": true, "branch": "mechanical"})
			edges.append({"from_role": "research", "to_role": "generator", "has_door": true, "branch": ""})
		"topology_service_spine":
			# Entry -> Decon -> Storage -> Maintenance -> Research -> Generator (direct mechanical spine, Bio & Armory as optional spurs!)
			edges.append({"from_role": "entry", "to_role": "decon", "has_door": true, "branch": ""})
			edges.append({"from_role": "decon", "to_role": "storage", "has_door": true, "branch": ""})
			edges.append({"from_role": "storage", "to_role": "maintenance", "has_door": true, "branch": "mechanical"})
			edges.append({"from_role": "maintenance", "to_role": "research", "has_door": true, "branch": ""})
			edges.append({"from_role": "storage", "to_role": "incubation", "has_door": true, "branch": "biological"})
			edges.append({"from_role": "research", "to_role": "greenhouse", "has_door": true, "branch": "biological"})
			edges.append({"from_role": "maintenance", "to_role": "armory", "has_door": true, "branch": "mechanical"})
			edges.append({"from_role": "research", "to_role": "generator", "has_door": true, "branch": ""})
		_:
			# topology_split_branch (classic v0.2)
			edges.append({"from_role": "entry", "to_role": "decon", "has_door": true, "branch": ""})
			edges.append({"from_role": "decon", "to_role": "storage", "has_door": true, "branch": ""})
			edges.append({"from_role": "storage", "to_role": "incubation", "has_door": true, "branch": "biological"})
			edges.append({"from_role": "incubation", "to_role": "greenhouse", "has_door": true, "branch": "biological"})
			edges.append({"from_role": "greenhouse", "to_role": "research", "has_door": true, "branch": "biological"})
			edges.append({"from_role": "storage", "to_role": "maintenance", "has_door": true, "branch": "mechanical"})
			edges.append({"from_role": "maintenance", "to_role": "armory", "has_door": true, "branch": "mechanical"})
			edges.append({"from_role": "armory", "to_role": "research", "has_door": true, "branch": "mechanical"})
			edges.append({"from_role": "research", "to_role": "generator", "has_door": true, "branch": ""})

	# Common Requisition & Late Annex Spine
	edges.append({"from_role": "generator", "to_role": "shop", "has_door": true, "branch": ""})
	if has_role.call(&"transit"):
		edges.append({"from_role": "shop", "to_role": "transit", "has_door": true, "branch": ""})
		edges.append({"from_role": "transit", "to_role": "checkpoint", "has_door": true, "branch": ""})
	else:
		edges.append({"from_role": "shop", "to_role": "checkpoint", "has_door": true, "branch": ""})

	# Optional side discovery rooms attached to safe/adjacent anchors without breaking layout
	if has_role.call(&"salvage_cache"):
		edges.append({"from_role": "shop", "to_role": "salvage_cache", "has_door": true, "branch": ""})
	if has_role.call(&"abandoned_infirmary"):
		edges.append({"from_role": "shop", "to_role": "abandoned_infirmary", "has_door": true, "branch": ""})
	if has_role.call(&"observation_theatre"):
		edges.append({"from_role": "research", "to_role": "observation_theatre", "has_door": true, "branch": ""})
	if has_role.call(&"flooded_utility"):
		edges.append({"from_role": "generator", "to_role": "flooded_utility", "has_door": true, "branch": ""})
	if has_role.call(&"vault"):
		edges.append({"from_role": "checkpoint", "to_role": "vault", "has_door": true, "branch": ""})
	if has_role.call(&"quarantine_annex"):
		edges.append({"from_role": "containment", "to_role": "quarantine_annex", "has_door": true, "branch": ""})

	edges.append({"from_role": "checkpoint", "to_role": "containment", "has_door": true, "branch": ""})
	edges.append({"from_role": "containment", "to_role": "central", "has_door": true, "branch": ""})
	return edges


static func _room_threat_budget(role: StringName, is_first_expedition: bool = false) -> int:
	match role:
		&"decon":
			return 2 if is_first_expedition else 4
		&"storage", &"salvage_cache", &"abandoned_infirmary":
			return 5
		&"checkpoint", &"containment", &"vault", &"quarantine_annex":
			return 10
		&"flooded_utility", &"observation_theatre":
			return 8
		_:
			return 7


static func _check_room_tag_compatibility(enc: EncounterData, rdata: RoomData) -> bool:
	for req_t in enc.required_room_tags:
		if not rdata.room_tags.has(req_t):
			return false
	for forb_t in enc.forbidden_room_tags:
		if rdata.room_tags.has(forb_t):
			return false
	return true


static func _all_enemies_exist(enc: EncounterData) -> bool:
	for aid in enc.enemy_ids:
		if ContentRegistry.get_actor(aid) == null:
			return false
	return true


static func _calc_pack_threat(enc: EncounterData) -> int:
	if enc.threat_cost > 0:
		var sum_cost := 0
		for aid in enc.enemy_ids:
			var ad := ContentRegistry.get_actor(aid)
			sum_cost += ad.threat_cost if ad != null else 1
		return maxi(sum_cost, 1)
	return maxi(enc.enemy_ids.size(), 1)


static func _comp_signature(enemy_ids: Array[StringName]) -> String:
	var parts: Array[String] = []
	for eid in enemy_ids:
		parts.append(String(eid))
	parts.sort()
	return "+".join(parts)


static func _find_smaller_pack(compat: Array[EncounterData], cur_len: int) -> EncounterData:
	var best: EncounterData = null
	for enc in compat:
		if enc.enemy_ids.size() < cur_len:
			if best == null or enc.enemy_ids.size() > best.enemy_ids.size():
				best = enc
	return best
