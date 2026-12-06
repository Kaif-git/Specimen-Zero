class_name CorpseLifecycleService
extends RefCounted

const STAGE_ORDER := ["fresh", "decomposing", "partially_consumed", "hardened", "decayed", "preserved"]


static func create_corpse_from_individual(
	corpse_id: String,
	ind: Dictionary,
	death_day: int,
	death_cause: String,
	grid_pos: Vector2i = Vector2i(-1, -1)
) -> Dictionary:
	var sp_id := String(ind.get("species_id", "spore_crawler"))
	var sp := ContentRegistry.get_species_ecology(StringName(sp_id))
	var cp := ContentRegistry.get_corpse_profile_for_species(StringName(sp_id))
	var yield_mult := HabitatSuitabilityService.get_material_yield_mult(ind)

	var org_max := cp.max_organic_units if cp != null else (sp.corpse_organic_units if sp != null else 10)
	var mat_id := cp.material_id if cp != null else (sp.corpse_material_id if sp != null else "fungal_tissue")
	var mat_max := roundi(float(cp.max_material_units if cp != null else (sp.corpse_material_units if sp != null else 3)) * yield_mult)
	var st_id := cp.structural_id if cp != null else ""
	var st_max := cp.max_structural_units if cp != null else 0

	return {
		"corpse_id": corpse_id,
		"individual_id": String(ind.get("individual_id", "")),
		"species_id": sp_id,
		"species_name": sp.display_name if sp != null else sp_id.replace("_", " ").capitalize(),
		"room_id": String(ind.get("room_id", "")),
		"grid_pos": [grid_pos.x, grid_pos.y],
		"death_day": death_day,
		"death_cause": death_cause if death_cause != "" else "unknown",
		"corpse_stage": "fresh",
		"organic_remaining": org_max,
		"organic_max": org_max,
		"material_id": mat_id,
		"material_label": cp.material_label if cp != null else mat_id.replace("_", " ").capitalize(),
		"material_remaining": mat_max,
		"material_max": mat_max,
		"structural_id": st_id,
		"structural_remaining": st_max,
		"structural_max": st_max,
		"preserved": false,
		"scavenged_count": 0,
		"harvested_material": false,
		"harvested_structural": false,
		"mutation_ids": (ind.get("mutation_ids", []) as Array).duplicate(),
		"anatomy_dict": (ind.get("anatomy_dict", {}) as Dictionary).duplicate(true),
		"last_simulated_day": death_day,
	}


static func advance_corpse_day(corpse: Dictionary, world_day: int, room_events: Array[String]) -> void:
	if corpse.is_empty():
		return
	if String(corpse.get("corpse_stage", "fresh")) == "decayed":
		corpse["last_simulated_day"] = world_day
		return
	if bool(corpse.get("preserved", false)):
		corpse["corpse_stage"] = "preserved"
		corpse["last_simulated_day"] = world_day
		return

	var sp_id := String(corpse.get("species_id", ""))
	var sp := ContentRegistry.get_species_ecology(StringName(sp_id))
	if sp != null and sp.category == &"mechanical":
		corpse["last_simulated_day"] = world_day
		return

	var cp := ContentRegistry.get_corpse_profile_for_species(StringName(sp_id))
	var age := maxi(0, world_day - int(corpse.get("death_day", world_day)))
	var d_decomp := cp.days_to_decomposing if cp != null else 2
	var d_hard := cp.days_to_hardened if cp != null else 8
	var d_decayed := cp.days_to_decayed if cp != null else 18
	var decay_org := cp.passive_organic_decay_per_day if cp != null else 0.4

	var cur_org := float(corpse.get("organic_remaining", 0))
	if cur_org > 0.0:
		cur_org = maxf(0.0, cur_org - decay_org)
		corpse["organic_remaining"] = int(floorf(cur_org + 0.49))

	var old_stage := String(corpse.get("corpse_stage", "fresh"))
	var new_stage := old_stage
	if age >= d_decayed or (int(corpse.get("organic_remaining", 0)) <= 0 and int(corpse.get("material_remaining", 0)) <= 0 and int(corpse.get("structural_remaining", 0)) <= 0):
		new_stage = "decayed"
	elif age >= d_hard:
		new_stage = "hardened"
	elif int(corpse.get("scavenged_count", 0)) > 0 and age >= d_decomp:
		new_stage = "partially_consumed"
	elif age >= d_decomp:
		new_stage = "decomposing"

	if new_stage != old_stage:
		corpse["corpse_stage"] = new_stage
		var sp_name := String(corpse.get("species_name", sp_id))
		if new_stage == "decomposing" or new_stage == "partially_consumed":
			var m_rem := int(corpse.get("material_remaining", 0))
			if m_rem > 1:
				corpse["material_remaining"] = m_rem - 1
		elif new_stage == "hardened":
			corpse["organic_remaining"] = mini(int(corpse.get("organic_remaining", 0)), 1)
			room_events.append("%s remains dried into hardened remnant." % sp_name)
		elif new_stage == "decayed":
			corpse["organic_remaining"] = 0
			corpse["material_remaining"] = 0
			room_events.append("%s remains decayed completely." % sp_name)
	corpse["last_simulated_day"] = world_day


