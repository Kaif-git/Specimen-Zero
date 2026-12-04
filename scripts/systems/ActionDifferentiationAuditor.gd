class_name ActionDifferentiationAuditor
extends RefCounted

## Builds the v1.0 Action Differentiation Matrix across all authored weapon arts,
## checks strict numeric dominance, and reports role coverage per weapon family.


static func generate_matrix() -> Array[Dictionary]:
	ContentRegistry.ensure_loaded()
	var rows: Array[Dictionary] = []
	var all_arts := ContentRegistry.get_all_weapon_arts()
	var dominance_map := _compute_dominance_map(all_arts)

	for art: WeaponArtData in all_arts:
		if art == null:
			continue
		var shape_str := String(art.targeting_shape)
		var rng_str := "%d..%d (%s, lim %d)" % [art.min_range, art.max_range, shape_str, art.target_limit]
		var zone_rule := "Precision selectable zone (difficulty/size applies)" if art.precision_capable else (
			"Positional directional %s" % shape_str if art.targeting_shape in [&"self_guard", &"self_lane"] else "Standard facing/arc auto-hit zone"
		)
		var time_rec := "%d ticks (windup %d, commit %.0f%%)" % [
			art.time_cost,
			art.windup_ticks if art.windup_ticks > 0 else roundi(float(art.time_cost) * 0.4),
			art.commit_fraction * 100.0,
		]
		var dmg_prof := "%s x%.2f %+d dmg | AP %d | Pos %d" % [
			String(art.damage_channel).capitalize(),
			art.damage_multiplier,
			art.base_damage_bonus,
			art.armor_penetration,
			art.posture_damage,
		]
		var ctrl_parts: Array[String] = []
		if art.interrupt_power > 0:
			ctrl_parts.append("Interrupt(%d)" % art.interrupt_power)
		if art.stagger_turns > 0:
			ctrl_parts.append("Stagger(%dt)" % art.stagger_turns)
		if art.knockback_distance > 0:
			ctrl_parts.append("Knockback(%d)" % art.knockback_distance)
		if art.pull_distance > 0:
			ctrl_parts.append("Pull(%d)" % art.pull_distance)
		if art.applies_opening_turns > 0:
			ctrl_parts.append("Opening(%dt)" % art.applies_opening_turns)
		if art.sets_guard_turns > 0 or art.shield_arc_mode != &"":
			ctrl_parts.append("Defend/Parry(%s)" % String(art.shield_arc_mode if art.shield_arc_mode != &"" else &"guard"))
		if art.sets_brace_turns > 0:
			ctrl_parts.append("Lane Brace(%dt)" % art.sets_brace_turns)

		var status_parts: Array[String] = []
		if art.bleed_chance > 0.0 and art.bleed_severity > 0:
			status_parts.append("Bleed %.0f%% (Sev %d)" % [art.bleed_chance * 100.0, art.bleed_severity])
		if art.exposed_bonus_damage > 0:
			status_parts.append("+%d vs Open" % art.exposed_bonus_damage)
		if art.disarms_weapon:
			status_parts.append("Drops Weapon")

		var dom_by: Array = dominance_map.get(String(art.id), [])
		rows.append({
			"weapon_family": String(art.weapon_family),
			"art_id": String(art.id),
			"display_name": art.display_name,
			"primary_role": art.role_label,
			"category": String(art.action_category),
			"range_and_geometry": rng_str,
			"target_zone_rules": zone_rule,
			"time_and_recovery": time_rec,
			"stamina_cost": art.stamina_cost,
			"damage_profile": dmg_prof,
			"movement_component": String(art.movement_pattern),
			"control_parry_interaction": ", ".join(ctrl_parts) if not ctrl_parts.is_empty() else "None",
			"status_injury_potential": ", ".join(status_parts) if not status_parts.is_empty() else "Standard anatomical wear",
			"ideal_use_case": art.ideal_use_case if art.ideal_use_case != "" else art.description,
			"audit_status": String(art.audit_status),
			"active_in_combat_bar": art.active_in_combat_bar,
			"merged_into": String(art.merged_into_art_id),
			"strictly_dominated_by": dom_by,
		})

	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if String(a["weapon_family"]) != String(b["weapon_family"]):
			return String(a["weapon_family"]) < String(b["weapon_family"])
		return String(a["art_id"]) < String(b["art_id"])
	)
	return rows


