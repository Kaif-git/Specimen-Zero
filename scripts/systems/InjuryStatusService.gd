class_name InjuryStatusService
extends RefCounted

## Shared status effect & injury instance model for BOTH player and enemies.
## Every status answers: What happened? What changes numerically? What does it affect? How does it end?


static func is_bleed_compatible(defender: Actor, region_id: String, damage_channel: StringName) -> Dictionary:
	if defender == null or defender.is_dead:
		return {"compatible": false, "mechanical_leak": false, "reason": "No living target"}
	if not damage_channel in [&"cut", &"pierce"]:
		return {"compatible": false, "mechanical_leak": false, "reason": "%s trauma causes crush/stagger rather than laceration" % String(damage_channel).capitalize()}
	if defender.anatomy_state == null:
		return {"compatible": false, "mechanical_leak": false, "reason": "No anatomy data"}

	var anat_def := ContentRegistry.get_anatomy(defender.anatomy_state.definition_id)
	if (anat_def != null and anat_def.tissue_type == &"mechanical") or defender.has_tag(&"mechanical") or defender.has_tag(&"robotic"):
		return {"compatible": false, "mechanical_leak": true, "reason": "Mechanical chassis cannot bleed (eligible for Hydraulic Fluid Leak)"}
	if anat_def != null and not anat_def.bleed_capable:
		return {"compatible": false, "mechanical_leak": false, "reason": "Non-vascular tissue does not bleed"}

	if region_id != "":
		var rs := defender.anatomy_state.get_region(region_id)
		if not rs.is_empty() and rs.has("bleed_susceptible") and not bool(rs.get("bleed_susceptible", true)):
			return {"compatible": false, "mechanical_leak": false, "reason": "%s plating/chitin does not bleed" % String(rs.get("display_name", region_id))}
	return {"compatible": true, "mechanical_leak": false, "reason": ""}


static func try_apply_hit_bleed(
	defender: Actor,
	region_id: String,
	damage_channel: StringName,
	dmg: int,
	art: WeaponArtData,
	current_tick: int,
	event_bus: PresentationEventBus = null
) -> Dictionary:
	var chk := is_bleed_compatible(defender, region_id, damage_channel)
	# Mechanical chassis: cut/pierce into actuators/hull can trigger Hydraulic Fluid Leak (NOT Bleeding!)
	if bool(chk.get("mechanical_leak", false)):
		var chance_m := art.bleed_chance if art != null else 0.25
		if chance_m >= 0.35:
			var m_roll := absi((defender.entity_id.hash() * 29) ^ (current_tick * 13) ^ dmg) % 100
			if float(m_roll) / 100.0 <= chance_m:
				defender.apply_status("fluid_leak", 3)
				defender.record_history(current_tick, "Hydraulic Fluid Leak", "Action delay +15% ticks for 3 pulses")
				return {"applied": true, "status_id": "fluid_leak", "mechanical": true, "pulses": 3}
		return {"applied": false, "reason": String(chk.get("reason", ""))}

	if not bool(chk.get("compatible", false)):
		return {"applied": false, "reason": String(chk.get("reason", ""))}

	# Check enemy physical armor / broken plates & player armor protection
	if defender.is_player and not ProtectionResolver.get_player_armor_for_region(region_id, defender).is_empty():
		var slots := ProtectionResolver.get_player_armor_for_region(region_id, defender)
		var all_intact := true
		for e in slots:
			if int(e.get("durability", 0)) <= 0:
				all_intact = false
				break
		if all_intact and dmg <= 3:
			return {"applied": false, "reason": "Intact armor prevented laceration"}

	var base_chance := art.bleed_chance if art != null else (0.35 if damage_channel == &"cut" else 0.25)
	if base_chance <= 0.0:
		return {"applied": false}

	var sev := maxi(1, art.bleed_severity if (art != null and art.bleed_severity > 0) else 1)
	if not defender.anatomy_state.region_states.is_empty() and region_id != "":
		var rs := defender.anatomy_state.get_region(region_id)
		if String(rs.get("state", "normal")) in ["impaired", "severely_impaired", "critical", "disabled", "destroyed"]:
			base_chance = minf(0.95, base_chance + 0.25)

	var roll_seed := absi((defender.entity_id.hash() * 31) ^ (current_tick * 17) ^ (dmg * 13)) % 100
	if float(roll_seed) / 100.0 > base_chance:
		return {"applied": false}

	var cur_sev := int(defender.bleed_state.get("severity", 0))
	var new_sev := mini(3, maxi(sev, cur_sev + (1 if cur_sev > 0 else 0)))
	var pulses := mini(4, 2 + new_sev)
	var per_pulse := mini(4, new_sev + 1)
	var src_name := art.display_name if art != null else "Laceration"
	var reg_name := String(defender.anatomy_state.get_region(region_id).get("display_name", region_id)) if (defender.anatomy_state != null and region_id != "") else "Body"
	defender.bleed_state = {
		"severity": new_sev,
		"pulses_left": pulses,
		"dmg_per_pulse": per_pulse,
		"source": src_name,
		"target_body_part": reg_name,
		"target_region_id": region_id,
		"start_tick": current_tick,
	}
	defender.apply_status("bleeding", pulses)
	defender.record_history(current_tick, "Bleeding (Sev %d)" % new_sev, "%s: Circulatory drain -%d/pulse (%s)" % [reg_name, per_pulse, src_name])
	if event_bus != null:
		event_bus.emit_event(PresentationEvent.make(
			&"bleed_applied", "", src_name, defender.entity_id, defender.data.display_name,
			defender.grid_pos, defender.grid_pos, &"bleeding", "Bleed Sev %d" % new_sev, per_pulse, &"cut", &"bleed_tick"
		))
	return {"applied": true, "status_id": "bleeding", "severity": new_sev, "pulses": pulses, "dmg_per_pulse": per_pulse, "target_part": reg_name}


