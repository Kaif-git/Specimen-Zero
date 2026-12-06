class_name CombatForecastService
extends RefCounted

## Non-mutating, zero-RNG tactical combat forecast builder.
## Uses the exact same StatResolver, AnatomicalHitResolver, and CombatOpportunityService
## math used by live combat resolution.


static func forecast_weapon_art(
	grid: GridService,
	player: Actor,
	enemies: Array[Actor],
	art: WeaponArtData,
	target_cell: Vector2i,
	target_region: String,
	global_tick: int,
	visible_cells: Dictionary = {}
) -> Dictionary:
	if player == null or art == null or grid == null:
		return {}

	var stm_bd := StatResolver.resolve_art_stamina_cost(player, art)
	var time_bd := StatResolver.resolve_art_time_cost(player, art)
	var stm_cost := int(stm_bd.get("final_value", art.stamina_cost))
	var time_cost := int(time_bd.get("final_value", art.time_cost))
	var cur_stm := player.stamina.current_stamina if player.stamina != null else 100
	var max_stm := player.stamina.max_stamina if player.stamina != null else 100
	var stm_after := maxi(0, cur_stm - stm_cost)
	var exertion_warn := _exertion_threshold_warning(stm_after, max_stm)

	var weapon := _resolve_art_weapon(art)
	var affected := WeaponArtResolver.compute_affected_cells(grid, player.grid_pos, target_cell, art)
	var target_actor: Actor = grid.get_actor_at(target_cell)
	if target_actor == null:
		for c in affected:
			var a := grid.get_actor_at(c)
			if a != null and not a.is_player and not a.is_dead:
				target_actor = a
				break

	var opp := CombatOpportunityService.evaluate_action_window(player, enemies, time_cost, target_actor, global_tick, visible_cells, art)

	if art.targeting_shape in [&"self_guard", &"self_lane"] or target_actor == null or target_actor.is_player:
		var def_summary := "Sets directional %s" % (art.role_label)
		if art.parry_window_ticks > 0:
			def_summary = "Parry window active (%dt) — nullifies incoming frontal attacks & staggers/opens" % art.parry_window_ticks
		elif art.sets_guard_turns > 0:
			def_summary = "Mitigates frontal attacks by %d%% for %d pulses" % [roundi(art.mitigation_ratio * 100.0), art.sets_guard_turns]
		elif art.sets_brace_turns > 0:
			def_summary = "Intercepts enemies stepping into braced 2-tile lane before their hit"
		return {
			"is_attack": false,
			"art_id": String(art.id),
			"art_name": art.display_name,
			"target_name": target_actor.data.display_name if target_actor != null else "Directional Stance",
			"zone_id": "",
			"zone_name": "Self / Direction",
			"damage_min": 0,
			"damage_max": 0,
			"damage_channel": String(art.damage_channel),
			"confidence_range": "100%",
			"likely_injury_text": def_summary,
			"armour_note": "",
			"stamina_cost": stm_cost,
			"stamina_after": stm_after,
			"exertion_warning": exertion_warn,
			"time_cost": time_cost,
			"player_ready_tick": int(opp.get("player_ready_tick", global_tick + time_cost)),
			"opportunity": opp,
			"uncertainty_sources": [],
			"hit_factors": [],
		}

	var eff_zone := target_region if target_region != "" else ""
	var rec_zone := AnatomicalHitResolver.get_recommended_zone_for_intent(player, target_actor, art)
	var zone_eval := AnatomicalHitResolver.evaluate_zone_targetability(player, target_actor, eff_zone, art)
	var zone_name := String(zone_eval.get("zone_name", "Auto"))
	var preview_zone_id := eff_zone
	if preview_zone_id == "" and target_actor.anatomy_state != null:
		preview_zone_id = BodyConditionResolver.pick_struck_region(target_actor.anatomy_state, player.grid_pos, target_actor.grid_pos, target_actor.facing, art, "")
		if preview_zone_id != "":
			zone_name = "Auto (~%s)" % String(target_actor.anatomy_state.get_region(preview_zone_id).get("display_name", preview_zone_id))

	var hit_info := AnatomicalHitResolver.compute_hit_chance(player, target_actor, eff_zone, art)
	var dmg_info := AnatomicalHitResolver.compute_damage_profile(player, target_actor, preview_zone_id, art, weapon, 0)
	var zone_effect := ""
	if target_actor.anatomy_state != null and preview_zone_id != "":
		zone_effect = AnatomyCapabilityService.get_region_consequence(target_actor.anatomy_state.get_region(preview_zone_id))
	var unc: Array[String] = []
	for u in (hit_info.get("uncertainty_sources", []) as Array):
		unc.append(String(u))
	if not bool(zone_eval.get("targetable", true)):
		unc.append(String(zone_eval.get("reason", "Zone blocked")))

	return {
		"is_attack": true,
		"art_id": String(art.id),
		"art_name": art.display_name,
		"target_name": target_actor.data.display_name,
		"zone_id": preview_zone_id,
		"zone_name": zone_name,
		"zone_effect": zone_effect,
		"injury_prediction": dmg_info.get("injury_prediction", {}),
		"recommended_zone": rec_zone,
		"zone_blocked": not bool(zone_eval.get("targetable", true)),
		"zone_block_reason": String(zone_eval.get("reason", "")),
		"damage_min": int(dmg_info["min_damage"]),
		"damage_max": int(dmg_info["max_damage"]),
		"damage_channel": String(dmg_info["channel"]),
		"confidence_range": String(hit_info["confidence_range"]),
		"hit_factors": hit_info.get("factors", []),
		"integ_loss_min": int(dmg_info["integ_loss_min"]),
		"integ_loss_max": int(dmg_info["integ_loss_max"]),
		"likely_injury_text": String(dmg_info["likely_injury_text"]),
		"armour_note": String(dmg_info["armor_note"]),
		"stamina_cost": stm_cost,
		"stamina_after": stm_after,
		"exertion_warning": exertion_warn,
		"time_cost": time_cost,
		"player_ready_tick": int(opp.get("player_ready_tick", global_tick + time_cost)),
		"opportunity": opp,
		"uncertainty_sources": unc,
	}


