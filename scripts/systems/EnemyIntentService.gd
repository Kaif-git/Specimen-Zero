class_name EnemyIntentService
extends RefCounted

## Manages structured EnemyIntent records, telegraph visibility/confidence levels,
## commitment transitions on the shared tick timeline, and crowd prioritization.

static var _intent_seq: int = 0


static func declare_intent(
	enemy: Actor,
	grid: GridService,
	action_id: String,
	display_name: String,
	target: Actor,
	target_cells: Array[Vector2i],
	pattern: String,
	base_force: int,
	accuracy_pct: int,
	damage_channel: StringName,
	windup_ticks: int,
	current_tick: int,
	opts: Dictionary = {}
) -> Dictionary:
	if enemy == null:
		return {}
	_intent_seq += 1
	var res_tick := current_tick + maxi(1, windup_ticks)
	var commit_frac := clampf(float(opts.get("commit_fraction", 0.65)), 0.25, 0.90)
	var commit_tick := current_tick + maxi(1, roundi(float(windup_ticks) * commit_frac))

	var zone_id := String(opts.get("target_body_zone", ""))
	var zone_label := String(opts.get("target_body_zone_label", ""))
	if zone_id == "" and zone_label == "":
		zone_label = "Targeting your position"

	var dmg_min := maxi(1, roundi(float(base_force) * 0.85))
	var dmg_max := maxi(dmg_min, roundi(float(base_force) * 1.15))
	var reach := int(opts.get("reach", 1))
	var rel_stats := _build_relevant_stats(action_id, base_force, accuracy_pct, windup_ticks, reach, opts)
	var is_boss_res := (enemy.data != null and enemy.data.is_boss) or enemy.has_tag(&"interrupt_resistant")
	var interruptible := not is_boss_res and bool(opts.get("interruptible", true))
	var int_cond := String(opts.get("interrupt_conditions", "Impact >= 18 Interrupt or Stagger" if interruptible else "Stagger or Evade/Parry (Stance resistant)"))

	var evade_dirs := _compute_evade_options(grid, target, target_cells)
	var threat_lvl := "high" if (dmg_max >= 14 or String(opts.get("status", "")) != "" or pattern == "charge") else ("medium" if dmg_max >= 9 else "low")
	var dir_vec: Vector2i = opts.get("dir", Vector2i.ZERO)
	if dir_vec == Vector2i.ZERO and target != null:
		dir_vec = Vector2i(signi(target.grid_pos.x - enemy.grid_pos.x), signi(target.grid_pos.y - enemy.grid_pos.y))

	var intent := {
		"intent_id": "int_%d" % _intent_seq,
		"actor_id": enemy.entity_id,
		"action_id": action_id,
		"display_name": display_name,
		"target_actor_id": target.entity_id if target != null else "",
		"target_cells": target_cells.duplicate(),
		"target_body_zone": zone_id,
		"target_body_zone_label": zone_label,
		"declared_tick": current_tick,
		"windup_total_ticks": maxi(1, windup_ticks),
		"commit_tick": commit_tick,
		"expected_resolution_tick": res_tick,
		"windup_remaining_ticks": maxi(0, res_tick - current_tick),
		"attack_profile": {
			"base_force": base_force,
			"damage_min": dmg_min,
			"damage_max": dmg_max,
			"damage_channel": String(damage_channel),
			"accuracy_pct": clampi(accuracy_pct, 15, 98),
			"posture_damage": int(opts.get("posture_damage", maxi(8, base_force))),
			"shape": pattern,
			"reach": reach,
			"status": String(opts.get("status", "")),
			"dir": dir_vec,
		},
		"relevant_stats": rel_stats,
		"interruptible": interruptible,
		"interrupt_conditions": int_cond,
		"evade_options": evade_dirs,
		"confidence": String(opts.get("confidence", "observed")),
		"telegraph_stage": "WINDING_UP",
		"threat_level": threat_lvl,
		"recovery_ticks": int(opts.get("recovery_ticks", maxi(75, roundi(float(windup_ticks) * 0.85)))),
	}

	enemy.current_intent = intent
	enemy.pending_telegraph = {
		"intent_id": intent["intent_id"],
		"attack_id": action_id,
		"pattern": pattern,
		"label": display_name,
		"cells": target_cells.duplicate(),
		"damage": base_force,
		"damage_channel": String(damage_channel),
		"accuracy_pct": clampi(accuracy_pct, 15, 98),
		"target_body_zone": zone_id,
		"target_body_zone_label": zone_label,
		"status": String(opts.get("status", "")),
		"dir": dir_vec,
	}
	enemy.combat_state = "WINDING_UP"
	enemy.combat_state_until_tick = res_tick
	enemy.combat_state_source = display_name
	enemy.ai_state = "telegraphing"
	enemy.intent_text = "%s (%dt)" % [display_name, maxi(0, res_tick - current_tick)]
	enemy.record_history(current_tick, "Intent: %s" % display_name, "Resolves T%d | %d-%d dmg" % [res_tick, dmg_min, dmg_max])
	return intent