static func scavenge_corpse(corpse: Dictionary, amount: int) -> int:
	if corpse.is_empty() or bool(corpse.get("preserved", false)):
		return 0
	var avail := int(corpse.get("organic_remaining", 0))
	if avail <= 0:
		return 0
	var eaten := mini(avail, maxi(1, amount))
	corpse["organic_remaining"] = avail - eaten
	corpse["scavenged_count"] = int(corpse.get("scavenged_count", 0)) + 1
	if String(corpse.get("corpse_stage", "fresh")) in ["fresh", "decomposing"]:
		corpse["corpse_stage"] = "partially_consumed"
	if int(corpse["organic_remaining"]) <= 0 and int(corpse.get("material_remaining", 0)) > 1:
		corpse["material_remaining"] = maxi(1, int(corpse.get("material_remaining", 0)) - 1)
	return eaten


static func harvest_material(corpse: Dictionary, extract_structural: bool = false) -> Dictionary:
	if corpse.is_empty():
		return {"ok": false, "reason": "No remains present."}
	if String(corpse.get("corpse_stage", "fresh")) == "decayed":
		return {"ok": false, "reason": "Remains have completely decayed."}
	if extract_structural:
		var st_id := String(corpse.get("structural_id", ""))
		var st_rem := int(corpse.get("structural_remaining", 0))
		if bool(corpse.get("harvested_structural", false)) or st_id == "" or st_rem <= 0:
			return {"ok": false, "reason": "No recoverable structural plates/parts remain."}
		corpse["structural_remaining"] = 0
		corpse["harvested_structural"] = true
		return {"ok": true, "item_id": st_id, "qty": st_rem}
	else:
		var mat_id := String(corpse.get("material_id", "fungal_tissue"))
		var mat_rem := int(corpse.get("material_remaining", 0))
		if bool(corpse.get("harvested_material", false)) or mat_rem <= 0:
			return {"ok": false, "reason": "Recoverable tissue already harvested or decayed."}
		corpse["material_remaining"] = 0
		corpse["harvested_material"] = true
		return {"ok": true, "item_id": mat_id, "qty": mat_rem}


static func get_stage_label(stage: String) -> String:
	match stage:
		"fresh": return "Fresh"
		"decomposing": return "Decomposing"
		"partially_consumed": return "Partially Consumed"
		"hardened": return "Hardened Remnant"
		"decayed": return "Consumed / Decayed"
		"preserved": return "Preserved"
	return stage.capitalize()


static func format_inspection_text(corpse: Dictionary) -> String:
	var sp := String(corpse.get("species_name", "Organism"))
	var iid := String(corpse.get("individual_id", "Unknown"))
	var stage := get_stage_label(String(corpse.get("corpse_stage", "fresh")))
	var cause := String(corpse.get("death_cause", "unknown"))
	var org := int(corpse.get("organic_remaining", 0))
	var org_mx := maxi(1, int(corpse.get("organic_max", 1)))
	var mat := int(corpse.get("material_remaining", 0))
	var mat_mx := maxi(1, int(corpse.get("material_max", 1)))
	var mat_lbl := String(corpse.get("material_label", "Material"))
	var muts: Array = corpse.get("mutation_ids", [])
	var mut_names: Array[String] = []
	for m in muts:
		var md := ContentRegistry.get_eco_mutation(StringName(String(m)))
		mut_names.append(md.display_name if md != null else String(m))
	var lines: Array[String] = [
		"Remains of %s (%s) — %s" % [sp, iid, stage],
		"Cause of Death: %s (Day %d)" % [cause, int(corpse.get("death_day", 0))],
		"Organic Matter: %d%% | %s: %d/%d | Preserved: %s" % [
			roundi(float(org) / float(org_mx) * 100.0),
			mat_lbl, mat, mat_mx,
			"Yes" if bool(corpse.get("preserved", false)) else "No"
		],
	]
	if int(corpse.get("scavenged_count", 0)) > 0:
		lines.append("Scavenger Activity: %d feeding trace(s)" % int(corpse.get("scavenged_count", 0)))
	if not mut_names.is_empty():
		lines.append("Known Mutations: %s" % ", ".join(mut_names))
	return "\n".join(lines)
