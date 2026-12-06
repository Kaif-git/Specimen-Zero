class_name AnatomyState
extends RefCounted

var definition_id: StringName = &"anatomy_humanoid"
var anatomy_version: int = 1
var region_states: Dictionary = {} # region_id (String) -> {"display_name", "integrity", "max_integrity", "state", "is_vital", ...}
var organ_states: Dictionary = {} # organ_id (String) -> {"display_name", "region_id", "integrity", "max_integrity", "state", "is_vital", ...}
var active_conditions: Array[String] = [] # active functional impairment condition IDs
var injuries: Array[Dictionary] = [] # structured v1.3 InjuryInstances: id, title, region_id, region_name, category, severity, damage_type, bleeding, bleed_rate, tick_interval, turns_remaining, stabilized, treated, circulatory_burden_pct, stamina_recovery_penalty, effects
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
	var vital_set: Dictionary = {}
	for vn in def.vital_node_ids:
		vital_set[String(vn)] = true
	for reg: BodyRegionDefinition in def.body_regions:
		if reg == null or reg.id == &"":
			continue
		var rid := String(reg.id)
		var caps: Array[String] = []
		for c in reg.linked_capabilities:
			caps.append(String(c))
		var reg_vital := reg.is_vital or vital_set.has(rid)
		st.region_states[rid] = {
			"id": rid,
			"display_name": reg.display_name,
			"parent_region_id": String(reg.parent_region_id),
			"rolls_up_to_parent": reg.rolls_up_to_parent,
			"node_type": String(reg.node_type),
			"functional_role": reg.functional_role,
			"diagram_pos": reg.diagram_pos,
			"diagram_size": reg.diagram_size,
			"is_vital": reg_vital,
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
			"material_profile_id": String(reg.material_profile_id),
			"redundancy_group": String(reg.redundancy_group),
			"damage_transfer_links": reg.damage_transfer_links.duplicate(true),
			"can_be_mutated": reg.can_be_mutated,
		}
	for org: OrganDefinition in def.organ_definitions:
		if org == null or org.id == &"":
			continue
		var oid := String(org.id)
		var org_vital := org.is_vital or vital_set.has(oid)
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
			"is_vital": org_vital,
			"effect_id": String(org.impairment_effect_id),
			"clue_text": org.clue_text,
			"inspection_description": org.inspection_description,
		}
	return st


func get_region(region_id: String) -> Dictionary:
	return region_states.get(region_id, {})


static func state_rank(state: String) -> int:
	match state:
		"strained": return 1
		"impaired": return 2
		"severely_impaired": return 3
		"critical": return 4
		"disabled": return 5
		"destroyed": return 6
	return 0


## Child segments belong to a limb: if the limb itself is wrecked, its segments
## are not "fine". Returns the worst state along the parent chain so displays
## (diagram, inspect card) cannot show a critical leg with healthy sub-parts.
func get_inherited_region_state(region_id: String) -> Dictionary:
	var rs := get_region(region_id)
	if rs.is_empty():
		return {"state": "normal", "inherited": false, "source_id": "", "source_name": ""}
	var worst := String(rs.get("state", "normal"))
	var source_id := ""
	var source_name := ""
	var pid := String(rs.get("parent_region_id", ""))
	var guard := 0
	while pid != "" and guard < 8:
		guard += 1
		if not region_states.has(pid):
			break
		var prs: Dictionary = region_states[pid]
		var pst := String(prs.get("state", "normal"))
		if state_rank(pst) > state_rank(worst):
			worst = pst
			source_id = pid
			source_name = String(prs.get("display_name", pid))
		pid = String(prs.get("parent_region_id", ""))
	return {
		"state": worst,
		"inherited": source_id != "",
		"source_id": source_id,
		"source_name": source_name,
	}