static func refresh_intent_phase(enemy: Actor, current_tick: int, player_sees: bool = true) -> void:
	if enemy == null or enemy.is_dead:
		return
	if not enemy.current_intent.is_empty():
		var res_t := int(enemy.current_intent.get("expected_resolution_tick", current_tick))
		var commit_t := int(enemy.current_intent.get("commit_tick", res_t))
		var rem := maxi(0, res_t - current_tick)
		enemy.current_intent["windup_remaining_ticks"] = rem
		enemy.current_intent["confidence"] = "observed" if player_sees else ("inferred" if enemy.has_last_known_player_pos else "hidden")
		if current_tick >= commit_t and enemy.combat_state == "WINDING_UP":
			enemy.combat_state = "COMMITTED"
			enemy.current_intent["telegraph_stage"] = "COMMITTED"
			enemy.current_intent["interruptible"] = false
			enemy.current_intent["interrupt_conditions"] = "Too late to interrupt (Committed) — evade, shield, or parry"
		else:
			enemy.current_intent["telegraph_stage"] = enemy.combat_state
		enemy.intent_text = "%s (%dt)" % [String(enemy.current_intent.get("display_name", "Attack")), rem]
	elif enemy.combat_state in ["RECOVERING", "STAGGERED", "PARRIED"] and current_tick >= enemy.combat_state_until_tick:
		enemy.combat_state = "FREE"
		enemy.combat_state_until_tick = 0
		enemy.combat_state_source = ""


static func clear_intent(enemy: Actor, new_state: String = "FREE", until_tick: int = 0, source: String = "") -> void:
	if enemy == null:
		return
	enemy.current_intent.clear()
	enemy.pending_telegraph.clear()
	enemy.combat_state = new_state
	enemy.combat_state_until_tick = until_tick
	enemy.combat_state_source = source
	if new_state == "RECOVERING":
		enemy.recovery_until_tick = until_tick
		enemy.ai_state = "recovering"
		enemy.intent_text = "Recovering (%s)" % source if source != "" else "Recovering"
	elif new_state == "PARRIED":
		enemy.recovery_until_tick = until_tick
		enemy.ai_state = "parried"
		enemy.intent_text = "PARRIED (%s)" % source
	elif new_state == "STAGGERED":
		enemy.ai_state = "staggered"
		enemy.intent_text = "STAGGERED (%s)" % source
	elif new_state == "DISABLED":
		enemy.ai_state = "disabled"
		enemy.intent_text = "Stasis Disabled"
	else:
		enemy.ai_state = "ready"


static func _build_relevant_stats(action_id: String, force: int, acc: int, windup: int, reach: int, opts: Dictionary) -> Array[Dictionary]:
	var stats: Array[Dictionary] = []
	stats.append({"label": "Attack Force", "value": "%d (%s)" % [force, String(opts.get("force_formula_note", "species attack"))] })
	stats.append({"label": "Accuracy", "value": "%d%%" % clampi(acc, 15, 98)})
	stats.append({"label": "Wind-up", "value": "%d ticks" % windup})
	if reach > 1 or action_id.contains("line") or action_id.contains("lob"):
		stats.append({"label": "Reach", "value": "%d cells" % reach})
	var st := String(opts.get("status", ""))
	if st != "":
		stats.append({"label": "Effect", "value": st.capitalize()})
	return stats


