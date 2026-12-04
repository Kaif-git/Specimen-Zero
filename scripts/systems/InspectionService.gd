class_name InspectionService
extends RefCounted


static func advance_inspection(actor: Actor, target_tier: String = "observed") -> void:
	if actor == null or actor.anatomy_state == null:
		return
	var order := {"uninspected": 0, "observed": 1, "characterized": 2, "studied": 3}
	var cur := int(order.get(actor.anatomy_state.discovery_tier, 0))
	var dst := int(order.get(target_tier, 1))
	if dst > cur:
		actor.anatomy_state.discovery_tier = target_tier


static func get_actor_clues(actor: Actor) -> Array[String]:
	var clues: Array[String] = []
	if actor == null or actor.data == null:
		return clues
	if actor.anatomy_state == null:
		return clues

	var tier := actor.anatomy_state.discovery_tier
	if tier == "uninspected":
		return clues

	for tid in actor.anatomy_state.applied_traits:
		var tr := ContentRegistry.get_variation_trait(StringName(tid))
		if tr != null and tr.clue_text != "":
			clues.append(tr.clue_text)
			if clues.size() >= 2:
				return clues

	if tier in ["characterized", "studied"]:
		for oid in actor.anatomy_state.organ_states.keys():
			var org: Dictionary = actor.anatomy_state.organ_states[oid]
			var ctxt := String(org.get("clue_text", ""))
			if ctxt != "" and not clues.has(ctxt):
				clues.append(ctxt)
				if clues.size() >= 2:
					return clues

	# Fallback surface armor clue
	for rid in actor.anatomy_state.region_states.keys():
		var rs: Dictionary = actor.anatomy_state.region_states[rid]
		if int(rs.get("cut_armor", 0)) >= 2:
			clues.append("%s is heavily armoured against cuts." % String(rs.get("display_name", rid)))
			break
	return clues


static func get_selectable_regions(actor: Actor) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if actor == null or actor.anatomy_state == null:
		return out
	if actor.anatomy_state.discovery_tier == "uninspected":
		return out
	for rid in actor.anatomy_state.region_states.keys():
		var rs: Dictionary = actor.anatomy_state.region_states[rid]
		if bool(rs.get("rolls_up_to_parent", false)):
			continue
		if String(rs.get("visibility_tier", "visible")) == "analysis_only" and not actor.anatomy_state.discovery_tier in ["characterized", "studied"]:
			continue
		out.append({
			"id": rid,
			"name": String(rs.get("display_name", rid)),
			"state": String(rs.get("state", "normal")),
			"integrity": int(rs.get("integrity", 0)),
			"max_integrity": int(rs.get("max_integrity", 1)),
		})
	return out


static func get_region_armor(actor: Actor, region_id: String, damage_channel: StringName) -> int:
	if actor == null or actor.anatomy_state == null or region_id == "":
		return 0
	var rs := actor.anatomy_state.get_region(region_id)
	if rs.is_empty():
		return 0
	match damage_channel:
		&"cut":
			return int(rs.get("cut_armor", 0))
		&"pierce":
			return int(rs.get("pierce_armor", 0))
		&"blunt":
			return int(rs.get("blunt_armor", 0))
	return 0
