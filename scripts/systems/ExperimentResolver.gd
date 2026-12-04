class_name ExperimentResolver
extends RefCounted


static func normalize_key(inputs: Dictionary, protocol_id: StringName) -> String:
	var parts: Array[String] = []
	for k in inputs.keys():
		var qty := int(inputs[k])
		if qty > 0:
			parts.append("%s:%d" % [String(k), qty])
	parts.sort()
	return "%s|%s" % [String(protocol_id), "+".join(parts)]


static func build_inputs_map(id_a: String, qty_a: int, id_b: String, qty_b: int) -> Dictionary:
	var out: Dictionary = {}
	if id_a != "" and qty_a > 0:
		out[id_a] = int(out.get(id_a, 0)) + qty_a
	if id_b != "" and qty_b > 0:
		out[id_b] = int(out.get(id_b, 0)) + qty_b
	return out


static func evaluate(
	id_a: String,
	qty_a: int,
	id_b: String,
	qty_b: int,
	protocol_id: StringName,
	state: Node
) -> Dictionary:
	ContentRegistry.ensure_loaded()

	if id_a == "" or id_b == "":
		return {"outcome": "INVALID", "status": "incomplete", "message": "Select a specimen or material."}
	if qty_a <= 0 or qty_b <= 0:
		return {"outcome": "INVALID", "status": "invalid_qty", "message": "Not enough secured material."}

	var item_a := ContentRegistry.get_item(StringName(id_a))
	var item_b := ContentRegistry.get_item(StringName(id_b))
	if item_a == null or item_b == null:
		return {"outcome": "INVALID", "status": "unknown_item", "message": "Select a specimen or material."}
	if not item_a.can_be_used_as_experiment_input or not item_b.can_be_used_as_experiment_input:
		return {
			"outcome": "INVALID",
			"status": "disallowed_input",
			"message": "Archive Tablet and currency items cannot be placed in laboratory experiment slots.",
		}

	var proto := ContentRegistry.get_protocol(protocol_id)
	if proto == null or not state.has_protocol(String(protocol_id)):
		return {"outcome": "INVALID", "status": "locked_protocol", "message": "This laboratory method has not been developed."}
	if proto.required_equipment_id != &"" and not state.has_lab_equipment(String(proto.required_equipment_id)):
		return {"outcome": "INVALID", "status": "locked_equipment", "message": "This laboratory method has not been developed."}

	var provided := build_inputs_map(id_a, qty_a, id_b, qty_b)
	for req_id in provided.keys():
		if state.get_secured_quantity(String(req_id)) < int(provided[req_id]):
			return {"outcome": "INVALID", "status": "insufficient", "message": "Not enough secured material."}

	var norm_key := normalize_key(provided, protocol_id)

	# 1. Data-driven rule matching ordered by priority descending
	for rule: ExperimentRuleData in ContentRegistry.get_all_experiment_rules():
		if not _rule_matches_inputs(rule, provided, item_a, item_b, id_a, id_b):
			continue
		if rule.required_protocol_id != &"" and rule.required_protocol_id != protocol_id:
			continue
		if rule.required_equipment_id != &"" and not state.has_lab_equipment(String(rule.required_equipment_id)):
			return {
				"outcome": "INVALID",
				"status": "locked_equipment",
				"key": norm_key,
				"message": "This laboratory method has not been developed.",
			}

		# Prerequisite checks (e.g., Archive Tablet recovered & Core Specimen characterized)
		if rule.prerequisite_tablet and not state.archive_tablets.has("archive_tablet"):
			return {
				"outcome": "OBSERVATION",
				"status": "prerequisite_unmet",
				"key": norm_key,
				"observation_id": "prereq_tablet_" + String(rule.id),
				"message": "Anomalous harmonics detected, but recovered Annex text telemetry is still missing.",
				"consumes": {},
			}
		for req_char_id in rule.prerequisite_characterized_ids:
			var kstate := String(state.get_specimen_stage(String(req_char_id)))
			if kstate != "characterized":
				var citem := ContentRegistry.get_item(req_char_id)
				var cname := citem.display_name if citem != null else String(req_char_id)
				return {
					"outcome": "OBSERVATION",
					"status": "prerequisite_unmet",
					"key": norm_key,
					"observation_id": "prereq_char_" + String(rule.id),
					"message": "%s requires full Characterization before harmonic induction can stabilize." % cname,
					"consumes": {},
				}
		for prereq_r in rule.prerequisite_research_ids:
			if not state.unlocked_recipes.has(String(prereq_r)):
				return {
					"outcome": "OBSERVATION",
					"status": "prerequisite_unmet",
					"key": norm_key,
					"observation_id": "prereq_res_" + String(rule.id),
					"message": "Prior research prerequisites remain incomplete.",
					"consumes": {},
				}

		var rid := String(rule.id)
		if state.unlocked_recipes.has(rid):
			return {
				"outcome": "ALREADY_KNOWN",
				"status": "already_discovered",
				"rule": rule,
				"recipe": rule,
				"key": norm_key,
				"message": "This result is already in the Research Notebook.",
				"consumes": {},
			}

		return {
			"outcome": "DISCOVERY",
			"status": "match",
			"rule": rule,
			"recipe": rule,
			"key": norm_key,
			"message": "A stable result is possible. Review inputs before confirming.",
			"discovery_message": rule.discovery_message,
			"consumes": rule.inputs.duplicate(),
		}

	# 2. Data-driven observation matching from simulation tags + protocol
	for ob: ResearchObservationData in ContentRegistry.get_all_observations():
		if _observation_matches(ob, item_a, item_b, protocol_id):
			return {
				"outcome": "OBSERVATION",
				"status": "observation",
				"observation": ob,
				"observation_id": String(ob.id),
				"key": norm_key,
				"message": ob.observation_text,
				"consumes": {},
			}

	return {
		"outcome": "NO_STABLE_RESULT",
		"status": "no_match",
		"key": norm_key,
		"message": "No stable result recorded. Samples returned.",
		"consumes": {},
	}


