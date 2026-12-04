class_name AnatomyState
extends RefCounted

var definition_id: StringName = &"anatomy_humanoid"
var anatomy_version: int = 1
var region_states: Dictionary = {} # region_id (String) -> {"display_name", "integrity", "max_integrity", "state", "cut_armor", "pierce_armor", "blunt_armor", "impairment_condition_id", "linked_capabilities", "visibility_tier"}
var organ_states: Dictionary = {} # organ_id (String) -> {"display_name", "region_id", "integrity", "max_integrity", "state", "effect_id", "clue_text", "inspection_description"}
var active_conditions: Array[String] = [] # active functional impairment condition IDs
var installed_modifications: Array[String] = []
var applied_traits: Array[String] = []
var discovery_tier: String = "uninspected" # uninspected | observed | characterized | studied
var defeat_cause: String = ""
var causal_defeat_nodes: Array[String] = []


static func create_from_definition(def: AnatomyDefinition) -> AnatomyState:
	var st := AnatomyState.new()
	if def == null:
		return st
	st.definition_id = def.id
	st.anatomy_version = def.anatomy_version
	for reg: BodyRegionDefinition in def.body_regions:
		if reg == null or reg.id == &"":
			continue
		var rid := String(reg.id)
		var caps: Array[String] = []
		for c in reg.linked_capabilities:
			caps.append(String(c))
		st.region_states[rid] = {
			"id": rid,
			"display_name": reg.display_name,
			"parent_region_id": String(reg.parent_region_id),
			"rolls_up_to_parent": reg.rolls_up_to_parent,
			"node_type": String(reg.node_type),
			"functional_role": reg.functional_role,
			"diagram_pos": reg.diagram_pos,
			"diagram_size": reg.diagram_size,
			"is_vulnerable": reg.is_vulnerable,
			"integrity": reg.base_integrity,
			"max_integrity": reg.base_integrity,
			"state": "normal",
			"cut_armor": reg.cut_armor,
			"pierce_armor": reg.pierce_armor,
			"blunt_armor": reg.blunt_armor,
			"impairment_condition_id": String(reg.impairment_condition_id),
			"linked_capabilities": caps,
			"visibility_tier": String(reg.visibility_tier),
			"hit_weight_front": reg.hit_weight_front,
			"hit_weight_flank": reg.hit_weight_flank,
			"hit_weight_overhead": reg.hit_weight_overhead,
			"targetable": reg.targetable,
			"non_targetable_reason": reg.non_targetable_reason,
			"size_class": String(reg.size_class),
			"precision_difficulty": reg.precision_difficulty,
			"exposure_state": String(reg.exposure_state),
			"protected_by_region_id": String(reg.protected_by_region_id),
			"structural_group": String(reg.structural_group),
			"bleed_susceptible": reg.bleed_susceptible,
			"target_anchor_offset": reg.target_anchor_offset,
			"capability_weights": reg.capability_weights.duplicate(true),
			"damage_transfer_ratio": reg.damage_transfer_ratio,
			"durability_label": reg.durability_label,
		}
	for org: OrganDefinition in def.organ_definitions:
		if org == null or org.id == &"":
			continue
		var oid := String(org.id)
		st.organ_states[oid] = {
			"id": oid,
			"display_name": org.display_name,
			"region_id": String(org.region_id),
			"functional_role": org.functional_role,
			"known_traits": org.known_traits.duplicate(),
			"diagram_pos": org.diagram_pos,
			"integrity": org.base_integrity,
			"max_integrity": org.base_integrity,
			"state": "normal",
			"effect_id": String(org.impairment_effect_id),
			"clue_text": org.clue_text,
			"inspection_description": org.inspection_description,
		}
	return st


func get_region(region_id: String) -> Dictionary:
	return region_states.get(region_id, {})