func damage_region(region_id: String, amount: int, dmg_type: StringName = &"blunt", armor_penetrated: bool = false, is_bleed_capable: bool = true) -> Dictionary:
	if amount <= 0 or not region_states.has(region_id):
		return {"changed": false, "injury_added": {}, "vital_failed": false}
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
	if new_state in ["impaired", "severely_impaired", "critical", "disabled", "destroyed"]:
		var cid := String(rs.get("impairment_condition_id", ""))
		if cid != "" and not active_conditions.has(cid):
			active_conditions.append(cid)
			cond_triggered = cid

	# Propagate partial impact ONLY to organs directly housed inside this exact region (or parent host region)
	var parent_id := String(rs.get("parent_region_id", ""))
	var organ_changed: Array[String] = []
	var vital_impacted: Array[String] = []
	for oid in organ_states.keys():
		var org: Dictionary = organ_states[oid]
		var org_reg := String(org.get("region_id", ""))
		var mult := 0.0
		if org_reg == region_id:
			mult = 0.72 if armor_penetrated else 0.55
		elif parent_id != "" and org_reg == parent_id:
			mult = 0.35 if armor_penetrated else 0.22
		if mult <= 0.0:
			continue
		var o_max := int(org.get("max_integrity", 25))
		var o_old := int(org.get("integrity", o_max))
		var o_dmg := maxi(1, int(round(float(amount) * mult)))
		var o_new := maxi(0, o_old - o_dmg)
		org["integrity"] = o_new
		var o_ratio := float(o_new) / float(maxi(1, o_max))
		var o_state := classify_organ_state(o_ratio)
		if bool(org.get("is_vital", false)):
			vital_impacted.append(oid)
		if o_state != String(org.get("state", "normal")):
			org["state"] = o_state
			organ_changed.append(String(org.get("display_name", oid)))
			var eff := String(org.get("effect_id", "inert"))
			if o_state in ["impaired", "critical", "disabled", "destroyed"] and eff != "inert" and eff != "" and not active_conditions.has(eff):
				active_conditions.append(eff)

	# Declared structural transfer ONLY (explicit transfer links + parent damage_transfer_ratio, never sibling overwrite)
	var t_links: Array = rs.get("damage_transfer_links", [])
	for tl_v in t_links:
		if not (tl_v is Dictionary):
			continue
		var tl: Dictionary = tl_v
		var tid := String(tl.get("target_id", ""))
		var ratio_t := float(tl.get("ratio", 0.0))
		if tid == "" or ratio_t <= 0.0:
			continue
		if bool(tl.get("requires_penetration", false)) and not armor_penetrated:
			continue
		var chs: Array = tl.get("channels", [])
		if not chs.is_empty() and not chs.has(String(dmg_type)):
			continue
		var t_amt_l := roundi(float(amount) * ratio_t)
		if t_amt_l <= 0:
			continue
		if region_states.has(tid):
			var trs: Dictionary = region_states[tid]
			var t_max := int(trs.get("max_integrity", 30))
			var t_new := maxi(0, int(trs.get("integrity", t_max)) - t_amt_l)
			trs["integrity"] = t_new
			trs["state"] = classify_state(float(t_new) / float(maxi(1, t_max)))
		elif organ_states.has(tid):
			var torg: Dictionary = organ_states[tid]
			var o_max2 := int(torg.get("max_integrity", 20))
			var o_new2 := maxi(0, int(torg.get("integrity", o_max2)) - t_amt_l)
			torg["integrity"] = o_new2
			torg["state"] = classify_organ_state(float(o_new2) / float(maxi(1, o_max2)))

	var t_ratio := float(rs.get("damage_transfer_ratio", 0.0))
	if t_ratio > 0.0 and parent_id != "" and region_states.has(parent_id):
		var t_amt := maxi(1, roundi(float(amount) * t_ratio))
		var prs: Dictionary = region_states[parent_id]
		var p_max := int(prs.get("max_integrity", 30))
		var p_new := maxi(0, int(prs.get("integrity", p_max)) - t_amt)
		prs["integrity"] = p_new
		prs["state"] = classify_state(float(p_new) / float(maxi(1, p_max)))

	# Create structured injury record when real trauma lands (significant integrity loss or state escalation)
	var injury_added := {}
	if amount >= 4 or new_state != old_state:
		injury_added = record_trauma_injury(region_id, rs, amount, dmg_type, armor_penetrated, is_bleed_capable)

	return {
		"changed": (new_state != old_state or not organ_changed.is_empty() or not injury_added.is_empty()),
		"region_id": region_id,
		"region_name": String(rs.get("display_name", region_id)),
		"old_state": old_state,
		"new_state": new_state,
		"condition_triggered": cond_triggered,
		"organs_affected": organ_changed,
		"vital_impacted": vital_impacted,
		"injury_added": injury_added,
	}


