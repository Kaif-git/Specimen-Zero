class_name AnatomyCapabilityService
extends RefCounted

## Translates anatomical region durability/state into capability modifiers
## strictly along declared `capability_weights` and `linked_capabilities`
## (no arbitrary whole-limb overwrite across unrelated child/parent parts).


static func evaluate_actor_capabilities(actor: Actor) -> Dictionary:
	var result := {
		"movement_delay_mult": 1.0,
		"action_delay_mult": 1.0,
		"melee_force_mult": 1.0,
		"ranged_force_mult": 1.0,
		"grip_effectiveness": 1.0,
		"weapon_stability": 1.0,
		"accuracy_mod": 0,
		"sight_range_delta": 0,
		"posture_vuln_mult": 1.0,
		"stamina_recovery_mult": 1.0,
		"stamina_cost_delta": 0,
		"can_charge_or_lunge": true,
		"can_move": true,
		"can_track": true,
		"blind": false,
		"special_attack_disabled": false,
		"special_disabled_reason": "",
		"active_badges": [] as Array[String],
		"provenance": [] as Array[Dictionary],
	}
	if actor == null or actor.anatomy_state == null:
		return result

	var anat := actor.anatomy_state
	var prov: Array[Dictionary] = []
	var badges: Array[String] = []
	var base_delay := float(actor.data.base_action_delay if actor.data != null else 100)
	var base_melee := float(actor.data.base_melee_damage if actor.data != null else 10)
	var base_sight := int(actor.data.sight_range if actor.data != null else 8)
	# Per-region loss of the two capabilities that can be destroyed outright.
	# Tracked per region so a single part declaring several related capability
	# keys is not counted more than once.
	var loco_loss: Dictionary = {}
	var sens_loss: Dictionary = {}

	for rid in anat.region_states.keys():
		var rs: Dictionary = anat.region_states[rid]
		var st := String(rs.get("state", "normal"))
		if st == "normal":
			continue
		var rname := String(rs.get("display_name", rid))
		var sev_ratio := _severity_fraction(st)
		var weights: Dictionary = rs.get("capability_weights", {})
		if weights.is_empty():
			var grp := String(rs.get("structural_group", _infer_group_from_caps(rs.get("linked_capabilities", []))))
			weights = {grp: 1.0}

		for cap_k: String in weights.keys():
			var w := maxf(0.1, float(weights[cap_k]))
			var eff_pen := sev_ratio * w
			match cap_k:
				"locomotion":
					var m_pen := eff_pen * 0.72
					var cur_m := float(result["movement_delay_mult"])
					result["movement_delay_mult"] = cur_m + m_pen
					if st in ["severely_impaired", "critical", "disabled", "destroyed"] and w >= 0.75:
						result["can_charge_or_lunge"] = false
					if st in ["disabled", "destroyed"]:
						loco_loss[rid] = maxf(float(loco_loss.get(rid, 0.0)), w)
					if st in ["impaired", "severely_impaired", "critical", "disabled", "destroyed"] and not badges.has("Limping"):
						badges.append("Limping")
					var bef_t := roundi(base_delay * cur_m)
					var aft_t := roundi(base_delay * (cur_m + m_pen))
					prov.append(_entry(rid, rname, st, "Movement Delay", "add", float(aft_t - bef_t),
						bef_t, aft_t, "ticks", ["Move", "Run", "Dash", "Lunge", "Charge"],
						"HQ/Rest" if actor.is_player else "Encounter injury",
						"%s (%s): Movement delay %d -> %d ticks (+%d)" % [rname, _fmt_st(st), bef_t, aft_t, aft_t - bef_t]))

				"vision", "sensory_cluster":
					var s_pen := maxi(1, roundi(eff_pen * 4.0))
					var acc_pen := -maxi(3, roundi(eff_pen * 28.0))
					var cur_sight := base_sight + int(result["sight_range_delta"])
					var new_sight := maxi(2, cur_sight - s_pen)
					result["sight_range_delta"] = new_sight - base_sight
					result["accuracy_mod"] = int(result["accuracy_mod"]) + acc_pen
					if st in ["disabled", "destroyed"]:
						sens_loss[rid] = maxf(float(sens_loss.get(rid, 0.0)), w)
					if st in ["impaired", "severely_impaired", "critical", "disabled", "destroyed"] and not badges.has("Sensory Impaired"):
						badges.append("Sensory Impaired")
					prov.append(_entry(rid, rname, st, "Perception & Accuracy", "add", float(new_sight - cur_sight),
						cur_sight, new_sight, "cells", ["Target Acquisition", "Precision Strikes"],
						"HQ/Rest" if actor.is_player else "Encounter injury",
						"%s (%s): Perception %d -> %d cells (%+d), Accuracy %d%%" % [rname, _fmt_st(st), cur_sight, new_sight, new_sight - cur_sight, acc_pen]))

				"arm_force", "attack":
					var f_pen := eff_pen * 0.55
					var cur_fm := float(result["melee_force_mult"])
					var new_fm := maxf(0.35, cur_fm - f_pen)
					result["melee_force_mult"] = new_fm
					var a_acc := -maxi(2, roundi(eff_pen * 14.0))
					result["accuracy_mod"] = int(result["accuracy_mod"]) + a_acc
					if st in ["impaired", "severely_impaired", "critical", "disabled", "destroyed"] and not badges.has("Weakened Attack"):
						badges.append("Weakened Attack")
					var bef_f := roundi(base_melee * cur_fm)
					var aft_f := maxi(1, roundi(base_melee * new_fm))
					prov.append(_entry(rid, rname, st, "Melee Strike Force", "add", float(aft_f - bef_f),
						bef_f, aft_f, "dmg", ["Melee Attacks", "Bite", "Slam", "Weapon Arts"],
						"HQ Medical Bay" if actor.is_player else "Encounter injury",
						"%s (%s): Base strike force %d -> %d (%d, Accuracy %d%%)" % [rname, _fmt_st(st), bef_f, aft_f, aft_f - bef_f, a_acc]))

				"grip", "weapon_stability":
					var g_pen := eff_pen * 0.35
					var prev_g := float(result["grip_effectiveness"])
					var new_g := maxf(0.45, prev_g - g_pen)
					result["grip_effectiveness"] = new_g
					var g_acc := -maxi(2, roundi(eff_pen * 10.0))
					result["accuracy_mod"] = int(result["accuracy_mod"]) + g_acc
					if cap_k == "weapon_stability":
						result["weapon_stability"] = maxf(0.50, float(result["weapon_stability"]) - g_pen)
					if st in ["impaired", "severely_impaired", "critical", "disabled", "destroyed"]:
						if actor.is_player:
							var stm_add := 2 if w < 0.7 else 3
							result["stamina_cost_delta"] = int(result["stamina_cost_delta"]) + stm_add
						if not badges.has("Grip Strained"):
							badges.append("Grip Strained")
					prov.append(_entry(rid, rname, st, "Grip & Aim Control", "mul", new_g,
						roundi(prev_g * 100.0), roundi(new_g * 100.0), "%", ["Weapon Arts", "Parry", "Block"],
						"HQ Medical Bay" if actor.is_player else "Encounter injury",
						"%s (%s): Grip effectiveness %d%% -> %d%% (Accuracy %+d%%)" % [rname, _fmt_st(st), roundi(prev_g * 100.0), roundi(new_g * 100.0), g_acc]))

				"posture", "protection", "stabilizer":
					var p_vuln := 1.0 + eff_pen * 0.65
					result["posture_vuln_mult"] = maxf(float(result["posture_vuln_mult"]), p_vuln)
					if st in ["impaired", "severely_impaired", "disabled"] and not badges.has("Unstable"):
						badges.append("Unstable")
					prov.append(_entry(rid, rname, st, "Posture Vulnerability", "mul", p_vuln,
						100, roundi(p_vuln * 100.0), "%", ["Posture Defence", "Balance"],
						"Armor/Plating Break",
						"%s (%s): Posture damage taken 100%% -> %d%%; underlying zones exposed" % [rname, _fmt_st(st), roundi(p_vuln * 100.0)]))

				"neural":
					var n_pen := eff_pen * 0.30
					var prev_ad := float(result["action_delay_mult"])
					var new_ad := prev_ad + n_pen
					result["action_delay_mult"] = new_ad
					if st in ["impaired", "severely_impaired", "critical", "disabled", "destroyed"] and not badges.has("Disoriented"):
						badges.append("Disoriented")
					var bef_n := roundi(base_delay * prev_ad)
					var aft_n := roundi(base_delay * new_ad)
					prov.append(_entry(rid, rname, st, "Global Action Delay", "add", float(aft_n - bef_n),
						bef_n, aft_n, "ticks", ["All Actions"],
						"HQ Medical Bay" if actor.is_player else "Encounter injury",
						"%s (%s): Action delay %d -> %d ticks (+%d)" % [rname, _fmt_st(st), bef_n, aft_n, aft_n - bef_n]))

				"breathing", "respiratory":
					var r_pen := eff_pen * 0.45
					var prev_rec := float(result["stamina_recovery_mult"])
					var new_rec := maxf(0.40, prev_rec - r_pen)
					result["stamina_recovery_mult"] = new_rec
					prov.append(_entry(rid, rname, st, "Stamina Recovery", "mul", new_rec,
						roundi(prev_rec * 100.0), roundi(new_rec * 100.0), "%", ["Catch Breath", "Passive Stamina Regen"],
						"HQ/Suppressant" if actor.is_player else "Encounter injury",
						"%s (%s): Stamina recovery %d%% -> %d%%" % [rname, _fmt_st(st), roundi(prev_rec * 100.0), roundi(new_rec * 100.0)]))

				"spore_sac":
					if st in ["severely_impaired", "critical", "disabled", "destroyed"]:
						result["special_attack_disabled"] = true
						result["special_disabled_reason"] = "%s %s — spore attack disabled" % [rname, _fmt_st(st)]
						if not badges.has("Disabled Special"):
							badges.append("Disabled Special")
					elif st in ["strained", "impaired"]:
						var rmul := 0.80 if st == "strained" else 0.65
						result["ranged_force_mult"] = minf(float(result["ranged_force_mult"]), rmul)
						prov.append(_entry(rid, rname, st, "Spore Payload", "mul", rmul,
							100, roundi(rmul * 100.0), "%", ["Spore Lob", "Spore Burst"],
							"Encounter injury",
							"%s (%s): Spore payload 100%% -> %d%%" % [rname, _fmt_st(st), roundi(rmul * 100.0)]))

	# Mechanical fluid_leak status modifies action delay cleanly
	if actor.has_status("fluid_leak"):
		var prev_d := float(result["action_delay_mult"])
		var new_d := prev_d + 0.15
		result["action_delay_mult"] = new_d
		if not badges.has("Fluid Leak"):
			badges.append("Fluid Leak")
		var b_val := roundi(base_delay * prev_d)
		var a_val := roundi(base_delay * new_d)
		prov.append(_entry("fluid_leak", "Hydraulic Leak", "impaired", "Actuator Action Delay", "add", float(a_val - b_val),
			b_val, a_val, "ticks", ["Move", "Reposition", "Attack Wind-up"],
			"Self-seals in %dt pulses" % int(actor.status_effects.get("fluid_leak", {}).get("duration", 2)),
			"Hydraulic Fluid Leak: Action delay %d -> %d ticks (+%d)" % [b_val, a_val, a_val - b_val]))

	# Organ-level & functional-system special disables (data-driven across all anatomies)
	for oid in anat.organ_states.keys():
		var org: Dictionary = anat.organ_states[oid]
		var ost := String(org.get("state", "normal"))
		if ost in ["severely_impaired", "critical", "disabled", "destroyed"] or int(org.get("integrity", 1)) <= 0:
			var oname := String(org.get("display_name", oid))
			var eff_id := String(org.get("effect_id", ""))
			var traits_txt := " ".join(org.get("known_traits", []))
			var is_special_dep: bool = oid.contains("sac") or oid.contains("power") or oid.contains("weapon") or traits_txt.contains("Beam") or traits_txt.contains("Pulse")
			if is_special_dep:
				result["special_attack_disabled"] = true
				result["special_disabled_reason"] = "%s disabled" % oname
				if not badges.has("Disabled Special"):
					badges.append("Disabled Special")
				prov.append(_entry(oid, oname, ost, "Special Ability", "disable", 0.0,
					1, 0, "state", ["Special Attacks"],
					"Destroyed", "%s %s: Special attacks disabled" % [oname, _fmt_st(ost)]))
			elif eff_id == "sensory_impairment":
				result["accuracy_mod"] = int(result["accuracy_mod"]) - 12
				result["sight_range_delta"] = int(result["sight_range_delta"]) - 2

	# A creature whose motive or sensory tissue is fully destroyed really does
	# stop moving/tracking. The UI reports this, so the simulation must honour it.
	var loco_total := 0.0
	for v in loco_loss.values():
		loco_total += float(v)
	if loco_total >= 0.75:
		result["can_move"] = false
		result["can_charge_or_lunge"] = false
	var sens_total := 0.0
	for v in sens_loss.values():
		sens_total += float(v)
	if sens_total >= 0.75:
		result["blind"] = true
		result["can_track"] = false

	var mut_mods := MutationResolver.get_capability_modifiers(actor)
	result["sight_range_delta"] = int(result["sight_range_delta"]) + int(mut_mods.get("sight_range_delta", 0))
	result["melee_force_mult"] = maxf(0.25, float(result["melee_force_mult"]) + float(mut_mods.get("melee_force_delta", 0.0)))
	result["movement_delay_mult"] = clampf(float(result["movement_delay_mult"]) + float(mut_mods.get("movement_delay_delta", 0.0)), 0.70, 1.95)
	_rewrite_player_locomotion(prov, actor)
	result["active_badges"] = badges
	result["provenance"] = prov
	return result