static func process_world_pulse_bleeds(actors: Array[Actor], combat: CombatResolver, current_tick: int, log_cb: Callable = Callable()) -> void:
	for a in actors:
		if not is_instance_valid(a) or a.is_dead:
			continue
		var anat_bleed := a.anatomy_state.get_total_bleed_rate() if a.anatomy_state != null else 0
		if a.anatomy_state != null:
			a.anatomy_state.tick_temporary_injuries()
		if a.bleed_state.is_empty() and anat_bleed <= 0:
			continue
		var pulses := int(a.bleed_state.get("pulses_left", 3 if anat_bleed > 0 else 0))
		var sev := maxi(int(a.bleed_state.get("severity", 0)), mini(3, anat_bleed))
		var dmg := mini(4, maxi(int(a.bleed_state.get("dmg_per_pulse", 0)), anat_bleed))
		if pulses <= 0 or sev <= 0:
			a.bleed_state.clear()
			a.remove_status("bleeding")
			continue
		if not a.bleed_state.is_empty():
			pulses -= 1
			a.bleed_state["pulses_left"] = pulses
		elif anat_bleed > 0:
			a.apply_status("bleeding", 1)
		if combat != null and dmg > 0 and a.anatomy_state != null:
			if a.is_player:
				var c_res := a.anatomy_state.apply_circulatory_bleed_burden(dmg)
				a.flash_hit(Color(1.4, 0.22, 0.22))
				a.refresh_badges()
				combat.actor_health_changed.emit(a.entity_id, 1, 1)
				if log_cb.is_valid():
					log_cb.call("Bleeding drains Circulatory Core (-%d -> %d/%d, -%d Stm Rec; %d pulse%s left)." % [
						dmg, int(c_res.get("remaining", 0)), int(c_res.get("max", 42)),
						a.anatomy_state.get_circulatory_stamina_penalty(), pulses, "" if pulses == 1 else "s"
					])
				if bool(c_res.get("vital_failed", false)):
					a.anatomy_state.defeat_cause = String(c_res.get("cause", "Circulatory Core failed from hemorrhage"))
					combat._handle_defeat(a, "bleeding")
					continue
			else:
				var treg := String(a.bleed_state.get("target_region_id", ""))
				if treg == "" or not a.anatomy_state.region_states.has(treg):
					treg = a.anatomy_state.region_states.keys()[0] if not a.anatomy_state.region_states.is_empty() else ""
				if treg != "":
					a.anatomy_state.damage_region(treg, dmg, &"cut", true, false)
				a.flash_hit(Color(1.4, 0.22, 0.22))
				a.refresh_badges()
				if log_cb.is_valid():
					log_cb.call("%s suffers -%d tissue loss from Bleeding (%d pulse%s left)." % [a.data.display_name, dmg, pulses, "" if pulses == 1 else "s"])
				var causal := combat._evaluate_and_apply_causal_survival(a, treg, "Bleeding", dmg)
				if bool(causal.get("forced_defeat", false)):
					a.anatomy_state.defeat_cause = "Exsanguination from untreated Bleeding (%s)" % String(a.bleed_state.get("target_body_part", "Wound"))
					combat._handle_defeat(a, "bleeding")
					continue
		if pulses <= 0:
			a.bleed_state.clear()
			a.remove_status("bleeding")
			if log_cb.is_valid():
				log_cb.call("%s's bleeding clots and stabilizes." % a.data.display_name)