static func _compute_evade_options(grid: GridService, target: Actor, danger_cells: Array[Vector2i]) -> Array[String]:
	var out: Array[String] = []
	if grid == null or target == null:
		return out
	var dirs := [
		[Vector2i(0, -1), "North"],
		[Vector2i(0, 1), "South"],
		[Vector2i(-1, 0), "West"],
		[Vector2i(1, 0), "East"],
	]
	for d in dirs:
		var cand: Vector2i = target.grid_pos + (d[0] as Vector2i)
		if grid.is_walkable(cand) and not danger_cells.has(cand):
			out.append("Step %s" % String(d[1]))
	if out.is_empty():
		out.append("Dash / Guard / Interrupt (adjacent cells threatened)")
	return out


static func get_prioritized_threats(enemies: Array[Actor], player: Actor, current_tick: int, visible_cells: Dictionary) -> Array[Dictionary]:
	var threats: Array[Dictionary] = []
	for en in enemies:
		if not is_instance_valid(en) or en.is_dead:
			continue
		var is_vis := visible_cells.is_empty() or visible_cells.has(en.grid_pos)
		if not is_vis and not en.alerted:
			continue
		refresh_intent_phase(en, current_tick, is_vis)
		if en.current_intent.is_empty():
			continue
		var intent := en.current_intent
		var cells: Array = intent.get("target_cells", [])
		var threatens_player := (player != null and (cells.has(player.grid_pos) or GridService.manhattan(en.grid_pos, player.grid_pos) <= 3))
		if not threatens_player:
			continue
		var t_score := 0 if String(intent.get("threat_level", "low")) == "low" else (1 if String(intent.get("threat_level", "low")) == "medium" else 2)
		threats.append({
			"actor": en,
			"intent": intent,
			"remaining_ticks": int(intent.get("windup_remaining_ticks", 0)),
			"resolution_tick": int(intent.get("expected_resolution_tick", current_tick)),
			"threat_score": t_score,
			"visible": is_vis,
		})
	threats.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["resolution_tick"]) != int(b["resolution_tick"]):
			return int(a["resolution_tick"]) < int(b["resolution_tick"])
		return int(a["threat_score"]) > int(b["threat_score"])
	)
	return threats


static func format_intent_summary(enemy: Actor, intent: Dictionary, current_tick: int) -> String:
	if enemy == null or intent.is_empty():
		return ""
	var rem := maxi(0, int(intent.get("expected_resolution_tick", current_tick)) - current_tick)
	var prof: Dictionary = intent.get("attack_profile", {})
	var zone_lbl := String(intent.get("target_body_zone_label", "Your position"))
	var lines: Array[String] = []
	lines.append("%s — %s [%s]" % [enemy.data.display_name.to_upper(), String(intent.get("display_name", "Attack")), String(intent.get("telegraph_stage", "WINDING_UP"))])
	lines.append("Target: %s" % zone_lbl)
	lines.append("Expected impact: in %d ticks | Power: %d-%d (%s) | Accuracy: %d%%" % [
		rem, int(prof.get("damage_min", 1)), int(prof.get("damage_max", 1)), String(prof.get("damage_channel", "physical")), int(prof.get("accuracy_pct", 80))
	])
	var stat_parts: Array[String] = []
	for rs in (intent.get("relevant_stats", []) as Array):
		var rd: Dictionary = rs
		stat_parts.append("%s: %s" % [String(rd.get("label", "")), String(rd.get("value", ""))])
	if not stat_parts.is_empty():
		lines.append("Relevant: %s" % " | ".join(stat_parts))
	lines.append("Interruptible: %s" % String(intent.get("interrupt_conditions", "")))
	var ev_opts: Array = intent.get("evade_options", [])
	if not ev_opts.is_empty():
		lines.append("Options: %s" % ", ".join(ev_opts))
	return "\n".join(lines)