static func forecast_dash(
	grid: GridService,
	player: Actor,
	enemies: Array[Actor],
	dir: Vector2i,
	global_tick: int,
	visible_cells: Dictionary = {}
) -> Dictionary:
	var prev := MovementResolver.preview_dash(grid, player, dir)
	var cfg := MovementResolver.get_dash_config()
	var cur_stm := player.stamina.current_stamina if (player != null and player.stamina != null) else 100
	var max_stm := player.stamina.max_stamina if (player != null and player.stamina != null) else 100
	var stm_after := maxi(0, cur_stm - cfg.stamina_cost)
	var tcost := int(prev.get("time_cost", MovementResolver.get_dash_time_cost(player)))
	var opp := CombatOpportunityService.evaluate_action_window(player, enemies, tcost, null, global_tick, visible_cells, null)
	var dest: Vector2i = prev.get("destination", player.grid_pos)
	var threats := EnemyIntentService.get_prioritized_threats(enemies, player, global_tick, visible_cells)
	var threat_note := "Clear landing outside enemy threat lanes"
	for th in threats:
		var tcells: Array = (th["intent"] as Dictionary).get("target_cells", [])
		if tcells.has(dest):
			threat_note = "WARNING: Destination %s is inside %s's target lane!" % [dest, (th["actor"] as Actor).data.display_name]
			break
	return {
		"valid": bool(prev.get("valid", false)),
		"reason": String(prev.get("reason", "")),
		"destination": dest,
		"path": prev.get("path", []),
		"stamina_cost": cfg.stamina_cost,
		"stamina_after": stm_after,
		"exertion_warning": _exertion_threshold_warning(stm_after, max_stm),
		"time_cost": tcost,
		"opportunity": opp,
		"threat_note": threat_note,
	}


static func _exertion_threshold_warning(stm_after: int, max_stm: int) -> String:
	var ratio := float(stm_after) / float(maxi(1, max_stm))
	if ratio <= 0.20:
		return "Crosses into Winded (<=20%% Stm: +15%% action delay cap until Breath)"
	if ratio <= 0.50:
		return "Strained pool (21–50%% Stm remaining)"
	return ""


static func _resolve_art_weapon(art: WeaponArtData) -> WeaponData:
	if art == null:
		return CampaignState.get_primary_weapon()
	var w := ContentRegistry.get_weapon(StringName("buckler_shield" if art.weapon_family == &"small_shield" else ("riot_shield" if art.weapon_family == &"large_shield" else String(CampaignState.run_equipped_primary_weapon))))
	if art.weapon_family == &"unarmed" or w == null or w.weapon_family != art.weapon_family:
		for wid_res: WeaponData in ContentRegistry.get_all_weapons():
			if wid_res.weapon_family == art.weapon_family:
				return wid_res
	return w