func record_trauma_injury(region_id: String, rs: Dictionary, dmg_amount: int, dmg_type: StringName, penetrated: bool, bleed_capable: bool) -> Dictionary:
	var rstate := String(rs.get("state", "normal"))
	var rname := String(rs.get("display_name", region_id))
	var sgroup := String(rs.get("structural_group", "core"))
	var max_i := maxi(10, int(rs.get("max_integrity", 30)))
	var load_ratio := float(dmg_amount) / float(max_i)
	var sev := "minor"
	var cat := "temporary"
	if rstate in ["critical", "disabled", "destroyed"] or load_ratio >= 0.72:
		sev = "critical"
		cat = "recoverable"
	elif rstate == "severely_impaired" or load_ratio >= 0.45:
		sev = "severe"
		cat = "recoverable"
	elif rstate == "impaired" or load_ratio >= 0.22:
		sev = "moderate"
		cat = "recoverable"

	var title := "Bruised %s" % rname
	var effect_summary := "Minor strain on %s." % rname
	match String(dmg_type):
		"cut":
			title = "Deep Laceration (%s)" % rname if sev in ["moderate", "severe", "critical"] else "Gashed %s" % rname
		"pierce":
			title = "Puncture Wound (%s)" % rname
		"blunt":
			title = "Fractured %s" % rname if sev in ["severe", "critical"] else "Contused %s" % rname
		"heat":
			title = "Severe Burn (%s)" % rname if sev in ["moderate", "severe", "critical"] else "Scorched %s" % rname
		"electrical":
			title = "Neural Arc Burn (%s)" % rname
		"corrosive":
			title = "Chemical Erosion (%s)" % rname

	if sgroup == "locomotion" or "leg" in region_id or "foot" in region_id or "ankle" in region_id or "knee" in region_id or "thigh" in region_id:
		effect_summary = "Movement delay increased & stride destabilized."
	elif sgroup == "attack" or "arm" in region_id or "hand" in region_id or "wrist" in region_id:
		effect_summary = "Attack force reduced & weapon handling strained."
	elif sgroup == "sensory" or "head" in region_id or "face" in region_id or "eye" in region_id or "optic" in region_id:
		effect_summary = "Sight radius & precision targeting reduced."
	elif sgroup == "respiratory" or "chest" in region_id or "torso" in region_id:
		effect_summary = "Breathing strained & stamina recovery penalized."

	var can_bleed := bleed_capable and bool(rs.get("bleed_susceptible", true)) and (String(dmg_type) in ["cut", "pierce"]) and (penetrated or dmg_amount >= 6)
	var bleed_rate := 0
	var circ_burden := 0
	var stm_pen := 0
	if can_bleed:
		bleed_rate = 2 if sev in ["severe", "critical"] else 1
		circ_burden = 22 if bleed_rate >= 2 else 12
		stm_pen = 3 if bleed_rate >= 2 else 2

	# Upgrade existing unstabilized injury on same region if already present (prevents spam of duplicate entries!)
	for i in range(injuries.size()):
		var ex: Dictionary = injuries[i]
		if String(ex.get("region_id", "")) == region_id and not bool(ex.get("treated", false)):
			var order := {"minor": 1, "moderate": 2, "severe": 3, "critical": 4}
			if int(order.get(sev, 1)) > int(order.get(String(ex.get("severity", "minor")), 1)):
				ex["severity"] = sev
				ex["title"] = title
				ex["category"] = cat
			if can_bleed:
				ex["bleeding"] = true
				ex["bleed_rate"] = maxi(int(ex.get("bleed_rate", 0)), bleed_rate)
				ex["circulatory_burden_pct"] = maxi(int(ex.get("circulatory_burden_pct", 0)), circ_burden)
				ex["stamina_recovery_penalty"] = maxi(int(ex.get("stamina_recovery_penalty", 0)), stm_pen)
				ex["stabilized"] = false
			ex["turns_remaining"] = 4 if cat == "temporary" else -1
			return ex

	var rec := {
		"id": "inj_%s_%d" % [region_id, injuries.size() + 1],
		"title": title,
		"region_id": region_id,
		"region_name": rname,
		"category": cat,
		"severity": sev,
		"damage_type": String(dmg_type),
		"effect_summary": effect_summary,
		"turns_remaining": 4 if cat == "temporary" else -1,
		"stabilized": not can_bleed,
		"treated": false,
		"bleeding": can_bleed,
		"bleed_rate": bleed_rate,
		"tick_interval": 100,
		"worsen_counter": 0,
		"circulatory_burden_pct": circ_burden,
		"stamina_recovery_penalty": stm_pen,
	}
	injuries.append(rec)
	return rec