## Player walking is gated by BodyConditionResolver, so its provenance must quote
## that real tick cost instead of the independent capability-weight estimate.
## Otherwise the same injury shows "+33% delay" here and "+25%" in the condition
## text while the scheduler charges a third number.
static func _rewrite_player_locomotion(prov: Array[Dictionary], actor: Actor) -> void:
	if actor == null or not actor.is_player:
		return
	var timing := MovementResolver.get_walk_timing(actor)
	var clean_t := int(timing.get("clean_ticks", 100))
	var cur_t := int(timing.get("ticks", 100))
	if cur_t <= clean_t:
		return
	var pct := int(timing.get("percent", 0))
	for p in prov:
		if String(p.get("capability", "")) != "Movement Delay":
			continue
		p["before_val"] = clean_t
		p["after_val"] = cur_t
		p["value"] = float(cur_t - clean_t)
		p["explanation"] = "%s (%s): walking takes %d ticks instead of %d (+%d%%)." % [
			String(p.get("source_node", "")), _fmt_st(String(p.get("injury_state", "impaired"))), cur_t, clean_t, pct
		]


static func _severity_fraction(st: String) -> float:
	match st:
		"strained": return 0.16
		"impaired": return 0.45
		"severely_impaired": return 0.76
		"critical": return 0.92
		"disabled", "destroyed": return 1.0
	return 0.0


