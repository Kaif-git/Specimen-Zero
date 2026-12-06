class_name SurvivalResolver
extends RefCounted

## Phase 1: Single authoritative evaluator for operational state & species-specific
## survival rules. Distinguishes active, impaired, incapacitated, inactive,
## and dead/destroyed cleanly without arbitrary universal organs or HP fallbacks.


static func evaluate_survival(actor: Actor) -> Dictionary:
	if actor == null:
		return _make_result("dead", false, true, "Entity missing", [], [])
	if actor.anatomy_state == null:
		var is_dead_hp := actor.is_dead or actor.current_hp <= 0
		var cat := actor.data.get_resolved_category() if actor.data != null else &"biological"
		var fail_st := "destroyed" if cat == &"mechanical" else "dead"
		return _make_result(fail_st if is_dead_hp else "active", not is_dead_hp, is_dead_hp, "Structural collapse" if is_dead_hp else "", [], [])

	var anat := actor.anatomy_state
	var def := ContentRegistry.get_anatomy(anat.definition_id)
	var is_mech := (def != null and def.tissue_type == &"mechanical") or (actor.data != null and actor.data.get_resolved_category() == &"mechanical")
	var caps := AnatomyCapabilityService.evaluate_actor_capabilities(actor)

	# 1) Authoritative survival rule check
	var rule_res := evaluate_anatomy_survival(anat, def)
	if bool(rule_res.get("failed", false)):
		var term_state := "destroyed" if is_mech else "dead"
		return _make_result(
			term_state,
			false,
			true,
			String(rule_res.get("cause", "Survival dependency failed")),
			rule_res.get("failed_nodes", []),
			rule_res.get("failed_rules", [])
		)

	# 2) Separate non-lethal inactive / incapacitated vs impaired vs active
	if actor.has_status("disabled") or actor.has_status("inactive"):
		return _make_result("inactive", true, false, "Suspended / unpowered stasis", [], [])

	var can_move := bool(caps.get("can_move", true))
	var blind := bool(caps.get("blind", false))
	var force_mult := float(caps.get("melee_force_mult", 1.0))
	var spec_dis := bool(caps.get("special_attack_disabled", false))
	var critical_warnings: Array[String] = []
	for sys_e in FunctionalSystemResolver.evaluate_systems_for_state(anat, def):
		if String(sys_e.get("status", "nominal")) in ["critical", "failed"]:
			critical_warnings.append("%s (%s)" % [String(sys_e["display_name"]), String(sys_e["status"]).capitalize()])

	if not can_move and (is_mech or force_mult <= 0.45):
		return _make_result(
			"inactive" if is_mech else "incapacitated",
			true,
			false,
			"Locomotion actuators destroyed; unit immobilized but core intact" if is_mech else "Locomotion & strike capacity collapsed; organism incapacitated",
			[],
			[],
			critical_warnings
		)
	if not can_move or blind or (spec_dis and force_mult < 0.70):
		var inc_cause := "Immobilized" if not can_move else ("Sensory blinded" if blind else "Weapon/capability disabled")
		return _make_result("incapacitated", true, false, inc_cause, [], [], critical_warnings)

	var body_st := anat.get_overall_body_status(def)
	var btier := String(body_st.get("tier", "operational"))
	if btier != "operational" or not anat.active_conditions.is_empty() or not anat.injuries.is_empty():
		return _make_result("impaired", true, false, String(body_st.get("cause", "Localized trauma")), [], [], critical_warnings)

	return _make_result("active", true, false, "All systems nominal", [], [])