func apply_circulatory_bleed_burden(amount: int) -> Dictionary:
	if amount <= 0:
		return {"vital_failed": false, "vital_name": ""}
	if organ_states.has("circulatory_core"):
		var org: Dictionary = organ_states["circulatory_core"]
		var o_max := int(org.get("max_integrity", 42))
		var o_old := int(org.get("integrity", o_max))
		var o_new := maxi(0, o_old - amount)
		org["integrity"] = o_new
		var o_state := classify_organ_state(float(o_new) / float(maxi(1, o_max)))
		org["state"] = o_state
		if o_state in ["impaired", "critical", "disabled", "destroyed"] and not active_conditions.has("circulatory_impairment"):
			active_conditions.append("circulatory_impairment")
		if o_new <= 0:
			defeat_cause = "Untreated blood loss collapsed Circulatory Core"
			causal_defeat_nodes.append("Circulatory Core")
			return {"vital_failed": true, "vital_name": "Circulatory Core", "remaining": 0, "max": o_max}
		return {"vital_failed": false, "vital_name": "Circulatory Core", "remaining": o_new, "max": o_max}
	return {"vital_failed": false, "vital_name": ""}


func get_total_bleed_rate() -> int:
	var total := 0
	for inj in injuries:
		if bool(inj.get("bleeding", false)) and not bool(inj.get("stabilized", false)):
			total += maxi(1, int(inj.get("bleed_rate", 1)))
	return total


func get_circulatory_stamina_penalty() -> int:
	var pen := 0
	for inj in injuries:
		if bool(inj.get("bleeding", false)) and not bool(inj.get("stabilized", false)):
			pen += int(inj.get("stamina_recovery_penalty", 2))
	return pen


func stabilize_active_bleeds(max_rate_reduce: int = 3) -> int:
	var fixed := 0
	for inj in injuries:
		if bool(inj.get("bleeding", false)) and not bool(inj.get("stabilized", false)):
			var br := int(inj.get("bleed_rate", 1))
			if br <= max_rate_reduce:
				inj["bleeding"] = false
				inj["stabilized"] = true
				inj["circulatory_burden_pct"] = 0
				inj["stamina_recovery_penalty"] = 0
			else:
				inj["bleed_rate"] = br - max_rate_reduce
				inj["circulatory_burden_pct"] = maxi(5, int(inj.get("circulatory_burden_pct", 12)) - 8)
			fixed += 1
	return fixed