static func _fmt_st(st: String) -> String:
	return st.replace("_", " ").capitalize()


static func _infer_group_from_caps(caps: Array) -> String:
	for c in caps:
		var cs := String(c)
		if cs in ["locomotion", "arm_force", "grip", "weapon_stability", "vision", "sensory_cluster", "neural", "breathing", "posture", "spore_sac"]:
			return cs
	return "core"


static func _entry(node_id: String, node_name: String, state_str: String, cap: String, op: String, val: float, bef_v: int, aft_v: int, unit: String, actions: Array, rec: String, exp: String) -> Dictionary:
	return {
		"source_node_id": node_id,
		"source_node": node_name,
		"injury_state": state_str,
		"capability": cap,
		"operation": op,
		"value": val,
		"before_val": bef_v,
		"after_val": aft_v,
		"unit": unit,
		"affected_actions": actions,
		"recovery_rule": rec,
		"explanation": exp,
	}


## Plain-language consequence of wrecking this region, for targeting cards/tooltips.
static func get_region_consequence(rs: Dictionary) -> String:
	if rs.is_empty():
		return "Damaging it will impair the creature."
	var weights: Dictionary = rs.get("capability_weights", {})
	var best := ""
	var best_w := 0.0
	for k in weights.keys():
		var w := float(weights[k])
		if w > best_w:
			best_w = w
			best = String(k)
	if best == "":
		best = String(rs.get("structural_group", ""))
	match best:
		"locomotion":
			return "Crippling it stops the creature from moving and charging."
		"vision", "sensory_cluster":
			return "Destroying it blinds the creature and ruins its aim."
		"arm_force", "attack":
			return "Damaging it weakens the creature's bite and strikes."
		"grip", "weapon_stability":
			return "Damaging it breaks the creature's grip and makes its attacks unstable."
		"spore_sac":
			return "Destroying it disables the creature's spore attack."
		"core":
			return "Destroying it collapses the creature."
		"neural":
			return "Damaging it disorients the creature and slows its reactions."
		"breathing", "respiratory":
			return "Damaging it leaves the creature unable to recover its stamina."
		"posture", "protection", "stabilizer":
			return "Breaking it exposes the body and makes the creature easier to stagger."
	return "Damaging it will impair the creature."