static func evaluate_anatomy_survival(anat: AnatomyState, def: AnatomyDefinition = null) -> Dictionary:
	if anat == null:
		return {"failed": false, "failed_nodes": [], "failed_rules": [], "cause": "", "critical_vitals": 0}
	if def == null:
		def = ContentRegistry.get_anatomy(anat.definition_id)

	var failed_nodes: Array[String] = []
	var failed_rules: Array[String] = []
	var cause := ""
	var critical_count := 0

	# Explicit custom survival rules if authored on AnatomyDefinition
	if def != null and not def.survival_rules.is_empty():
		for r in def.survival_rules:
			if not (r is Dictionary):
				continue
			var rd: Dictionary = r
			var rtype := String(rd.get("rule_type", "any_critical_node"))
			var nids: Array = rd.get("node_ids", [])
			var thresh := float(rd.get("threshold", 0.35))
			var hit_fail := false
			var local_broken: Array[String] = []
			for nid_v in nids:
				var nid := String(nid_v)
				var nd := _get_node(anat, nid)
				if nd.is_empty():
					continue
				var cur := int(nd.get("integrity", 1))
				var mx := maxi(1, int(nd.get("max_integrity", 1)))
				var st := String(nd.get("state", "normal"))
				if cur <= 0 or st in ["destroyed", "disabled"]:
					local_broken.append(String(nd.get("display_name", nid)))
				elif float(cur) / float(mx) <= 0.25:
					critical_count += 1
			if rtype == "any_critical_node" and not local_broken.is_empty():
				hit_fail = true
			elif rtype == "all_nodes_zero" and not nids.is_empty() and local_broken.size() >= nids.size():
				hit_fail = true
			elif rtype == "quorum_fraction" and not nids.is_empty() and (float(local_broken.size()) / float(nids.size())) >= thresh:
				hit_fail = true
			if hit_fail:
				failed_rules.append(String(rd.get("rule_id", "survival_rule")))
				for bn in local_broken:
					if not failed_nodes.has(bn):
						failed_nodes.append(bn)
				if cause == "":
					cause = String(rd.get("failure_explanation", "Survival dependency failed (%s)" % ", ".join(local_broken)))
		return {
			"failed": not failed_rules.is_empty(),
			"failed_nodes": failed_nodes,
			"failed_rules": failed_rules,
			"cause": cause,
			"critical_vitals": critical_count,
		}

	# Default data-driven evaluation from AnatomyDefinition.survival_mode + vital_node_ids
	var mode := def.survival_mode if def != null else &"vital_organ_or_pool"
	var vital_ids: Array[String] = []
	if def != null:
		for vn in def.vital_node_ids:
			var vns := String(vn)
			if anat.region_states.has(vns) or anat.organ_states.has(vns):
				vital_ids.append(vns)
	# Also include any organ or region explicitly marked is_vital
	for rid in anat.region_states.keys():
		if bool(anat.region_states[rid].get("is_vital", false)) and not vital_ids.has(rid):
			vital_ids.append(rid)
	for oid in anat.organ_states.keys():
		if bool(anat.organ_states[oid].get("is_vital", false)) and not vital_ids.has(oid):
			vital_ids.append(oid)

	for vid in vital_ids:
		var nd := _get_node(anat, vid)
		if nd.is_empty():
			continue
		var cur := int(nd.get("integrity", 1))
		var st := String(nd.get("state", "normal"))
		if cur <= 0 or st in ["destroyed", "disabled"]:
			failed_nodes.append(String(nd.get("display_name", vid)))
		elif st == "critical":
			critical_count += 1

	var triggered := false
	if mode == &"distributed_network" and not vital_ids.is_empty():
		var thresh := clampf(def.distributed_collapse_threshold if def != null else 0.35, 0.25, 0.95)
		if float(failed_nodes.size()) / float(vital_ids.size()) >= thresh:
			triggered = true
			failed_rules.append("distributed_network_collapse")
			cause = "%s network collapsed (%s)" % [def.display_name if def != null else "Organism", ", ".join(failed_nodes)]
	elif mode == &"chassis_power_core":
		# Mechanical units fail ONLY when core power or control logic breaks — losing outer chassis alone without core breach OR losing thrusters alone does NOT destroy the unit.
		for vid in vital_ids:
			var nd := _get_node(anat, vid)
			var grp := String(nd.get("structural_group", ""))
			if grp == "protection":
				continue
			if int(nd.get("integrity", 1)) <= 0 or String(nd.get("state", "normal")) in ["destroyed", "disabled"]:
				triggered = true
				failed_rules.append("chassis_power_control_failure")
				cause = "Critical machine dependency failed: %s" % String(nd.get("display_name", vid))
				break
		if not triggered and not failed_nodes.is_empty():
			# Only outer chassis was in vital_ids AND nothing else? Fallback if all vital_ids failed
			if failed_nodes.size() >= vital_ids.size():
				triggered = true
				failed_rules.append("chassis_total_destruction")
				cause = "Total chassis structural failure (%s)" % ", ".join(failed_nodes)
	else:
		if not failed_nodes.is_empty():
			triggered = true
			failed_rules.append("vital_dependency_failure")
			cause = "%s collapsed" % failed_nodes[0]

	# Biological uncontrolled hemorrhage OR multi-region traumatic shock collapse
	var bleed_rate := anat.get_total_bleed_rate()
	if not triggered and (def == null or def.bleed_capable):
		if bleed_rate >= 3 and anat.organ_states.has("circulatory_core") and float(anat.organ_states["circulatory_core"].get("integrity", 40)) <= 6.0:
			triggered = true
			failed_nodes.append("Circulatory Core")
			failed_rules.append("exsanguination")
			cause = "Severe hemorrhage overwhelmed Circulatory Core"
		elif mode == &"vital_organ_or_pool":
			var severe_fail_cnt := 0
			var wrecked_names: Array[String] = []
			for rid in anat.region_states.keys():
				var rsd: Dictionary = anat.region_states[rid]
				if bool(rsd.get("rolls_up_to_parent", false)):
					continue
				if String(rsd.get("state", "normal")) in ["critical", "destroyed", "disabled"]:
					severe_fail_cnt += 1
					wrecked_names.append(String(rsd.get("display_name", rid)))
			if severe_fail_cnt >= 3:
				triggered = true
				failed_nodes.append("Circulatory / Neural Shock")
				failed_rules.append("multi_region_trauma_shock")
				cause = "Cumulative catastrophic trauma (%s)" % ", ".join(wrecked_names.slice(0, 3))

	return {
		"failed": triggered,
		"failed_nodes": failed_nodes,
		"failed_rules": failed_rules,
		"cause": cause,
		"critical_vitals": critical_count,
	}


static func _get_node(anat: AnatomyState, nid: String) -> Dictionary:
	if anat.region_states.has(nid):
		return anat.region_states[nid]
	if anat.organ_states.has(nid):
		return anat.organ_states[nid]
	return {}


static func _make_result(op_state: String, is_alive: bool, is_defeated: bool, cause_str: String, f_nodes: Array, f_rules: Array, warnings: Array[String] = []) -> Dictionary:
	return {
		"operational_state": op_state,
		"alive": is_alive,
		"defeated": is_defeated,
		"cause": cause_str,
		"failed_nodes": f_nodes.duplicate(),
		"failed_rules": f_rules.duplicate(),
		"warnings": warnings,
	}