func treat_injuries_and_restore(integrity_gain: int = 12, stabilize_vitals: bool = true) -> Dictionary:
	var restored_regions: Array[String] = []
	var resolved_injuries := 0
	var target_rids: Array[String] = []
	for rid in region_states.keys():
		var rs: Dictionary = region_states[rid]
		var cur := int(rs.get("integrity", 0))
		var mx := int(rs.get("max_integrity", 30))
		if cur < mx:
			target_rids.append(rid)
	target_rids.sort_custom(func(a: String, b: String) -> bool:
		var ra := float(region_states[a].get("integrity", 0)) / float(maxi(1, int(region_states[a].get("max_integrity", 1))))
		var rb := float(region_states[b].get("integrity", 0)) / float(maxi(1, int(region_states[b].get("max_integrity", 1))))
		return ra < rb
	)
	var cap := mini(3, target_rids.size())
	for idx in range(cap):
		var rid := target_rids[idx]
		var rs: Dictionary = region_states[rid]
		var mx := int(rs.get("max_integrity", 30))
		var n_int := mini(mx, int(rs.get("integrity", mx)) + integrity_gain)
		rs["integrity"] = n_int
		rs["state"] = classify_state(float(n_int) / float(maxi(1, mx)))
		restored_regions.append(String(rs.get("display_name", rid)))

	if stabilize_vitals:
		for oid in organ_states.keys():
			var org: Dictionary = organ_states[oid]
			var omx := int(org.get("max_integrity", 30))
			var ocur := int(org.get("integrity", omx))
			if ocur < omx:
				var on := mini(omx, ocur + maxi(6, roundi(float(integrity_gain) * 0.7)))
				org["integrity"] = on
				org["state"] = classify_organ_state(float(on) / float(maxi(1, omx)))

	var keep_inj: Array[Dictionary] = []
	for inj in injuries:
		inj["bleeding"] = false
		inj["stabilized"] = true
		inj["treated"] = true
		var rid := String(inj.get("region_id", ""))
		var reg_ok := true
		if region_states.has(rid):
			var st_s := String(region_states[rid].get("state", "normal"))
			if st_s in ["impaired", "severely_impaired", "critical", "disabled", "destroyed"]:
				reg_ok = false
		if reg_ok and String(inj.get("category", "recoverable")) != "persistent":
			resolved_injuries += 1
		else:
			keep_inj.append(inj)
	injuries = keep_inj
	_recompute_active_conditions_from_states()
	return {"regions": restored_regions, "resolved_injuries": resolved_injuries}


func tick_temporary_injuries() -> int:
	var expired := 0
	var next_inj: Array[Dictionary] = []
	for inj in injuries:
		var rem := int(inj.get("turns_remaining", -1))
		if String(inj.get("category", "recoverable")) == "temporary" and rem > 0 and not bool(inj.get("bleeding", false)):
			rem -= 1
			inj["turns_remaining"] = rem
			if rem <= 0:
				expired += 1
				continue
		# Untreated bleeding can gradually worsen into deeper circulatory strain
		if bool(inj.get("bleeding", false)) and not bool(inj.get("stabilized", false)):
			var wc := int(inj.get("worsen_counter", 0)) + 1
			inj["worsen_counter"] = wc
			if wc >= 8 and int(inj.get("bleed_rate", 1)) < 3:
				inj["worsen_counter"] = 0
				inj["bleed_rate"] = int(inj.get("bleed_rate", 1)) + 1
				inj["circulatory_burden_pct"] = int(inj.get("circulatory_burden_pct", 12)) + 10
		next_inj.append(inj)
	injuries = next_inj
	return expired


func recover_between_expeditions(recovery_ratio: float = 0.65) -> Dictionary:
	# Sec 5.2: Expedition injuries naturally heal at HQ over campaign downtime; medical bay upgrades boost speed/completeness.
	var healed_count := 0
	var remaining_warnings: Array[String] = []
	for rid in region_states.keys():
		var rs: Dictionary = region_states[rid]
		var mx := int(rs.get("max_integrity", 30))
		var cur := int(rs.get("integrity", mx))
		if cur < mx:
			var gain := maxi(10, roundi(float(mx - cur) * recovery_ratio))
			var nval := mini(mx, cur + gain)
			rs["integrity"] = nval
			rs["state"] = classify_state(float(nval) / float(maxi(1, mx)))
			healed_count += 1
	for oid in organ_states.keys():
		var org: Dictionary = organ_states[oid]
		var omx := int(org.get("max_integrity", 30))
		var ocur := int(org.get("integrity", omx))
		if ocur < omx:
			var ogain := maxi(10, roundi(float(omx - ocur) * maxf(0.85, recovery_ratio)))
			var onval := mini(omx, ocur + ogain)
			org["integrity"] = onval
			org["state"] = classify_organ_state(float(onval) / float(maxi(1, omx)))
	var rem_inj: Array[Dictionary] = []
	for inj in injuries:
		inj["bleeding"] = false
		inj["stabilized"] = true
		if String(inj.get("category", "recoverable")) == "persistent":
			rem_inj.append(inj)
			remaining_warnings.append(String(inj.get("title", "Persistent trauma")))
		elif recovery_ratio < 0.99 and String(inj.get("severity", "minor")) in ["severe", "critical"]:
			inj["severity"] = "moderate"
			inj["treated"] = true
			rem_inj.append(inj)
			remaining_warnings.append(String(inj.get("title", "Lingering injury")))
	injuries = rem_inj
	_recompute_active_conditions_from_states()
	return {"regions_recovered": healed_count, "remaining_injuries": remaining_warnings}