static func get_region_role_preview(rs: Dictionary) -> String:
	var weights: Dictionary = rs.get("capability_weights", {})
	if not weights.is_empty():
		var parts: Array[String] = []
		for k: String in weights.keys():
			match k:
				"locomotion": parts.append("Movement speed & charge/pounce stability")
				"vision", "sensory_cluster": parts.append("Perception radius & hit accuracy")
				"arm_force", "attack": parts.append("Melee strike force")
				"grip", "weapon_stability": parts.append("Weapon handling & grip retention")
				"posture", "protection", "stabilizer": parts.append("Posture balance & internal cover")
				"neural": parts.append("Global action reaction speed")
				"breathing", "respiratory": parts.append("Stamina recovery rate")
				"spore_sac": parts.append("Spore attack capacity")
		if not parts.is_empty():
			return "Affects: " + ", ".join(parts)
	var grp := String(rs.get("structural_group", _infer_group_from_caps(rs.get("linked_capabilities", []))))
	match grp:
		"locomotion": return "Affects: Movement delay & charge stability"
		"sensory", "vision": return "Affects: Perception radius & accuracy"
		"attack", "arm_force": return "Affects: Melee strike force"
		"grip": return "Affects: Grip & weapon handling"
		"protection", "stabilizer", "posture": return "Affects: Posture & outer protection"
		"neural": return "Affects: Action timing"
		"respiratory": return "Affects: Stamina recovery"
	return "Structural anatomy node"