static func _rule_matches_inputs(
	rule: ExperimentRuleData,
	provided: Dictionary,
	item_a: ItemData,
	item_b: ItemData,
	id_a: String,
	id_b: String
) -> bool:
	if not rule.inputs.is_empty():
		if rule.inputs.size() != provided.size():
			return false
		for k in rule.inputs.keys():
			if int(provided.get(String(k), 0)) != int(rule.inputs[k]):
				return false
	else:
		# Tag-based rule support (for future extensibility)
		for ftag in rule.forbidden_tags:
			if item_a.simulation_tags.has(ftag) or item_b.simulation_tags.has(ftag):
				return false
		var ab_ok := _item_has_all(item_a, rule.input_a_tags) and _item_has_all(item_b, rule.input_b_tags)
		var ba_ok := (not rule.order_sensitive) and _item_has_all(item_b, rule.input_a_tags) and _item_has_all(item_a, rule.input_b_tags)
		if not ab_ok and not ba_ok:
			return false
	if rule.order_sensitive and not rule.inputs.is_empty():
		var keys := rule.inputs.keys()
		if keys.size() >= 1 and String(keys[0]) != id_a:
			return false
		if keys.size() >= 2 and String(keys[1]) != id_b:
			return false
	return true


static func _item_has_all(item: ItemData, tags: Array[StringName]) -> bool:
	for t in tags:
		if not item.simulation_tags.has(t):
			return false
	return true


static func _observation_matches(
	ob: ResearchObservationData,
	item_a: ItemData,
	item_b: ItemData,
	protocol_id: StringName
) -> bool:
	if ob.required_protocol_id != &"" and ob.required_protocol_id != protocol_id:
		return false
	if ob.excluded_protocol_id != &"" and ob.excluded_protocol_id == protocol_id:
		return false
	if ob.require_both_have_tag != &"":
		if not item_a.simulation_tags.has(ob.require_both_have_tag) or not item_b.simulation_tags.has(ob.require_both_have_tag):
			return false
	if ob.require_any_has_tag != &"":
		if not item_a.simulation_tags.has(ob.require_any_has_tag) and not item_b.simulation_tags.has(ob.require_any_has_tag):
			return false
	if ob.require_pair_tags.size() == 2:
		var t0 := ob.require_pair_tags[0]
		var t1 := ob.require_pair_tags[1]
		var pair1 := item_a.simulation_tags.has(t0) and item_b.simulation_tags.has(t1)
		var pair2 := item_b.simulation_tags.has(t0) and item_a.simulation_tags.has(t1)
		if not pair1 and not pair2:
			return false
	return true