func damage_region(region_id: String, amount: int) -> Dictionary:
	if amount <= 0 or not region_states.has(region_id):
		return {"changed": false}
	# v1.1: Each zone tracks its own local durability/integrity independently (NO blanket sibling/whole-limb overwrite).
	var rs: Dictionary = region_states[region_id]
	var max_i := int(rs.get("max_integrity", 30))
	var old_i := int(rs.get("integrity", max_i))
	var new_i := maxi(0, old_i - amount)
	rs["integrity"] = new_i
	var ratio := float(new_i) / float(maxi(1, max_i))
	var old_state := String(rs.get("state", "normal"))
	var new_state := classify_state(ratio)
	rs["state"] = new_state

	var cond_triggered := ""
	if new_state in ["impaired", "severely_impaired", "disabled"]:
		var cid := String(rs.get("impairment_condition_id", ""))
		if cid != "" and not active_conditions.has(cid):
			active_conditions.append(cid)
			cond_triggered = cid

	# Propagate partial impact ONLY to organs directly housed inside this exact region
	var organ_changed: Array[String] = []
	for oid in organ_states.keys():
		var org: Dictionary = organ_states[oid]
		if String(org.get("region_id", "")) == region_id:
			var o_max := int(org.get("max_integrity", 25))
			var o_old := int(org.get("integrity", o_max))
			var o_new := maxi(0, o_old - maxi(1, int(round(float(amount) * 0.55))))
			org["integrity"] = o_new
			var o_ratio := float(o_new) / float(maxi(1, o_max))
			var o_state := "normal" if o_ratio > 0.65 else ("strained" if o_ratio > 0.35 else ("disabled" if o_new <= 0 else "impaired"))
			if o_state != String(org.get("state", "normal")):
				org["state"] = o_state
				organ_changed.append(String(org.get("display_name", oid)))
				var eff := String(org.get("effect_id", "inert"))
				if o_state in ["impaired", "disabled"] and eff != "inert" and eff != "" and not active_conditions.has(eff):
					active_conditions.append(eff)

	# Declared structural transfer ONLY (never mutates sibling children!)
	var t_ratio := float(rs.get("damage_transfer_ratio", 0.0))
	var pid := String(rs.get("parent_region_id", ""))
	if t_ratio > 0.0 and pid != "" and region_states.has(pid):
		var t_amt := maxi(1, roundi(float(amount) * t_ratio))
		var prs: Dictionary = region_states[pid]
		var p_max := int(prs.get("max_integrity", 30))
		var p_new := maxi(0, int(prs.get("integrity", p_max)) - t_amt)
		prs["integrity"] = p_new
		prs["state"] = classify_state(float(p_new) / float(maxi(1, p_max)))

	return {
		"changed": (new_state != old_state or not organ_changed.is_empty()),
		"region_id": region_id,
		"region_name": String(rs.get("display_name", region_id)),
		"old_state": old_state,
		"new_state": new_state,
		"condition_triggered": cond_triggered,
		"organs_affected": organ_changed,
	}


func repair_all_conditions() -> void:
	for rid in region_states.keys():
		var rs: Dictionary = region_states[rid]
		rs["integrity"] = int(rs.get("max_integrity", 30))
		rs["state"] = "normal"
	for oid in organ_states.keys():
		var org: Dictionary = organ_states[oid]
		org["integrity"] = int(org.get("max_integrity", 25))
		org["state"] = "normal"
	active_conditions.clear()


func has_condition(cond_id: String) -> bool:
	return active_conditions.has(cond_id)


static func classify_state(ratio: float) -> String:
	if ratio <= 0.0:
		return "disabled"
	if ratio <= 0.25:
		return "severely_impaired"
	if ratio <= 0.55:
		return "impaired"
	if ratio <= 0.78:
		return "strained"
	return "normal"


func get_overall_condition_label() -> String:
	if not active_conditions.is_empty():
		return "Impaired (%d)" % active_conditions.size()
	for rs in region_states.values():
		if String(rs.get("state", "normal")) != "normal":
			return "Strained"
	return "Steady"


func to_dict() -> Dictionary:
	return {
		"definition_id": String(definition_id),
		"anatomy_version": anatomy_version,
		"region_states": region_states.duplicate(true),
		"organ_states": organ_states.duplicate(true),
		"active_conditions": active_conditions.duplicate(),
		"installed_modifications": installed_modifications.duplicate(),
		"applied_traits": applied_traits.duplicate(),
		"discovery_tier": discovery_tier,
		"defeat_cause": defeat_cause,
		"causal_defeat_nodes": causal_defeat_nodes.duplicate(),
	}


static func from_dict(d: Dictionary, fallback_def: AnatomyDefinition = null) -> AnatomyState:
	var def_id := StringName(String(d.get("definition_id", "anatomy_humanoid")))
	var def := ContentRegistry.get_anatomy(def_id) if ContentRegistry.get_anatomy(def_id) != null else fallback_def
	var st := create_from_definition(def) if def != null else AnatomyState.new()
	st.definition_id = def_id
	st.anatomy_version = int(d.get("anatomy_version", st.anatomy_version))
	var saved_regs: Dictionary = d.get("region_states", {})
	for rid in saved_regs.keys():
		var sr: Dictionary = saved_regs[rid]
		if st.region_states.has(rid):
			for k in ["integrity", "max_integrity", "state", "cut_armor", "pierce_armor", "blunt_armor"]:
				if sr.has(k):
					st.region_states[rid][k] = sr[k]
		else:
			st.region_states[rid] = sr.duplicate(true)
	var saved_orgs: Dictionary = d.get("organ_states", {})
	for oid in saved_orgs.keys():
		var so: Dictionary = saved_orgs[oid]
		if st.organ_states.has(oid):
			for k in ["integrity", "max_integrity", "state"]:
				if so.has(k):
					st.organ_states[oid][k] = so[k]
		else:
			st.organ_states[oid] = so.duplicate(true)
	for c in (d.get("active_conditions", []) as Array):
		var cs := String(c)
		if not st.active_conditions.has(cs):
			st.active_conditions.append(cs)
	for m in (d.get("installed_modifications", []) as Array):
		st.installed_modifications.append(String(m))
	for tr in (d.get("applied_traits", []) as Array):
		st.applied_traits.append(String(tr))
	st.discovery_tier = String(d.get("discovery_tier", "uninspected"))
	st.defeat_cause = String(d.get("defeat_cause", ""))
	for cn in (d.get("causal_defeat_nodes", []) as Array):
		st.causal_defeat_nodes.append(String(cn))
	return st
