class_name EnvironmentExposureService
extends RefCounted

## Phase 5: Shared environmental condition/exposure model used symmetrically by
## the player, NPCs, habitat suitability, and HUD hazard inspection UI.

const CHANNEL_INFO := {
	"spores": {"label": "Dense Fungal Spores", "needs": "Respirator / Air Filter"},
	"contamination": {"label": "Surface Contamination", "needs": "Protective Boots / Sealed Suit"},
	"water": {"label": "Flooded Floor", "needs": "Terrain Boots / Power Isolation"},
	"electrical": {"label": "Exposed Electrical Fault", "needs": "Electrical Insulation / Power Cut"},
	"heat": {"label": "Thermal / Fire Hazard", "needs": "Heat-Resistant Suit"},
	"cold": {"label": "Cryo Pocket", "needs": "Insulated Suit"},
	"ventilation": {"label": "Stale Air / Poor Ventilation", "needs": "Respirator / Restore Ventilation"},
}


static func get_channel_mitigation(actor: Actor, channel: StringName) -> Dictionary:
	var ch := String(channel)
	var sources: Array[String] = []
	var tags: Array[StringName] = actor.get_all_tags() if actor != null else ([] as Array[StringName])
	var reduction := 0.0
	var immune := false

	if actor == null or actor.is_player:
		var slots := ProtectionResolver.get_player_armor_slots()
		for sk in slots.keys():
			var entry: Dictionary = slots[sk]
			if bool(entry.get("broken", false)):
				continue
			var pd: ProtectionData = entry["data"]
			if pd == null:
				continue
			var prot := 0.0
			match ch:
				"spores", "ventilation":
					if pd.protection_tags.has(&"airborne_filter") or pd.protection_tags.has(&"spore_resistance"):
						prot = 0.70
				"contamination":
					if pd.protection_tags.has(&"contact_barrier") or pd.protection_tags.has(&"terrain_protection") or pd.protection_tags.has(&"fluid_barrier"):
						if String(pd.id) != "basic_respirator": # respirator protects air, NEVER foot/skin sludge contact
							prot = 0.65 if pd.protection_tags.has(&"fluid_barrier") else 0.45
				"water":
					if pd.protection_tags.has(&"terrain_protection") or pd.protection_tags.has(&"fluid_barrier"):
						prot = 0.75
				"electrical":
					if pd.protection_tags.has(&"electrical_insulation"):
						prot = 0.55
				"heat", "cold":
					prot = clampf(float(pd.get_channel_protection(channel)) * 0.12, 0.0, 0.65)
			if prot > 0.0:
				reduction = clampf(reduction + prot, 0.0, 0.90)
				sources.append(pd.display_name)
	else:
		# Non-player organism/machine tolerance from category, tolerances, tags, and mutations
		var cat := actor.data.get_resolved_category() if actor.data != null else &"biological"
		if actor.data != null and actor.data.environmental_tolerances.has(ch):
			var tol := float(actor.data.environmental_tolerances[ch])
			reduction += tol
			if tol > 0.0:
				sources.append("Species tolerance")
		if cat == &"mechanical":
			if ch in ["spores", "contamination", "ventilation"]:
				immune = true
				reduction = 1.0
				sources.append("Sealed chassis (no biological respiration)")
			elif ch == "electrical":
				reduction -= 0.35
		elif cat == &"fungal":
			if ch == "spores":
				immune = true
				reduction = 1.0
				sources.append("Fungal spore immunity")
		if ch == "water" and tags.has(&"wet_tolerant"):
			reduction = maxf(reduction, 0.85)
			sources.append("Wet tolerant")
		if ch == "electrical" and tags.has(&"insulating"):
			immune = true
			reduction = 1.0
			sources.append("Insulated")
		var mut_res := MutationResolver.get_exposure_resistance_bonus(actor, channel)
		if mut_res != 0.0:
			reduction += mut_res
			sources.append("Mutation trait")

	return {
		"reduction": clampf(reduction, -0.5, 1.0),
		"immune": immune or reduction >= 0.99,
		"sources": sources,
	}


static func resolve_actor_exposure(actor: Actor, channel: StringName, base_severity: int, combat: CombatResolver, source_label: String, pos: Vector2i) -> Dictionary:
	if actor == null or actor.is_dead or base_severity <= 0:
		return {"affected": false, "residual": 0, "immune": false}
	var mit := get_channel_mitigation(actor, channel)
	if bool(mit.get("immune", false)):
		return {"affected": false, "residual": 0, "immune": true, "sources": mit["sources"]}
	var red := float(mit.get("reduction", 0.0))
	var eff := maxi(0, roundi(float(base_severity) * (1.0 - red)))
	if eff <= 0:
		return {"affected": false, "residual": 0, "mitigated": true, "sources": mit["sources"]}
	if combat != null:
		var ch_type := &"corrosive" if channel == &"contamination" else (&"electrical" if channel == &"electrical" else (&"heat" if channel == &"heat" else &"biological"))
		var target_reg := "feet" if (channel == &"contamination" and actor.anatomy_state != null and actor.anatomy_state.region_states.has("feet")) else ""
		combat.apply_damage(actor, eff, source_label, "environment", source_label, ch_type, pos, target_reg, 0.70)
	return {"affected": true, "residual": eff, "reduction": red, "sources": mit["sources"]}


static func evaluate_tile_threat_for_player(grid: GridService, env: EnvironmentSystem, cell: Vector2i, player: Actor) -> Dictionary:
	var threats: Array[Dictionary] = []
	if grid != null and grid.get_hazard(cell) == &"electrical_floor":
		threats.append({"channel": "electrical", "severity": "High", "state": "intermittent/active"})
	if env != null and env.cell_fields.has(cell):
		var cf: CellFieldState = env.cell_fields[cell]
		if cf != null:
			if cf.electric_charge_turns > 0 and threats.is_empty():
				threats.append({"channel": "electrical", "severity": "High", "state": "active surge"})
			if cf.fire_intensity > 0:
				threats.append({"channel": "heat", "severity": "High" if cf.fire_intensity >= 2 else "Moderate", "state": "burning"})
			if cf.liquid_id != &"" and cf.liquid_depth > 0:
				var lch := "contamination" if String(cf.liquid_id).contains("coolant") or String(cf.liquid_id).contains("acid") else "water"
				threats.append({"channel": lch, "severity": "Moderate", "state": "surface pool"})
			if not cf.gases.is_empty():
				var gch := "spores" if cf.gases.has(&"spore_cloud") else "ventilation"
				threats.append({"channel": gch, "severity": "Moderate", "state": "airborne"})
	for th in threats:
		var ch := StringName(String(th["channel"]))
		var m := get_channel_mitigation(player, ch)
		var info: Dictionary = CHANNEL_INFO.get(String(ch), {"label": String(ch).capitalize(), "needs": "Protective Gear"})
		th["label"] = String(info["label"])
		th["protected"] = float(m["reduction"]) >= 0.40 or bool(m["immune"])
		th["protection_sources"] = m["sources"]
		th["missing_note"] = "Covered (%s)" % ", ".join(m["sources"]) if th["protected"] else ("Unprotected — needs %s" % String(info["needs"]))
	return {"has_threat": not threats.is_empty(), "threats": threats}
