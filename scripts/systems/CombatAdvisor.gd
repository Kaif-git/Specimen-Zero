class_name CombatAdvisor
extends RefCounted

## Non-executing tactical recommendation advisor.
## Scores strictly legal, currently affordable candidate actions using threat,
## interruption, evasion, timing, and stamina margin — never auto-plays.


static func recommend(
	grid: GridService,
	player: Actor,
	enemies: Array[Actor],
	global_tick: int,
	visible_cells: Dictionary = {}
) -> Dictionary:
	if grid == null or player == null or player.is_dead:
		return {"has_suggestion": false, "title": "No clear best response", "reason": "Waiting for input.", "debug_scores": []}

	var threats := EnemyIntentService.get_prioritized_threats(enemies, player, global_tick, visible_cells)
	var cur_stm := player.stamina.current_stamina if player.stamina != null else 100
	var max_stm := player.stamina.max_stamina if player.stamina != null else 100
	var candidates: Array[Dictionary] = []

	# 1. Check Recover Stamina if stamina low and safe window exists
	if float(cur_stm) <= float(max_stm) * 0.25:
		var rec_t := int(StatResolver.resolve_recover_stamina_timing(player).get("final_value", 90))
		var safe_rec := threats.is_empty() or int(threats[0]["resolution_tick"]) > (global_tick + rec_t)
		var sc := 36.0 if safe_rec else 6.0
		candidates.append({
			"action_kind": &"recover_stamina",
			"action_id": &"recover_stamina",
			"title": "Suggested: Catch Breath [F]",
			"reason": "Low stamina (%d/%d) with safe %dt recovery window before threats." % [cur_stm, max_stm, rec_t] if safe_rec else "Low stamina; watch incoming attack first.",
			"score": sc,
		})

	# 2. Check legal movement / Dash escape from imminent threat cells
	var standing_in_threat: Array[Dictionary] = []
	for th in threats:
		var tcells: Array = (th["intent"] as Dictionary).get("target_cells", [])
		if tcells.has(player.grid_pos):
			standing_in_threat.append(th)

	if not standing_in_threat.is_empty():
		var first_th := standing_in_threat[0]
		var th_actor: Actor = first_th["actor"]
		var th_intent: Dictionary = first_th["intent"]
		var rem_t := int(first_th["remaining_ticks"])
		# Try cardinal steps first (free stamina!)
		for pair in [[Vector2i(0, -1), "North"], [Vector2i(0, 1), "South"], [Vector2i(-1, 0), "West"], [Vector2i(1, 0), "East"]]:
			var dir: Vector2i = pair[0]
			var cand := player.grid_pos + dir
			if grid.is_walkable(cand) and grid.get_actor_at(cand) == null:
				var hits_cell := (th_intent.get("target_cells", []) as Array).has(cand)
				if not hits_cell and rem_t > 20:
					var dist_bonus := 0.4 if GridService.chebyshev(cand, th_actor.grid_pos) > GridService.chebyshev(player.grid_pos, th_actor.grid_pos) else 0.0
					candidates.append({
						"action_kind": &"move",
						"action_id": &"step",
						"target_cell": cand,
						"title": "Suggested: Step %s (Evade)" % String(pair[1]),
						"reason": "Steps clear of %s's %s (%dt left, 0 Stm -> leaves enemy Recovering for counter!)." % [th_actor.data.display_name, String(th_intent.get("display_name", "")), rem_t],
						"score": 52.0 + dist_bonus,
					})
		# Try Dash if step isn't enough or clears multiple danger cells
		var d_cfg := MovementResolver.get_dash_config()
		if cur_stm >= d_cfg.stamina_cost:
			for pair in [[Vector2i(0, -1), "North"], [Vector2i(0, 1), "South"], [Vector2i(-1, 0), "West"], [Vector2i(1, 0), "East"]]:
				var dir: Vector2i = pair[0]
				var dp := MovementResolver.preview_dash(grid, player, dir)
				if bool(dp.get("valid", false)):
					var dest: Vector2i = dp["destination"]
					var clear_all := true
					for th in standing_in_threat:
						if ((th["intent"] as Dictionary).get("target_cells", []) as Array).has(dest):
							clear_all = false
							break
					if clear_all and (dp.get("path", []) as Array).size() >= 2:
						candidates.append({
							"action_kind": &"dash",
							"action_id": &"dash_default",
							"target_cell": dest,
							"title": "Suggested: Dash %s" % String(pair[1]),
							"reason": "Escapes %s's %s lane cleanly before impact." % [th_actor.data.display_name, String(th_intent.get("display_name", ""))],
							"score": 47.0,
						})

	# 3. Check Weapon Arts & Active Defences against visible enemies (timing-aware!)
	var arts := WeaponArtResolver.get_combat_bar_weapon_arts(player)
	for art in arts:
		var st_c := WeaponArtResolver.get_effective_stamina_cost(player, art)
		if cur_stm < st_c:
			continue
		var t_c := WeaponArtResolver.get_effective_time_cost(player, art)
		if art.targeting_shape in [&"self_guard", &"self_lane"] and not standing_in_threat.is_empty():
			var imp_en: Actor = standing_in_threat[0]["actor"]
			var g_dir := Vector2i(signi(imp_en.grid_pos.x - player.grid_pos.x), signi(imp_en.grid_pos.y - player.grid_pos.y))
			if GridService.chebyshev(imp_en.grid_pos, player.grid_pos) == 1 and g_dir != Vector2i.ZERO:
				var sc := 56.0 if art.parry_window_ticks > 0 else 44.0
				candidates.append({
					"action_kind": &"weapon_art",
					"action_id": art.id,
					"target_cell": player.grid_pos + g_dir,
					"title": "Suggested: %s (%s)" % [art.display_name, _dir_label(g_dir)],
					"reason": "Parries incoming %s & opens enemy cleanly!" % String((standing_in_threat[0]["intent"] as Dictionary).get("display_name", "strike")) if art.parry_window_ticks > 0 else "Blocks incoming hit inside shield arc.",
					"score": sc,
				})
			continue

		for en in enemies:
			if not is_instance_valid(en) or en.is_dead:
				continue
			if not visible_cells.is_empty() and not visible_cells.has(en.grid_pos):
				continue
			var v := WeaponArtResolver.validate_art_target(grid, player, art, en.grid_pos, visible_cells)
			if not bool(v.get("valid", false)):
				continue

			var opp := CombatOpportunityService.evaluate_action_window(player, enemies, t_c, en, global_tick, visible_cells, art)
			var sev := String(opp.get("severity", "safe"))
			var rec_z := AnatomicalHitResolver.get_recommended_zone_for_intent(player, en, art)
			var dmg_prof := AnatomicalHitResolver.compute_damage_profile(player, en, String(rec_z.get("zone_id", "")), art, null)
			var kills_cleanly := int(dmg_prof.get("min_damage", 0)) >= en.current_hp
			var is_evade_art := art.movement_pattern in [&"retreat_step", &"disengage", &"pass_through"]
			var rem_w := int(en.current_intent.get("windup_remaining_ticks", 999))
			var stops_threat_now := kills_cleanly or is_evade_art or (art.interrupt_power > 0 and en.combat_state == "WINDING_UP" and bool(en.current_intent.get("interruptible", false)) and t_c < rem_w and threats.size() <= 1)

			var sc := 22.0 + float(art.damage_multiplier * 12.0 + art.base_damage_bonus) * 0.55 - float(t_c) * 0.05
			var reason := "Safe %dt strike vs %s." % [t_c, en.data.display_name]
			if sev == "danger" and not stops_threat_now:
				# NEVER suggest a slow trade attack when standing in imminent danger!
				sc -= 60.0
				reason = "Unsafe (%dt): enemy attack resolves first — evade, guard, or interrupt!" % t_c
			elif sev == "warning" and not is_evade_art and not kills_cleanly:
				sc -= 14.0
				reason = "Tight timing (%dt): enemy may recover/act right after." % t_c
			elif kills_cleanly:
				sc += 34.0
				reason = "Lethal finish on %s before counter!" % en.data.display_name
			elif stops_threat_now and art.interrupt_power > 0 and en.combat_state == "WINDING_UP":
				sc += 34.0
				reason = "Interrupts %s's %s cleanly (%dt left)!" % [en.data.display_name, String(en.current_intent.get("display_name", "")), rem_w]
			elif en.combat_state in ["PARRIED", "STAGGERED", "RECOVERING"] and t_c <= maxi(30, en.combat_state_until_tick - global_tick):
				sc += 28.0
				reason = "SAFE COUNTER: %s is %s (%dt window)!" % [en.data.display_name, en.combat_state.capitalize(), maxi(0, en.combat_state_until_tick - global_tick)]
			if not rec_z.is_empty() and sc > 0.0:
				reason += " Target ★ %s." % String(rec_z.get("zone_name", ""))
			candidates.append({
				"action_kind": &"weapon_art",
				"action_id": art.id,
				"target_cell": en.grid_pos,
				"title": "Suggested: %s -> %s" % [art.display_name, en.data.display_name],
				"reason": reason,
				"score": sc,
			})

	# If standing adjacent to an un-committed enemy without a safe attack or evade art, recommend Wait/Guard/Step back
	if standing_in_threat.is_empty():
		for en in enemies:
			if is_instance_valid(en) and not en.is_dead and GridService.chebyshev(player.grid_pos, en.grid_pos) == 1 and en.combat_state == "FREE" and en.next_ready_tick < global_tick + 70:
				candidates.append({
					"action_kind": &"wait",
					"action_id": &"wait",
					"title": "Suggested: Space Back / Guard",
					"reason": "%s is ready soon (T%d) — bait windup first so you can dodge & counter hitlessly." % [en.data.display_name, en.next_ready_tick],
					"score": 26.0,
				})
				break

	if candidates.is_empty():
		return {"has_suggestion": false, "title": "No clear best response", "reason": "No immediate threat or legal target in range.", "debug_scores": []}

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)
	var top := candidates[0]
	if candidates.size() >= 2 and String(candidates[0].get("action_kind", "")) != String(candidates[1].get("action_kind", "")) and absf(float(candidates[0]["score"]) - float(candidates[1]["score"])) < 2.0 and threats.size() >= 2:
		return {
			"has_suggestion": false,
			"title": "No clear best response",
			"reason": "Multiple threats overlapping (%d active) — weigh evasion vs interrupt." % threats.size(),
			"debug_scores": candidates.slice(0, 4),
		}
	return {
		"has_suggestion": true,
		"title": String(top["title"]),
		"reason": String(top["reason"]),
		"action_kind": top["action_kind"],
		"action_id": top["action_id"],
		"target_cell": top.get("target_cell", Vector2i(-999, -999)),
		"score": float(top["score"]),
		"debug_scores": candidates.slice(0, 4),
	}


static func _dir_label(d: Vector2i) -> String:
	if d == Vector2i(0, -1): return "North"
	if d == Vector2i(0, 1): return "South"
	if d == Vector2i(-1, 0): return "West"
	if d == Vector2i(1, 0): return "East"
	return "Front"
