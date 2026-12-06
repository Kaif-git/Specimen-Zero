class_name FunctionalSystemResolver
extends RefCounted

## Phase 1: Evaluates an entity's functional systems from its AnatomyDefinition
## and live AnatomyState (no hardcoded species anatomy templates).


static func get_system_specs(def: AnatomyDefinition, anat: AnatomyState) -> Array[Dictionary]:
	if def != null and not def.functional_systems.is_empty():
		var out: Array[Dictionary] = []
		for s in def.functional_systems:
			if s is Dictionary:
				out.append((s as Dictionary).duplicate(true))
		return out

	if anat == null:
		return []

	var is_mech := (def != null and def.tissue_type == &"mechanical")
	var groups: Dictionary = {
		"movement": {"id": "movement", "display_name": "Propulsion & Actuators" if is_mech else "Locomotion", "req": [], "opt": [], "caps": ["locomotion"]},
		"perception": {"id": "perception", "display_name": "Sensor Array" if is_mech else "Sensory System", "req": [], "opt": [], "caps": ["vision", "sensory_cluster"]},
		"attack": {"id": "attack", "display_name": "Weapon Systems" if is_mech else "Offense & Secretion", "req": [], "opt": [], "caps": ["arm_force", "grip", "weapon_stability", "spore_sac", "special_attack"]},
		"vital_core": {"id": "vital_core", "display_name": "Power & Control" if is_mech else "Vital & Metabolic Core", "req": [], "opt": [], "caps": ["core", "neural", "breathing", "circulation"]},
		"shell": {"id": "shell", "display_name": "Chassis & Armor" if is_mech else "Structural Frame", "req": [], "opt": [], "caps": ["posture", "protection", "stabilizer"]},
	}

	for rid in anat.region_states.keys():
		var rs: Dictionary = anat.region_states[rid]
		var grp := String(rs.get("structural_group", "core"))
		var weights: Dictionary = rs.get("capability_weights", {})
		var assigned := false
		if grp == "locomotion" or weights.has("locomotion"):
			(groups["movement"]["req"] as Array).append(rid)
			assigned = true
		if grp == "sensory" or weights.has("vision") or weights.has("sensory_cluster"):
			(groups["perception"]["req"] as Array).append(rid)
			assigned = true
		if grp == "attack" or weights.has("arm_force") or weights.has("grip") or weights.has("spore_sac") or weights.has("special_attack"):
			(groups["attack"]["opt"] as Array).append(rid)
			assigned = true
		if bool(rs.get("is_vital", false)) or grp in ["respiratory", "neural", "circulatory"] or weights.has("core") or weights.has("neural") or weights.has("breathing"):
			(groups["vital_core"]["req"] as Array).append(rid)
			assigned = true
		if not assigned or grp in ["protection", "stabilizer"] or weights.has("posture"):
			(groups["shell"]["opt"] as Array).append(rid)

	for oid in anat.organ_states.keys():
		var org: Dictionary = anat.organ_states[oid]
		var eff := String(org.get("effect_id", ""))
		if bool(org.get("is_vital", false)):
			(groups["vital_core"]["req"] as Array).append(oid)
		elif "sensory" in eff:
			(groups["perception"]["opt"] as Array).append(oid)
		elif "sac" in oid or "power" in oid or "weapon" in oid or "respiratory" in eff:
			(groups["attack"]["opt"] as Array).append(oid)
		elif "neural" in eff or "circulatory" in eff:
			(groups["vital_core"]["opt"] as Array).append(oid)

	var result: Array[Dictionary] = []
	for key in ["vital_core", "movement", "perception", "attack", "shell"]:
		var g: Dictionary = groups[key]
		if (g["req"] as Array).is_empty() and (g["opt"] as Array).is_empty():
			continue
		result.append({
			"system_id": String(g["id"]),
			"display_name": String(g["display_name"]),
			"required_nodes": (g["req"] as Array).duplicate(),
			"optional_nodes": (g["opt"] as Array).duplicate(),
			"capabilities": (g["caps"] as Array).duplicate(),
			"min_ratio": 0.01 if key == "vital_core" else 0.25,
		})
	return result


static func evaluate_systems(actor: Actor) -> Array[Dictionary]:
	if actor == null or actor.anatomy_state == null:
		return []
	return evaluate_systems_for_state(actor.anatomy_state, ContentRegistry.get_anatomy(actor.anatomy_state.definition_id))


static func evaluate_systems_for_state(anat: AnatomyState, def: AnatomyDefinition = null) -> Array[Dictionary]:
	if anat == null:
		return []
	if def == null:
		def = ContentRegistry.get_anatomy(anat.definition_id)
	var specs := get_system_specs(def, anat)
	var out: Array[Dictionary] = []

	for sp in specs:
		var req_nodes: Array = sp.get("required_nodes", [])
		var opt_nodes: Array = sp.get("optional_nodes", [])
		var all_nodes: Array = []
		for n in req_nodes:
			all_nodes.append(String(n))
		for n in opt_nodes:
			var ns := String(n)
			if not all_nodes.has(ns):
				all_nodes.append(ns)

		var sum_ratio := 0.0
		var cnt := 0
		var damaged_reasons: Array[String] = []
		var any_req_zero := false
		var req_present := 0
		var req_zero_cnt := 0

		for nid: String in all_nodes:
			var nd := _get_node(anat, nid)
			if nd.is_empty():
				continue
			var cur := int(nd.get("integrity", 0))
			var mx := maxi(1, int(nd.get("max_integrity", 1)))
			var rat := clampf(float(cur) / float(mx), 0.0, 1.0)
			sum_ratio += rat
			cnt += 1
			var is_req := req_nodes.has(nid)
			if is_req:
				req_present += 1
				if cur <= 0:
					req_zero_cnt += 1
					any_req_zero = true
			if rat < 0.88:
				damaged_reasons.append("%s (%d/%d)" % [String(nd.get("display_name", nid)), cur, mx])

		var avg_ratio := (sum_ratio / float(maxi(1, cnt))) if cnt > 0 else 1.0
		var status := "nominal"
		if cnt > 0:
			if (req_present > 0 and req_zero_cnt >= req_present) or (avg_ratio <= 0.0):
				status = "failed"
			elif any_req_zero or avg_ratio <= 0.30:
				status = "critical"
			elif avg_ratio <= 0.68:
				status = "degraded"
			elif avg_ratio < 0.88:
				status = "strained"

		out.append({
			"system_id": String(sp.get("system_id", "")),
			"display_name": String(sp.get("display_name", "")),
			"status": status,
			"capacity_ratio": avg_ratio,
			"capacity_pct": roundi(avg_ratio * 100.0),
			"nodes": all_nodes,
			"required_nodes": req_nodes.duplicate(),
			"optional_nodes": opt_nodes.duplicate(),
			"capabilities": (sp.get("capabilities", []) as Array).duplicate(),
			"damaged_nodes": damaged_reasons,
		})
	return out


static func _get_node(anat: AnatomyState, nid: String) -> Dictionary:
	if anat.region_states.has(nid):
		return anat.region_states[nid]
	if anat.organ_states.has(nid):
		return anat.organ_states[nid]
	return {}