static func find_strictly_dominated_pairs(active_bar_only: bool = true) -> Array[Dictionary]:
	ContentRegistry.ensure_loaded()
	var arts := ContentRegistry.get_all_weapon_arts()
	var out: Array[Dictionary] = []
	for i in range(arts.size()):
		var a := arts[i]
		if a == null or (active_bar_only and not a.active_in_combat_bar):
			continue
		for j in range(arts.size()):
			if i == j:
				continue
			var b := arts[j]
			if b == null or (active_bar_only and not b.active_in_combat_bar):
				continue
			if a.weapon_family != b.weapon_family:
				continue
			if _strictly_dominates(a, b):
				out.append({
					"dominant_id": String(a.id),
					"dominated_id": String(b.id),
					"family": String(a.weapon_family),
				})
	return out


static func _compute_dominance_map(arts: Array[WeaponArtData]) -> Dictionary:
	var m: Dictionary = {}
	for i in range(arts.size()):
		var a := arts[i]
		if a == null or not a.active_in_combat_bar:
			continue
		for j in range(arts.size()):
			if i == j:
				continue
			var b := arts[j]
			if b == null or not b.active_in_combat_bar or a.weapon_family != b.weapon_family:
				continue
			if _strictly_dominates(a, b):
				var arr: Array = m.get(String(b.id), [])
				arr.append(String(a.id))
				m[String(b.id)] = arr
	return m


static func _strictly_dominates(a: WeaponArtData, b: WeaponArtData) -> bool:
	# An art cannot strictly dominate if B has ANY unique tactical capability not present in A
	if b.movement_pattern != &"none" and a.movement_pattern != b.movement_pattern:
		return false
	if b.targeting_shape != &"single" and a.targeting_shape != b.targeting_shape:
		return false
	if b.target_limit > a.target_limit:
		return false
	if b.precision_capable and not a.precision_capable:
		return false
	if b.sets_guard_turns > a.sets_guard_turns or b.sets_brace_turns > a.sets_brace_turns:
		return false
	if b.knockback_distance > a.knockback_distance or b.pull_distance > a.pull_distance:
		return false
	if b.interrupt_power > a.interrupt_power or b.stagger_turns > a.stagger_turns:
		return false
	if b.applies_opening_turns > a.applies_opening_turns or b.exposed_bonus_damage > a.exposed_bonus_damage:
		return false
	if b.armor_penetration > a.armor_penetration or b.bleed_chance > a.bleed_chance:
		return false
	if b.multi_hit_count > a.multi_hit_count:
		return false
	if b.requires_enemy_telegraph and not a.requires_enemy_telegraph:
		return false
	if a.disarms_weapon and not b.disarms_weapon:
		return false
	# Compare cost, time, range, and base output
	if a.stamina_cost > b.stamina_cost or a.time_cost > b.time_cost:
		return false
	if a.max_range < b.max_range or a.min_range > b.min_range:
		return false
	var a_score := a.damage_multiplier * 12.0 + float(a.base_damage_bonus)
	var b_score := b.damage_multiplier * 12.0 + float(b.base_damage_bonus)
	if a_score < b_score:
		return false
	return (a_score > b_score) or (a.stamina_cost < b.stamina_cost) or (a.time_cost < b.time_cost) or (a.max_range > b.max_range)


static func audit_family_coverage() -> Dictionary:
	ContentRegistry.ensure_loaded()
	var families := ["sword", "axe", "spear", "hammer", "short_blade", "two_handed", "small_shield", "large_shield", "unarmed"]
	var report: Dictionary = {}
	for fam in families:
		var fam_arts := ContentRegistry.get_weapon_arts_for_family(StringName(fam))
		var bar_arts: Array[String] = []
		var categories: Array[String] = []
		for a in fam_arts:
			if a.active_in_combat_bar:
				bar_arts.append(String(a.id))
			var c := String(a.action_category)
			if not categories.has(c):
				categories.append(c)
		report[fam] = {
			"total_defined": fam_arts.size(),
			"combat_bar_count": bar_arts.size(),
			"combat_bar_ids": bar_arts,
			"categories_covered": categories,
		}
	return report