func _recompute_active_conditions_from_states() -> void:
	active_conditions.clear()
	for rs in region_states.values():
		var st_s := String(rs.get("state", "normal"))
		if st_s in ["impaired", "severely_impaired", "critical", "disabled", "destroyed"]:
			var cid := String(rs.get("impairment_condition_id", ""))
			if cid != "" and not active_conditions.has(cid):
				active_conditions.append(cid)
	for org in organ_states.values():
		var os := String(org.get("state", "normal"))
		var eff := String(org.get("effect_id", "inert"))
		if os in ["impaired", "critical", "disabled", "destroyed"] and eff != "inert" and eff != "" and not active_conditions.has(eff):
			active_conditions.append(eff)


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
	injuries.clear()
	defeat_cause = ""
	causal_defeat_nodes.clear()


func has_condition(cond_id: String) -> bool:
	return active_conditions.has(cond_id)


static func classify_state(ratio: float) -> String:
	if ratio <= 0.0:
		return "destroyed"
	if ratio <= 0.20:
		return "critical"
	if ratio <= 0.42:
		return "severely_impaired"
	if ratio <= 0.68:
		return "impaired"
	if ratio <= 0.88:
		return "strained"
	return "normal"


static func classify_organ_state(ratio: float) -> String:
	if ratio <= 0.0:
		return "destroyed"
	if ratio <= 0.25:
		return "critical"
	if ratio <= 0.50:
		return "impaired"
	if ratio <= 0.78:
		return "strained"
	return "normal"


func get_vital_summaries(def: AnatomyDefinition = null) -> Array[Dictionary]:
	if def == null:
		def = ContentRegistry.get_anatomy(definition_id)
	var vital_set: Dictionary = {}
	if def != null:
		for vn in def.vital_node_ids:
			vital_set[String(vn)] = true
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for oid in organ_states.keys():
		var org: Dictionary = organ_states[oid]
		if bool(org.get("is_vital", false)) or vital_set.has(oid):
			seen[oid] = true
			var cur := int(org.get("integrity", 30))
			var mx := maxi(1, int(org.get("max_integrity", 30)))
			var ratio := float(cur) / float(mx)
			out.append({
				"id": oid,
				"display_name": String(org.get("display_name", oid)),
				"integrity": cur,
				"max_integrity": mx,
				"ratio": ratio,
				"state": String(org.get("state", "normal")),
				"functional_role": String(org.get("functional_role", "")),
			})
	for rid in region_states.keys():
		if seen.has(rid):
			continue
		var rs: Dictionary = region_states[rid]
		if bool(rs.get("is_vital", false)) or vital_set.has(rid):
			var cur_r := int(rs.get("integrity", 30))
			var mx_r := maxi(1, int(rs.get("max_integrity", 30)))
			out.append({
				"id": rid,
				"display_name": String(rs.get("display_name", rid)),
				"integrity": cur_r,
				"max_integrity": mx_r,
				"ratio": float(cur_r) / float(mx_r),
				"state": String(rs.get("state", "normal")),
				"functional_role": String(rs.get("functional_role", "")),
			})
	return out