static func format_compact_bbcode(f: Dictionary) -> String:
	if f.is_empty():
		return ""
	var opp: Dictionary = f.get("opportunity", {})
	var lines: Array[String] = []
	if bool(f.get("is_attack", false)):
		lines.append("[b]%s → %s[/b]" % [String(f["art_name"]), String(f["target_name"])])
		var rz: Dictionary = f.get("recommended_zone", {})
		var rz_id := String(rz.get("zone_id", ""))
		var aimed_id := String(f.get("zone_id", ""))
		if rz_id != "" and rz_id != aimed_id:
			lines.append("[color=#62d8e8]Weak point: %s — %s[/color]" % [String(rz.get("zone_name", rz_id)), _short_reason(String(rz.get("reason", "")))])
		var aimed := String(f.get("zone_name", ""))
		if aimed != "":
			lines.append("[color=#e8bc52]Aiming: %s[/color]" % aimed)
		var effect := String(f.get("zone_effect", ""))
		if effect != "":
			lines.append("[color=#8f97a3]%s[/color]" % effect)
		if bool(f.get("zone_blocked", false)):
			lines.append("[color=#e86652]%s[/color]" % String(f["zone_block_reason"]))
		else:
			lines.append(_hit_prose(f))
			var inj := _injury_prose(f)
			if inj != "":
				lines.append(inj)
	else:
		lines.append("[b]%s[/b]: %s" % [String(f["art_name"]), String(f["likely_injury_text"])])

	var cost := "Costs %d stamina" % int(f.get("stamina_cost", 0))
	if int(f.get("stamina_after", 0)) > 0:
		cost += " (%d left)" % int(f["stamina_after"])
	cost += ", ready in %d ticks." % int(f.get("time_cost", 0))
	lines.append(cost)
	var ex_prose := _exertion_prose(String(f.get("exertion_warning", "")))
	if ex_prose != "":
		lines.append("[color=#e8bc52]%s[/color]" % ex_prose)
	var summary := String(opp.get("summary", ""))
	if summary != "":
		var sev := String(opp.get("severity", "safe"))
		var col := "#52d88e" if sev in ["safe", "opening"] else ("#e8bc52" if sev == "warning" else "#e85252")
		lines.append("[color=%s]%s[/color]" % [col, summary])
	return "\n".join(lines)


static func _hit_prose(f: Dictionary) -> String:
	var pct := _parse_low_pct(String(f.get("confidence_range", "")))
	var line := "A clean hit is very likely."
	if pct < 45:
		line = "You may miss."
	elif pct < 65:
		line = "This is a risky swing."
	elif pct < 85:
		line = "You should connect."
	var armor := String(f.get("armour_note", "")).to_lower()
	if armor.contains("unarmour"):
		line += " No armour there — full force."
	elif armor.contains("bypass"):
		line += " Your strike should punch through its armour."
	elif armor.contains("mitigat"):
		line += " Its armour will blunt some of the blow."
	return line


static func _injury_prose(f: Dictionary) -> String:
	var pred: Dictionary = f.get("injury_prediction", {})
	if pred.is_empty():
		return ""
	var parts: Array[String] = []
	var next := String(pred.get("next_state", ""))
	if next != "":
		var zname := String(pred.get("zone_name", f.get("zone_name", "the body part")))
		var word := _state_word(next)
		if bool(pred.get("likely", false)):
			parts.append("A solid hit should leave the %s %s." % [zname, word])
		else:
			parts.append("It could leave the %s %s." % [zname, word])
	var bleed := int(pred.get("bleeding", 0))
	if bleed > 0:
		var bword := "light"
		if bleed >= 3:
			bword = "heavy"
		elif bleed == 2:
			bword = "moderate"
		parts.append("It will likely cause %s bleeding." % bword)
	if bool(pred.get("staggered", false)):
		parts.append("It may stagger the creature.")
	if String(pred.get("interrupt", "")).contains("Can Interrupt"):
		parts.append("It can interrupt its wind-up.")
	return " ".join(parts)


static func _state_word(st: String) -> String:
	match st:
		"strained": return "strained"
		"impaired": return "damaged"
		"severely_impaired": return "severely damaged"
		"critical": return "critical"
		"disabled": return "disabled"
		"destroyed": return "destroyed"
	return st.replace("_", " ")


static func _parse_low_pct(text: String) -> int:
	var digits := ""
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		if ch >= "0" and ch <= "9":
			digits += ch
		elif digits != "":
			break
	return int(digits) if digits != "" else 100


static func _short_reason(reason: String) -> String:
	var s := reason.replace(" (already damaged)", "")
	var guarded := s.find(" [guarded")
	if guarded > 0:
		s = s.substr(0, guarded)
	return s


static func _exertion_prose(warning: String) -> String:
	if warning == "":
		return ""
	if warning.contains("Winded"):
		return "This pushes you into Winded — you will recover slowly."
	if warning.contains("Strained"):
		return "This leaves you Strained."
	return ""
