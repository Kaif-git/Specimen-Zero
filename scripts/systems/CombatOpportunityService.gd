class_name CombatOpportunityService
extends RefCounted

## Computes exact opportunity windows, parry/interrupt eligibility, and
## intervening action timing directly from the shared integer TickScheduler.


static func evaluate_action_window(
	player: Actor,
	enemies: Array[Actor],
	action_time_cost: int,
	target_actor: Actor,
	global_tick: int,
	visible_cells: Dictionary = {},
	selected_art: WeaponArtData = null
) -> Dictionary:
	var player_ready := global_tick + maxi(1, action_time_cost)
	var threats := EnemyIntentService.get_prioritized_threats(enemies, player, global_tick, visible_cells)

	var incoming_before: Array[String] = []
	var contest_before: Array[String] = []
	for th in threats:
		var en: Actor = th["actor"]
		var res_t := int(th["resolution_tick"])
		var rem_t := maxi(0, res_t - global_tick)
		var intent: Dictionary = th["intent"]
		if res_t < player_ready:
			incoming_before.append("%s's %s lands in %dt (before you recover at T%d)" % [
				en.data.display_name, String(intent.get("display_name", "Attack")), rem_t, player_ready
			])
		elif res_t == player_ready:
			contest_before.append("%s resolves at T%d simultaneously" % [en.data.display_name, res_t])

	for en in enemies:
		if not is_instance_valid(en) or en.is_dead:
			continue
		var vis := visible_cells.is_empty() or visible_cells.has(en.grid_pos)
		if not vis and not en.alerted:
			continue
		if not en.current_intent.is_empty():
			continue # already handled above
		if en.next_ready_tick < player_ready and GridService.manhattan(player.grid_pos, en.grid_pos) <= 4:
			contest_before.append("%s can act at T%d before your next turn (T%d)" % [en.data.display_name, en.next_ready_tick, player_ready])

	var opp_labels: Array[String] = []
	var summary := "Safe window: no enemy acts before your next turn"
	var severity := "safe" # safe | opening | warning | danger

	if target_actor != null and is_instance_valid(target_actor) and not target_actor.is_dead:
		EnemyIntentService.refresh_intent_phase(target_actor, global_tick)
		match target_actor.combat_state:
			"PARRIED":
				var rem_p := maxi(0, target_actor.combat_state_until_tick - global_tick)
				opp_labels.append("Parried until T%d (%dt left) — free counter" % [target_actor.combat_state_until_tick, rem_p])
				summary = "Opening: %s is PARRIED for %dt; your action completes in %dt" % [target_actor.data.display_name, rem_p, action_time_cost]
				severity = "opening"
			"STAGGERED":
				var rem_s := maxi(0, target_actor.combat_state_until_tick - global_tick)
				opp_labels.append("Staggered until T%d (%dt left)" % [target_actor.combat_state_until_tick, rem_s])
				if player_ready <= target_actor.combat_state_until_tick:
					summary = "Opening: staggered %dt; your action (%dt) finishes before recovery!" % [rem_s, action_time_cost]
					severity = "opening"
			"RECOVERING":
				var rem_r := maxi(0, target_actor.combat_state_until_tick - global_tick)
				opp_labels.append("Enemy recovering until T%d (%dt left)" % [target_actor.combat_state_until_tick, rem_r])
				if player_ready <= target_actor.combat_state_until_tick:
					summary = "Opening: recovering %dt; your %dt action lands cleanly before next turn" % [rem_r, action_time_cost]
					severity = "opening"
				else:
					summary = "Recovering (%dt left), but full %dt action exposes you afterward" % [rem_r, action_time_cost]
					severity = "warning"
			"WINDING_UP":
				var rem_w := maxi(0, int(target_actor.current_intent.get("windup_remaining_ticks", 0)))
				if selected_art != null and selected_art.interrupt_power > 0 and bool(target_actor.current_intent.get("interruptible", false)):
					if action_time_cost <= rem_w or selected_art.shield_arc_mode == &"weapon_parry":
						opp_labels.append("Can interrupt now (%dt before impact)" % rem_w)
						severity = "opening"
				elif selected_art != null and selected_art.parry_window_ticks > 0:
					opp_labels.append("Parry window open (%dt until impact)" % rem_w)
					severity = "opening"
				else:
					opp_labels.append("Winding up (%dt to impact) — %s" % [rem_w, String(target_actor.current_intent.get("interrupt_conditions", ""))])
			"COMMITTED":
				var rem_c := maxi(0, int(target_actor.current_intent.get("windup_remaining_ticks", 0)))
				if selected_art != null and (selected_art.parry_window_ticks > 0 or selected_art.sets_guard_turns > 0):
					opp_labels.append("Parry/Guard window open vs committed attack (%dt)" % rem_c)
					severity = "opening"
				else:
					opp_labels.append("Too late to interrupt (Committed, %dt) — evade, guard, or parry" % rem_c)

	if not incoming_before.is_empty():
		summary = incoming_before[0]
		severity = "danger"
	elif not contest_before.is_empty() and severity == "safe":
		summary = contest_before[0]
		severity = "warning"

	return {
		"summary": summary,
		"severity": severity,
		"player_ready_tick": player_ready,
		"opportunity_labels": opp_labels,
		"incoming_before_ready": incoming_before,
		"contest_before_ready": contest_before,
		"threat_count": threats.size(),
	}
