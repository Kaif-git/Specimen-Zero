extends Node

func _ready() -> void:
	ContentRegistry.ensure_loaded()
	var fams := ["sword", "short_blade", "axe", "spear", "hammer", "two_handed", "small_shield", "large_shield", "unarmed"]
	for fam in fams:
		print("\n=== ", fam.to_upper(), " ===")
		for art: WeaponArtData in ContentRegistry.get_weapon_arts_for_family(StringName(fam)):
			var bits: Array[String] = []
			if art.movement_pattern != &"none":
				bits.append("move=" + String(art.movement_pattern))
			if art.sets_guard_turns > 0: bits.append("guard=%d" % art.sets_guard_turns)
			if art.shield_arc_mode != &"": bits.append("arc=" + String(art.shield_arc_mode))
			if art.parry_window_ticks > 0: bits.append("parry=%d" % art.parry_window_ticks)
			if art.precision_capable: bits.append("PRECISE")
			if art.applies_opening_turns > 0: bits.append("open=%d" % art.applies_opening_turns)
			if art.knockback_distance > 0: bits.append("kb=%d" % art.knockback_distance)
			if art.pull_distance > 0: bits.append("pull=%d" % art.pull_distance)
			if art.interrupt_power > 0: bits.append("int=%d" % art.interrupt_power)
			if art.stagger_turns > 0: bits.append("stagger=%d" % art.stagger_turns)
			if art.multi_hit_count > 1: bits.append("x%d" % art.multi_hit_count)
			if art.armor_penetration > 0: bits.append("ap=%d" % art.armor_penetration)
			if art.bleed_chance > 0.0: bits.append("bleed=%.2f/%d" % [art.bleed_chance, art.bleed_severity])
			if art.requires_enemy_telegraph: bits.append("NEEDS-TELEGRAPH")
			if art.disarms_weapon: bits.append("DISARM")
			if not art.active_in_combat_bar: bits.append("BAR-HIDDEN")
			print("%-18s %-12s %-7s stm=%-3d t=%-4d rng=%d-%d sh=%-10s dmg=x%.2f+%-3d pos=%-3d tg=%s | %s" % [
				art.display_name, art.role_label, String(art.action_category),
				art.stamina_cost, art.time_cost, art.min_range, art.max_range,
				String(art.targeting_shape), art.damage_multiplier, art.base_damage_bonus,
				art.posture_damage, str(art.tags), ", ".join(bits)])
			print("      why: ", art.ideal_use_case if art.ideal_use_case != "" else art.description)
	print("\n=== DOMINATED (same family, bounded) ===")
	var dom := ActionDifferentiationAuditor.find_strictly_dominated_pairs(true)
	if dom.is_empty():
		print("none")
	for d in dom:
		print("%s dominates %s (%s)" % [d["dominant_id"], d["dominated_id"], d["family"]])
	print("\n=== COVERAGE ===")
	for fam in fams:
		var rep: Dictionary = ActionDifferentiationAuditor.audit_family_coverage().get(fam, {})
		print("%-12s bar=%d defined=%d cats=%s" % [fam, int(rep.get("combat_bar_count", 0)), int(rep.get("total_defined", 0)), str(rep.get("categories_covered", []))])
	get_tree().quit(0)