func check_vital_failure(def: AnatomyDefinition = null) -> Dictionary:
	return SurvivalResolver.evaluate_anatomy_survival(self, def)


func get_overall_body_status(def: AnatomyDefinition = null) -> Dictionary:
	var vf := check_vital_failure(def)
	if bool(vf.get("failed", false)):
		return {
			"tier": "dead",
			"label": "Failed / Incapacitated",
			"color_hex": "#e85252",
			"critical_vitals": int(vf.get("critical_vitals", 1)),
			"cause": String(vf.get("cause", "Vital failure")),
		}
	var bleed_rate := get_total_bleed_rate()
	var worst_sev := 0
	var imp_regions := 0
	for rs in region_states.values():
		var s := String(rs.get("state", "normal"))
		if s in ["critical", "disabled", "destroyed"]:
			worst_sev = maxi(worst_sev, 3)
			imp_regions += 1
		elif s == "severely_impaired":
			worst_sev = maxi(worst_sev, 2)
			imp_regions += 1
		elif s == "impaired":
			worst_sev = maxi(worst_sev, 1)
			imp_regions += 1
	var crit_v := int(vf.get("critical_vitals", 0))
	if crit_v > 0 or worst_sev >= 3 or bleed_rate >= 2:
		return {
			"tier": "critical",
			"label": "Critical",
			"color_hex": "#f05848",
			"critical_vitals": crit_v,
			"cause": "Vital or major structural trauma",
		}
	if worst_sev >= 2 or imp_regions >= 2 or bleed_rate >= 1:
		return {
			"tier": "severely_impaired",
			"label": "Severely Impaired",
			"color_hex": "#e89238",
			"critical_vitals": 0,
			"cause": "%d impaired zone(s)" % imp_regions,
		}
	if worst_sev >= 1 or not active_conditions.is_empty() or not injuries.is_empty():
		return {
			"tier": "compromised",
			"label": "Compromised",
			"color_hex": "#e8c452",
			"critical_vitals": 0,
			"cause": "Localized trauma present",
		}
	return {
		"tier": "operational",
		"label": "Operational",
		"color_hex": "#48d888",
		"critical_vitals": 0,
		"cause": "All systems nominal",
	}


func get_overall_condition_label() -> String:
	return String(get_overall_body_status().get("label", "Operational"))


func to_dict() -> Dictionary:
	return {
		"definition_id": String(definition_id),
		"anatomy_version": anatomy_version,
		"region_states": region_states.duplicate(true),
		"organ_states": organ_states.duplicate(true),
		"active_conditions": active_conditions.duplicate(),
		"injuries": injuries.duplicate(true),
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
			for k in ["integrity", "max_integrity", "state", "cut_armor", "pierce_armor", "blunt_armor", "is_vital"]:
				if sr.has(k):
					st.region_states[rid][k] = sr[k]
		else:
			st.region_states[rid] = sr.duplicate(true)
	var saved_orgs: Dictionary = d.get("organ_states", {})
	for oid in saved_orgs.keys():
		var so: Dictionary = saved_orgs[oid]
		if st.organ_states.has(oid):
			for k in ["integrity", "max_integrity", "state", "is_vital"]:
				if so.has(k):
					st.organ_states[oid][k] = so[k]
		else:
			st.organ_states[oid] = so.duplicate(true)
	for c in (d.get("active_conditions", []) as Array):
		var cs := String(c)
		if not st.active_conditions.has(cs):
			st.active_conditions.append(cs)
	for inj in (d.get("injuries", []) as Array):
		if inj is Dictionary:
			st.injuries.append((inj as Dictionary).duplicate(true))
	for m in (d.get("installed_modifications", []) as Array):
		st.installed_modifications.append(String(m))
	for tr in (d.get("applied_traits", []) as Array):
		st.applied_traits.append(String(tr))
	st.discovery_tier = String(d.get("discovery_tier", "uninspected"))
	st.defeat_cause = String(d.get("defeat_cause", ""))
	for cn in (d.get("causal_defeat_nodes", []) as Array):
		st.causal_defeat_nodes.append(String(cn))
	return st