static func reduce_or_stop_bleed(actor: Actor, amt: int = 1) -> String:
	if actor == null:
		return ""
	if actor.anatomy_state != null:
		actor.anatomy_state.stabilize_active_bleeds(maxi(1, amt))
	if actor.bleed_state.is_empty():
		return "Active wound stabilized."
	var pulses := maxi(0, int(actor.bleed_state.get("pulses_left", 0)) - amt)
	if pulses <= 0:
		actor.bleed_state.clear()
		actor.remove_status("bleeding")
		return "Bleeding stemmed."
	actor.bleed_state["pulses_left"] = pulses
	actor.apply_status("bleeding", pulses)
	return "Bleeding slowed (%d pulses left)." % pulses


## Builds the canonical ActiveStatusInstance records used identically by Player & Enemy UIs.
static func get_all_active_status_instances(actor: Actor, global_tick: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if actor == null:
		return out

	# 1. Bleeding instance
	if not actor.bleed_state.is_empty() and int(actor.bleed_state.get("pulses_left", 0)) > 0:
		var sev := int(actor.bleed_state.get("severity", 1))
		var sev_lbl := "Mild" if sev == 1 else ("Moderate" if sev == 2 else "Severe")
		var dpp := int(actor.bleed_state.get("dmg_per_pulse", 1))
		var pleft := int(actor.bleed_state.get("pulses_left", 1))
		var circ_pen := actor.anatomy_state.get_circulatory_stamina_penalty() if actor.anatomy_state != null else (sev + 1)
		out.append({
			"instance_id": "bleeding",
			"status_id": "bleeding",
			"display_name": "Bleeding — %s" % sev_lbl,
			"short_tag": "Bleed Sev %d (-%d Circ/%dt)" % [sev, dpp, pleft],
			"source_event": String(actor.bleed_state.get("source", "Cut/Pierce wound")),
			"target_body_part": String(actor.bleed_state.get("target_body_part", "Wound")),
			"severity": sev_lbl,
			"tick_cadence": 100,
			"expected_remaining_ticks": pleft * 100,
			"modifiers": [{
				"stat_id": "circulatory_burden",
				"label": "Circulatory & Stamina Strain",
				"before_val": "Normal recovery",
				"after_val": "-%d Stm Rec & -%d Circulatory Core/100t" % [circ_pen, dpp],
				"affected_actions": ["Circulatory Core", "Catch Breath"],
			}],
			"removal_rule": "Field Medkit [H] / Hemostatic Bandage stems bleed, or Catch Breath [F] slows (%d ticks left)." % (pleft * 100),
			"persistence": "Temporary (%d pulses)" % pleft,
		})

	# 2. Other timed actor statuses (fluid_leak, spored, staggered, disabled, chilled, wet, charged, spore_resistant)
	for sid: String in actor.status_effects.keys():
		if sid == "bleeding":
			continue
		var entry: Dictionary = actor.status_effects[sid]
		var dur := int(entry.get("duration", 0))
		if dur <= 0:
			continue
		var inst := _build_timed_status_instance(actor, sid, dur, global_tick)
		out.append(inst)

	# 3. Anatomical injury-derived capability modifiers
	var caps := AnatomyCapabilityService.evaluate_actor_capabilities(actor)
	for p in (caps.get("provenance", []) as Array):
		var pd: Dictionary = p
		if String(pd.get("source_node_id", "")) == "fluid_leak":
			continue
		out.append({
			"instance_id": "inj_" + String(pd.get("source_node_id", "")),
			"status_id": String(pd.get("source_node_id", "")),
			"display_name": "%s — %s" % [String(pd.get("source_node", "")), String(pd.get("injury_state", "")).replace("_", " ").capitalize()],
			"short_tag": "%s: %s -> %s %s" % [String(pd.get("capability", "")), str(pd.get("before_val", "")), str(pd.get("after_val", "")), String(pd.get("unit", ""))],
			"source_event": "Anatomical trauma crossed %s threshold" % String(pd.get("injury_state", "impaired")),
			"target_body_part": String(pd.get("source_node", "")),
			"severity": String(pd.get("injury_state", "impaired")).replace("_", " ").capitalize(),
			"tick_cadence": 0,
			"expected_remaining_ticks": 0,
			"modifiers": [{
				"stat_id": String(pd.get("capability", "")),
				"label": String(pd.get("capability", "Capability")),
				"before_val": "%s %s" % [str(pd.get("before_val", "")), String(pd.get("unit", ""))],
				"after_val": "%s %s" % [str(pd.get("after_val", "")), String(pd.get("unit", ""))],
				"affected_actions": pd.get("affected_actions", []),
			}],
			"removal_rule": String(pd.get("recovery_rule", "Permanent for current encounter")),
			"persistence": String(pd.get("recovery_rule", "")),
		})
	return out


static func _build_timed_status_instance(actor: Actor, sid: String, dur: int, global_tick: int) -> Dictionary:
	var rem_t := dur * 100
	match sid:
		"fluid_leak":
			var b_del := actor.data.base_action_delay if actor.data != null else 90
			var a_del := roundi(float(b_del) * 1.15)
			return {
				"instance_id": "fluid_leak",
				"status_id": "fluid_leak",
				"display_name": "Hydraulic Fluid Leak",
				"short_tag": "Leak (%d -> %dt, %dt left)" % [b_del, a_del, rem_t],
				"source_event": "Cut/Pierce breach of mechanical actuator/conduit",
				"target_body_part": "Chassis Actuators",
				"severity": "Impaired",
				"tick_cadence": 100,
				"expected_remaining_ticks": rem_t,
				"modifiers": [{
					"stat_id": "action_delay",
					"label": "Actuator Action Delay",
					"before_val": "%d ticks" % b_del,
					"after_val": "%d ticks (+%d)" % [a_del, a_del - b_del],
					"affected_actions": ["Reposition", "Pulse Aiming"],
				}],
				"removal_rule": "Automated pressure seal closes leak after %d pulses." % dur,
				"persistence": "Temporary (%d pulses)" % dur,
			}
		"spored":
			var dmg := 2 if actor.is_player else 1
			return {
				"instance_id": "spored",
				"status_id": "spored",
				"display_name": "Spored Contamination",
				"short_tag": "Spored (-%d Resp/%dp)" % [dmg, dur],
				"source_event": "Airborne / lobbed Annex spores",
				"target_body_part": "Respiratory System",
				"severity": "Active Hazard",
				"tick_cadence": 100,
				"expected_remaining_ticks": rem_t,
				"modifiers": [{
					"stat_id": "respiratory_strain",
					"label": "Respiratory burden",
					"before_val": "Clear airway",
					"after_val": "-%d Respiratory integrity per 100t" % dmg,
					"affected_actions": ["Respiratory System", "Stamina Recovery"],
				}],
				"removal_rule": "Use Spore Suppressant [J] or wait %d ticks for spores to clear." % rem_t,
				"persistence": "Temporary (%d pulses)" % dur,
			}
		"staggered":
			var until_t := maxi(global_tick + 75, actor.combat_state_until_tick)
			return {
				"instance_id": "staggered",
				"status_id": "staggered",
				"display_name": "Staggered (Off-Balance)",
				"short_tag": "Staggered (T%d)" % until_t,
				"source_event": "Heavy posture shock or parry clash",
				"target_body_part": "Balance / Stabilizers",
				"severity": "Disrupted",
				"tick_cadence": 0,
				"expected_remaining_ticks": maxi(0, until_t - global_tick),
				"modifiers": [{
					"stat_id": "next_ready_tick",
					"label": "Action Readiness",
					"before_val": "Active",
					"after_val": "Next action skipped/delayed until T%d" % until_t,
					"affected_actions": ["Pending Telegraph Cancelled", "All Attacks"],
				}],
				"removal_rule": "Clears automatically at T%d." % until_t,
				"persistence": "Temporary",
			}
		"chilled":
			return {
				"instance_id": "chilled",
				"status_id": "chilled",
				"display_name": "Chilled",
				"short_tag": "Chilled (-1 Push Res)",
				"source_event": "Cryo / Vent chill",
				"target_body_part": "Locomotion / Stance",
				"severity": "Mild",
				"tick_cadence": 100,
				"expected_remaining_ticks": rem_t,
				"modifiers": [{"stat_id": "push_resistance", "label": "Push Resistance", "before_val": "Base", "after_val": "-1 mass tier", "affected_actions": ["Knockback Defence"]}],
				"removal_rule": "Warms cleanly after %d ticks." % rem_t,
				"persistence": "Temporary (%d pulses)" % dur,
			}
		"wet":
			return {
				"instance_id": "wet",
				"status_id": "wet",
				"display_name": "Wet",
				"short_tag": "Wet (+1 Elec Dmg)",
				"source_event": "Standing in conductive liquid",
				"target_body_part": "Outer Surface",
				"severity": "Conductive",
				"tick_cadence": 100,
				"expected_remaining_ticks": rem_t,
				"modifiers": [{"stat_id": "electrical_vuln", "label": "Electrical Damage Taken", "before_val": "+0", "after_val": "+1 dmg + conducts", "affected_actions": ["Electrical Hazard Defence"]}],
				"removal_rule": "Dries cleanly after %d ticks." % rem_t,
				"persistence": "Temporary (%d pulses)" % dur,
			}
		"charged":
			return {
				"instance_id": "charged",
				"status_id": "charged",
				"display_name": "Charged (Static)",
				"short_tag": "Charged (+1 Elec Vuln)",
				"source_event": "Conductive strike or electrical field",
				"target_body_part": "Outer Surface",
				"severity": "Active",
				"tick_cadence": 100,
				"expected_remaining_ticks": rem_t,
				"modifiers": [{"stat_id": "electrical_vuln", "label": "Electrical Sensitivity", "before_val": "+0", "after_val": "+1 electrical damage taken", "affected_actions": ["Electrical Defence"]}],
				"removal_rule": "Discharges cleanly after %d ticks." % rem_t,
				"persistence": "Temporary (%d pulses)" % dur,
			}
		"disabled":
			return {
				"instance_id": "disabled",
				"status_id": "disabled",
				"display_name": "Stasis Disabled",
				"short_tag": "Stasis Locked (%dp)" % dur,
				"source_event": "Field Stasis Net",
				"target_body_part": "Whole Organism",
				"severity": "Immobilized",
				"tick_cadence": 100,
				"expected_remaining_ticks": rem_t,
				"modifiers": [{"stat_id": "actions", "label": "Actions & Movement", "before_val": "Normal", "after_val": "0% (Immobilized, Containable)", "affected_actions": ["All Actions"]}],
				"removal_rule": "Wears off after %d ticks unless Contained." % rem_t,
				"persistence": "Temporary (%d pulses)" % dur,
			}
	var sdata := ContentRegistry.get_status(StringName(sid))
	return {
		"instance_id": sid,
		"status_id": sid,
		"display_name": sdata.display_name if sdata != null else sid.capitalize(),
		"short_tag": "%s (%dp)" % [sid.capitalize(), dur],
		"source_event": "Status effect",
		"target_body_part": "Systemic",
		"severity": "Active",
		"tick_cadence": 100,
		"expected_remaining_ticks": rem_t,
		"modifiers": [{"stat_id": sid, "label": "Effect", "before_val": "Normal", "after_val": sdata.description if sdata != null else sid, "affected_actions": ["General"]}],
		"removal_rule": "Expires in %d ticks." % rem_t,
		"persistence": "Temporary (%d pulses)" % dur,
	}


static func format_status_detail_bbcode(inst: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("[b]%s[/b]" % String(inst.get("display_name", "Status")).to_upper())
	lines.append("Source: %s (Target: %s)" % [String(inst.get("source_event", "")), String(inst.get("target_body_part", ""))])
	for m in (inst.get("modifiers", []) as Array):
		var md: Dictionary = m
		lines.append("[color=#62d8e8]%s:[/color] %s -> [b]%s[/b]" % [
			String(md.get("label", "Effect")), str(md.get("before_val", "")), str(md.get("after_val", ""))
		])
		var acts: Array = md.get("affected_actions", [])
		if not acts.is_empty():
			lines.append("Affects: %s" % ", ".join(acts))
	var rem := int(inst.get("expected_remaining_ticks", 0))
	if rem > 0:
		lines.append("Remaining duration: ~%d ticks" % rem)
	lines.append("Ends / Recovery: [color=#e8bc52]%s[/color]" % String(inst.get("removal_rule", "")))
	return "\n".join(lines)
