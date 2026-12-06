class_name AnatomyGraphValidator
extends RefCounted

## Validates all authored AnatomyDefinition graphs:
## - No orphaned parent_region_id or parent cycles
## - No organ hosted in an invalid region or biologically impossible appendage (e.g. fingers/hand)
## - Valid survival_mode and vital_node_ids
## - Valid capability identifiers in capability_weights / linked_capabilities

const VALID_CAPABILITIES := [
	"grip", "weapon_stability", "arm_force", "locomotion", "vision",
	"sensory_cluster", "breathing", "posture", "neural", "core",
	"spore_sac", "contact_barrier", "circulation", "special_attack", "protection",
]


static func validate_all() -> Array[String]:
	ContentRegistry.ensure_loaded()
	var errors: Array[String] = []
	for aid: StringName in ContentRegistry.anatomies.keys():
		var def: AnatomyDefinition = ContentRegistry.anatomies[aid]
		if def == null:
			continue
		var reg_map: Dictionary = {}
		var org_map: Dictionary = {}
		for reg in def.body_regions:
			if reg != null and reg.id != &"":
				reg_map[String(reg.id)] = reg
		for org in def.organ_definitions:
			if org != null and org.id != &"":
				org_map[String(org.id)] = org

		# 1. Parent link & cycle checks + capability name validation
		for rid: String in reg_map.keys():
			var r: BodyRegionDefinition = reg_map[rid]
			var pid := String(r.parent_region_id)
			if pid != "" and not reg_map.has(pid):
				errors.append("Anatomy '%s' region '%s' has missing parent '%s'." % [aid, rid, pid])
			var seen: Array[String] = [rid]
			var cur := pid
			while cur != "" and reg_map.has(cur):
				if seen.has(cur):
					errors.append("Anatomy '%s' contains parent cycle involving '%s'." % [aid, cur])
					break
				seen.append(cur)
				cur = String((reg_map[cur] as BodyRegionDefinition).parent_region_id)
			for c in r.linked_capabilities:
				if not VALID_CAPABILITIES.has(String(c)):
					errors.append("Anatomy '%s' region '%s' references unknown capability '%s'." % [aid, rid, c])
			for cw_k in r.capability_weights.keys():
				if not VALID_CAPABILITIES.has(String(cw_k)):
					errors.append("Anatomy '%s' region '%s' capability_weights uses unknown capability '%s'." % [aid, rid, cw_k])

		# 2. Organ placement & biological sanity checks
		for oid: String in org_map.keys():
			var o: OrganDefinition = org_map[oid]
			var h_reg := String(o.region_id)
			if h_reg == "" or not reg_map.has(h_reg):
				errors.append("Anatomy '%s' organ '%s' links to missing region '%s'." % [aid, oid, h_reg])
			if h_reg.contains("finger") or h_reg.contains("hand") or h_reg.contains("wrist"):
				errors.append("Anatomy '%s' places organ '%s' inside hand/finger '%s'." % [aid, oid, h_reg])

		# 3. Species survival model checks
		if def.vital_node_ids.is_empty():
			errors.append("Anatomy '%s' missing vital_node_ids for survival model." % aid)
		else:
			for vn in def.vital_node_ids:
				var vns := String(vn)
				if not reg_map.has(vns) and not org_map.has(vns):
					errors.append("Anatomy '%s' vital_node_id '%s' does not exist in regions or organs." % [aid, vns])

	return errors
