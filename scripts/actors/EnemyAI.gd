class_name EnemyAI
extends Node

signal log_message(msg: String)

var grid: GridService
var combat: CombatResolver
var hazards: HazardSystem
var get_tick_cb: Callable


func setup(p_grid: GridService, p_combat: CombatResolver, p_hazards: HazardSystem = null, p_get_tick_cb: Callable = Callable()) -> void:
	grid = p_grid
	combat = p_combat
	hazards = p_hazards
	get_tick_cb = p_get_tick_cb


func _now_tick() -> int:
	if get_tick_cb.is_valid():
		return int(get_tick_cb.call())
	return 0


func take_turn(enemy: Actor, player: Actor) -> void:
	if enemy == null or enemy.is_dead or player == null or player.is_dead:
		return

	var now_t := _now_tick()
	if enemy.has_status("disabled"):
		EnemyIntentService.clear_intent(enemy, "DISABLED", 0, "Stasis")
		return

	if enemy.has_status("staggered"):
		EnemyIntentService.clear_intent(enemy, "STAGGERED", now_t + 75, "Staggered")
		enemy.set_meta("next_action_delay_override", 75)
		return

	var caps := AnatomyCapabilityService.evaluate_actor_capabilities(enemy)
	var blind := bool(caps.get("blind", false))
	var dist := GridService.manhattan(enemy.grid_pos, player.grid_pos)
	var sees_player := dist <= enemy.get_sight_range() and grid.has_line_of_sight(enemy.grid_pos, player.grid_pos, false)
	var bp := RelationshipResolver.get_behavior_profile(enemy)
	var rel_p := RelationshipResolver.get_relationship(enemy, player)
	var can_aggro := (not bp.ignores_neutral_player) or (rel_p in [&"hostile", &"rival"]) or (enemy.current_motive == &"alarm_response")
	if sees_player and can_aggro:
		enemy.alerted = true
		if not blind:
			enemy.has_last_known_player_pos = true
			enemy.last_known_player_pos = player.grid_pos
	if blind:
		# Destroyed sensory tissue cannot keep a fix on the player.
		enemy.has_last_known_player_pos = false

	if enemy.data.is_boss and not blind:
		var boss_room := grid.get_room_at(enemy.grid_pos)
		var player_room := grid.get_room_at(player.grid_pos)
		if boss_room != null and player_room == boss_room and sees_player:
			enemy.alerted = true
			enemy.has_last_known_player_pos = true
			enemy.last_known_player_pos = player.grid_pos

	# Phase 4: Evaluate motives, non-hostile directives, predator-prey hunting, and hazard avoidance
	var all_actors: Array = grid.actors_by_cell.values() if grid != null else []
	if enemy.current_intent.is_empty():
		var m_res := MotiveAIService.evaluate_pre_combat_motive(enemy, all_actors, player, grid, hazards, combat, caps, now_t)
		if bool(m_res.get("handled", false)):
			return

	if not enemy.alerted:
		EnemyIntentService.clear_intent(enemy, "FREE")
		enemy.ai_state = "idle"
		enemy.intent_text = "Dormant"
		return

	# If an intent was declared and has reached its resolution tick, resolve it BEFORE anything else
	if not enemy.current_intent.is_empty():
		var res_t := int(enemy.current_intent.get("expected_resolution_tick", now_t))
		if now_t >= res_t:
			_resolve_declared_intent(enemy, player, caps, now_t, sees_player)
			return

	EnemyIntentService.refresh_intent_phase(enemy, now_t, sees_player)

	if not sees_player and enemy.has_last_known_player_pos and enemy.grid_pos == enemy.last_known_player_pos:
		enemy.has_last_known_player_pos = false

	# Injury adaptation: cautious retreat or broken locomotion stops flanking
	if enemy.behavior_trait == "cautious" and sees_player and not enemy.data.is_boss and enemy.pending_telegraph.is_empty():
		var bst := enemy.get_overall_body_status()
		var bt := String(bst.get("tier", "operational"))
		if bt in ["severely_impaired", "critical"] and dist <= 2:
			if _retreat_one_step(enemy, player, dist):
				enemy.ai_state = "cautious_retreat"
				enemy.intent_text = "Retreating (Impaired)"
				return

	var eff_behaviour := enemy.data.behaviour_id
	if enemy.behavior_trait == "flanker" and eff_behaviour == &"melee_chaser":
		eff_behaviour = &"flanker"
	if eff_behaviour == &"flanker" and not bool(caps.get("can_charge_or_lunge", true)):
		eff_behaviour = &"melee_chaser" # Impaired hind limbs stop flanking attempts!

	match eff_behaviour:
		&"melee_chaser":
			_ai_melee_chaser(enemy, player, dist, sees_player, caps, now_t)
		&"flanker":
			_ai_flanker(enemy, player, dist, sees_player, caps, now_t)
		&"ranged_kiter":
			_ai_ranged_kiter(enemy, player, dist, sees_player, caps, now_t)
		&"lobber":
			_ai_lobber(enemy, player, dist, sees_player, caps, now_t)
		&"stationary_sentry":
			_ai_stationary_sentry(enemy, player, dist, sees_player, caps, now_t)
		&"grafted_sentinel":
			_ai_grafted_sentinel(enemy, player, dist, sees_player, caps, now_t)
		&"heavy_charger":
			_ai_heavy_charger(enemy, player, dist, sees_player, caps, now_t)
		&"rooted_custodian":
			_ai_rooted_custodian(enemy, player, dist, sees_player, caps, now_t)
		_:
			_ai_melee_chaser(enemy, player, dist, sees_player, caps, now_t)


func _declare_melee_intent(enemy: Actor, player: Actor, action_id: String, label: String, caps: Dictionary, now_t: int) -> void:
	var force_mult := float(caps.get("melee_force_mult", 1.0))
	var dmg := maxi(1, roundi(float(enemy.data.base_melee_damage) * force_mult))
	var acc := clampi(84 + int(caps.get("accuracy_mod", 0)), 30, 96)
	var typ_delay := TickScheduler.get_typical_delay(enemy)
	var windup := maxi(48, roundi(float(typ_delay) * 0.72))
	var rec_ticks := maxi(75, typ_delay)

	# Species-informed anatomical target zone (e.g. low bite targets leg/foot; flanker pounce targets torso/head)
	var zone_id := ""
	var zone_lbl := "Targeting your position"
	if enemy.data.id == &"spore_crawler":
		zone_id = "left_leg" if (now_t % 2 == 0) else "right_leg"
		zone_lbl = "Your left/lower leg" if zone_id == "left_leg" else "Your right/lower leg"
	elif enemy.data.id == &"spore_stalker":
		zone_id = "torso"
		zone_lbl = "Your torso / upper guard"
	elif enemy.data.id == &"containment_brute":
		zone_id = "chest"
		zone_lbl = "Your torso (Heavy Slam)"

	enemy.set_facing_from_delta(player.grid_pos - enemy.grid_pos)
	var target_cells: Array[Vector2i] = [player.grid_pos]
	var note := "%s melee (%.0f%% from anatomy)" % [enemy.data.display_name, force_mult * 100.0] if force_mult < 0.99 else "species melee force"
	EnemyIntentService.declare_intent(
		enemy, grid, action_id, label, player, target_cells, "melee",
		dmg, acc, enemy.data.damage_channel, windup, now_t,
		{
			"target_body_zone": zone_id,
			"target_body_zone_label": zone_lbl,
			"reach": 1,
			"recovery_ticks": rec_ticks,
			"force_formula_note": note,
		}
	)
	enemy.set_meta("next_action_delay_override", windup)
	log_message.emit("%s prepares %s (%d-%d dmg, %dt)!" % [enemy.data.display_name, label, maxi(1, roundi(dmg * 0.85)), maxi(1, roundi(dmg * 1.15)), windup])


func _resolve_declared_intent(enemy: Actor, player: Actor, caps: Dictionary, now_t: int, sees_player: bool) -> void:
	var intent := enemy.current_intent.duplicate(true)
	var aid := String(intent.get("action_id", ""))
	var label := String(intent.get("display_name", "Attack"))
	var cells: Array = intent.get("target_cells", [])
	var prof: Dictionary = intent.get("attack_profile", {})
	var pat := String(prof.get("shape", "melee"))
	var base_force := int(prof.get("base_force", enemy.data.base_melee_damage))
	var acc := int(prof.get("accuracy_pct", 84))
	var status_id := String(prof.get("status", ""))
	var rec_ticks := maxi(35, int(intent.get("recovery_ticks", 45)))
	var reduced := bool(CampaignState.settings.get("reduced_animation", false))

	# Update force in case player injured enemy's limbs during wind-up!
	var cur_mult := float(caps.get("melee_force_mult", 1.0)) if pat != "ranged" and pat != "aoe" else float(caps.get("ranged_force_mult", 1.0))
	var dmg := maxi(1, roundi(float(base_force) * (cur_mult if pat == "melee" else 1.0)))
	if not sees_player and pat == "melee":
		acc = maxi(25, acc - 22)

	var parried := false
	if pat == "charge":
		var hit_t := false
		var blocked := false
		var first_charge_cell := true
		for c in cells:
			var sc: Vector2i = c
			var occ := grid.get_actor_at(sc)
			if occ != null and occ != enemy and not occ.is_dead:
				var d_res := DefenceResolver.resolve_incoming_defence(enemy, occ, dmg, dmg, now_t, true)
				var d_out := String(d_res.get("outcome", "unblocked"))
				if d_out == "parried":
					parried = true
					var prec := int(d_res.get("parry_recovery_ticks", 65))
					EnemyIntentService.clear_intent(enemy, "PARRIED", now_t + prec, "Charge Parried")
					enemy.set_meta("next_action_delay_override", prec)
					log_message.emit("PARRIED! %s deflects Brute's charge!" % occ.data.display_name)
				else:
					var fdmg := int(d_res.get("damage", dmg))
					if d_out != "unblocked":
						log_message.emit("%s (%d dmg)" % [String(d_res.get("reason", "Blocked")), fdmg])
					combat.apply_damage(occ, fdmg, label, enemy.entity_id, enemy.data.display_name, &"blunt", enemy.grid_pos)
					if not bool(d_res.get("blocks_knockback", false)) and not occ.is_dead:
						DisplacementResolver.resolve_displacement(grid, occ, occ.grid_pos - enemy.grid_pos, 1, 5, reduced)
				hit_t = true
				break
			if not grid.is_walkable(sc, enemy):
				blocked = true
				break
			grid.move_actor(enemy, sc)
			first_charge_cell = false
		enemy.sync_visual_position(true, reduced)
		if parried:
			return
		if not hit_t:
			log_message.emit("Containment Brute's charge %s!" % ("is halted by cover" if blocked else "misses — evaded!"))
		EnemyIntentService.clear_intent(enemy, "RECOVERING", now_t + rec_ticks, label)
		enemy.special_cooldown = 1
		enemy.set_meta("next_action_delay_override", rec_ticks)
		return

	if pat == "line":
		var end_c: Vector2i = cells[-1] if not cells.is_empty() else enemy.grid_pos
		if combat.event_bus != null:
			combat.event_bus.emit_event(PresentationEvent.make(
				&"projectile_fired", enemy.entity_id, enemy.data.display_name,
				"", "", enemy.grid_pos, end_c, StringName(aid), label, dmg, &"pierce", &"sentry_beam"
			))
		var hit_any := false
		for c in cells:
			var p: Vector2i = c
			if aid == "electrical_sweep" and not grid.has_line_of_sight(enemy.grid_pos, p, true):
				continue
			if pat == "line" and (grid.blocks_projectiles(p) or grid.blocks_sight(p)):
				break
			var targ := grid.get_actor_at(p)
			if targ != null and targ != enemy and not targ.is_dead:
				combat.resolve_ranged(enemy, targ, dmg, label, &"sentry_beam")
				hit_any = true
				break
		if not hit_any:
			log_message.emit("You evade %s's firing lane!" % enemy.data.display_name)
		EnemyIntentService.clear_intent(enemy, "RECOVERING", now_t + rec_ticks, label)
		enemy.special_cooldown = 1
		enemy.recovering_turns = 1
		enemy.set_meta("next_action_delay_override", rec_ticks)
		return

	if pat == "ranged":
		# Targeted ranged bolt (Security Drone): misses if target stepped out of LOS or too far
		if sees_player and cells.has(player.grid_pos) and grid.has_line_of_sight(enemy.grid_pos, player.grid_pos, true):
			var roll := absi((enemy.entity_id.hash() * 19) ^ now_t) % 100
			if roll < acc:
				combat.resolve_ranged(enemy, player, dmg, label, &"drone_bolt")
			else:
				log_message.emit("%s's %s grazes wide (%d%% acc)!" % [enemy.data.display_name, label, acc])
		else:
			log_message.emit("You step clear of %s's aim!" % enemy.data.display_name)
		EnemyIntentService.clear_intent(enemy, "RECOVERING", now_t + rec_ticks, label)
		enemy.set_meta("next_action_delay_override", rec_ticks)
		return

	if pat == "aoe":
		if aid == "spore_lob" and combat.event_bus != null:
			var tc: Vector2i = cells[0] if not cells.is_empty() else enemy.grid_pos
			combat.event_bus.emit_event(PresentationEvent.make(
				&"projectile_fired", enemy.entity_id, enemy.data.display_name,
				"", "", enemy.grid_pos, tc, &"spore_lob", label, dmg, &"biological", &"spore_glob"
			))
		var hit_aoe := false
		for c in cells:
			var targ := grid.get_actor_at(c)
			if targ != null and targ != enemy and not targ.is_dead:
				hit_aoe = true
				combat.apply_damage(targ, dmg, label, enemy.entity_id, enemy.data.display_name, &"biological", enemy.grid_pos)
				if status_id != "" and not targ.is_dead:
					var dur := combat.compute_status_duration(targ, status_id, 2)
					if dur > 0:
						targ.apply_status(status_id, dur)
						log_message.emit("%s is %s (%d turns)." % [targ.data.display_name, status_id.capitalize(), dur])
		if not hit_aoe:
			log_message.emit("You step out of %s (%s evaded)!" % [label, enemy.data.display_name])
		EnemyIntentService.clear_intent(enemy, "RECOVERING", now_t + rec_ticks, label)
		enemy.special_cooldown = 1
		enemy.recovering_turns = 1
		enemy.set_meta("next_action_delay_override", rec_ticks)
		return

	# Standard melee resolution against declared target_cells (strictly geometry-based; no homing!)
	var hit_melee := false
	for c in cells:
		var targ := grid.get_actor_at(c)
		if targ != null and targ != enemy and not targ.is_dead and GridService.chebyshev(enemy.grid_pos, targ.grid_pos) <= 1:
			var roll := absi((enemy.entity_id.hash() * 37) ^ now_t) % 100
			if roll < acc:
				var mres := combat.resolve_melee(enemy, targ)
				if bool(mres.get("parried", false)):
					return # CombatResolver already put enemy in PARRIED state & delay
			else:
				log_message.emit("%s's %s misses (%d%% accuracy)!" % [enemy.data.display_name, label, acc])
				if combat.event_bus != null:
					combat.event_bus.emit_event(PresentationEvent.make(
						&"attack_missed_or_blocked", enemy.entity_id, enemy.data.display_name,
						targ.entity_id, targ.data.display_name,
						enemy.grid_pos, targ.grid_pos, StringName(aid), "MISSED", 0, &"physical", &"miss"
					))
			hit_melee = true
			break

	if not hit_melee:
		log_message.emit("You sidestep %s's %s!" % [enemy.data.display_name, label])
		enemy.record_history(now_t, "%s evaded" % label, "Target moved clear")
		if combat.event_bus != null:
			combat.event_bus.emit_event(PresentationEvent.make(
				&"attack_missed_or_blocked", enemy.entity_id, enemy.data.display_name,
				player.entity_id, player.data.display_name,
				enemy.grid_pos, cells[0] if not cells.is_empty() else player.grid_pos, StringName(aid), "EVADED", 0, &"physical", &"miss"
			))

	var final_rec := rec_ticks + (30 if not hit_melee else 0)
	EnemyIntentService.clear_intent(enemy, "RECOVERING", now_t + final_rec, label)
	enemy.set_meta("next_action_delay_override", final_rec)


func _step_toward(enemy: Actor, target_pos: Vector2i, avoid_hazards: int = 2) -> bool:
	if not bool(AnatomyCapabilityService.evaluate_actor_capabilities(enemy).get("can_move", true)):
		return false
	var reduced := bool(CampaignState.settings.get("reduced_animation", false))
	var cost_cb := Callable()
	if avoid_hazards > 0 and hazards != null:
		var etags := enemy.get_all_tags()
		cost_cb = func(p: Vector2i) -> int: return hazards.get_ai_hazard_cost(p, etags)
	var path := grid.find_path(enemy.grid_pos, target_pos, true, avoid_hazards, cost_cb)
	if not path.is_empty() and grid.is_walkable(path[0]):
		var prev := enemy.grid_pos
		grid.move_actor(enemy, path[0])
		enemy.set_facing_from_delta(enemy.grid_pos - prev)
		enemy.sync_visual_position(true, reduced)
		return true
	return false


func _retreat_one_step(enemy: Actor, player: Actor, current_dist: int) -> bool:
	if not bool(AnatomyCapabilityService.evaluate_actor_capabilities(enemy).get("can_move", true)):
		return false
	var reduced := bool(CampaignState.settings.get("reduced_animation", false))
	var best_cell := enemy.grid_pos
	var best_score := -100
	for cand in grid.get_cardinal_neighbors(enemy.grid_pos):
		if not grid.is_walkable(cand):
			continue
		var cd := GridService.manhattan(cand, player.grid_pos)
		if cd > current_dist:
			var sc := cd * 10
			if grid.get_hazard(cand) != &"":
				sc -= 10
			if sc > best_score:
				best_score = sc
				best_cell = cand
	if best_cell != enemy.grid_pos:
		var prev := enemy.grid_pos
		grid.move_actor(enemy, best_cell)
		enemy.set_facing_from_delta(enemy.grid_pos - prev)
		enemy.sync_visual_position(true, reduced)
		return true
	return false


func _ai_melee_chaser(enemy: Actor, player: Actor, dist: int, sees_player: bool, caps: Dictionary, now_t: int) -> void:
	if sees_player and dist == 1:
		var atk_name := "Low Bite" if enemy.data.id == &"spore_crawler" else "Melee Strike"
		_declare_melee_intent(enemy, player, "enemy_melee", atk_name, caps, now_t)
		return

	var can_move := bool(caps.get("can_move", true))
	if enemy.has_last_known_player_pos and can_move and _step_toward(enemy, enemy.last_known_player_pos):
		enemy.ai_state = "approaching"
		enemy.intent_text = "Approaching"
	elif not can_move:
		enemy.ai_state = "crippled"
		enemy.intent_text = "Crippled — cannot move"
	else:
		enemy.ai_state = "searching"
		enemy.intent_text = "Searching"


func _ai_flanker(enemy: Actor, player: Actor, dist: int, sees_player: bool, caps: Dictionary, now_t: int) -> void:
	if sees_player and dist == 1:
		_declare_melee_intent(enemy, player, "flank_strike", "Quick Bite", caps, now_t)
		return

	if enemy.has_last_known_player_pos:
		var goal := enemy.last_known_player_pos
		if sees_player:
			var best_flank := goal
			var best_len := 999
			var dir_to_player := Vector2i(signi(player.grid_pos.x - enemy.grid_pos.x), signi(player.grid_pos.y - enemy.grid_pos.y))
			for n in grid.get_cardinal_neighbors(player.grid_pos):
				if not grid.is_walkable(n):
					continue
				var rel := n - player.grid_pos
				var is_side := (rel.x * dir_to_player.x + rel.y * dir_to_player.y) == 0
				var p := grid.find_path(enemy.grid_pos, n, false, 2)
				if not p.is_empty():
					var score := p.size() - (2 if is_side else 0)
					if score < best_len:
						best_len = score
						best_flank = n
			goal = best_flank
		if _step_toward(enemy, goal):
			enemy.ai_state = "flanking"
			enemy.intent_text = "Flanking"
			return

	if bool(caps.get("can_move", true)):
		enemy.ai_state = "searching"
		enemy.intent_text = "Searching"
	else:
		enemy.ai_state = "crippled"
		enemy.intent_text = "Crippled — cannot move"


func _ai_ranged_kiter(enemy: Actor, player: Actor, dist: int, sees_player: bool, caps: Dictionary, now_t: int) -> void:
	var reduced := bool(CampaignState.settings.get("reduced_animation", false))
	var r_range := maxi(2, enemy.data.ranged_range + enemy.special_range_mod + int(caps.get("sight_range_delta", 0)))
	var has_shot_los := sees_player and dist <= r_range and grid.has_line_of_sight(enemy.grid_pos, player.grid_pos, true)

	if has_shot_los and dist >= 2 and dist <= r_range and not bool(caps.get("special_attack_disabled", false)):
		var windup := maxi(42, roundi(float(TickScheduler.get_typical_delay(enemy)) * 0.65))
		var dmg := maxi(1, roundi(float(enemy.data.ranged_damage) * float(caps.get("ranged_force_mult", 1.0))))
		var acc := clampi(82 + int(caps.get("accuracy_mod", 0)), 30, 96)
		enemy.set_facing_from_delta(player.grid_pos - enemy.grid_pos)
		EnemyIntentService.declare_intent(
			enemy, grid, "drone_pulse", "Security Pulse", player, [player.grid_pos], "ranged",
			dmg, acc, &"pierce", windup, now_t,
			{"reach": r_range, "recovery_ticks": 45, "force_formula_note": "drone capacitor output", "target_body_zone_label": "Targeting chest/torso"}
		)
		enemy.set_meta("next_action_delay_override", windup)
		return

	if sees_player and dist < 2:
		var best_cell := enemy.grid_pos
		var best_score := -100
		for cand in grid.get_cardinal_neighbors(enemy.grid_pos):
			if not grid.is_walkable(cand):
				continue
			var cd := GridService.manhattan(cand, player.grid_pos)
			if cd > dist:
				var sc := cd * 10 + (5 if grid.has_line_of_sight(cand, player.grid_pos, true) else 0)
				if grid.get_hazard(cand) != &"":
					sc -= 8
				if sc > best_score:
					best_score = sc
					best_cell = cand
		if bool(caps.get("can_move", true)) and best_cell != enemy.grid_pos:
			grid.move_actor(enemy, best_cell)
			enemy.sync_visual_position(true, reduced)
			enemy.ai_state = "retreating"
			enemy.intent_text = "Repositioning"
			return
		if dist == 1:
			_declare_melee_intent(enemy, player, "drone_bash", "Chassis Bump", caps, now_t)
			return

	if enemy.has_last_known_player_pos and _step_toward(enemy, enemy.last_known_player_pos, 1):
		enemy.ai_state = "approaching"
		enemy.intent_text = "Seeking sightline"
	else:
		enemy.ai_state = "searching"
		enemy.intent_text = "Lost sight"


func _ai_lobber(enemy: Actor, player: Actor, dist: int, sees_player: bool, caps: Dictionary, now_t: int) -> void:
	if enemy.special_cooldown > 0:
		enemy.special_cooldown -= 1

	var lob_range := enemy.data.ranged_range + enemy.special_range_mod
	if sees_player and dist <= lob_range and enemy.special_cooldown == 0 and not bool(caps.get("special_attack_disabled", false)):
		var marked: Array[Vector2i] = [player.grid_pos]
		var windup := maxi(65, TickScheduler.get_typical_delay(enemy))
		var dmg := maxi(1, roundi(float(enemy.data.ranged_damage) * float(caps.get("ranged_force_mult", 1.0))))
		EnemyIntentService.declare_intent(
			enemy, grid, "spore_lob", "Spore Lob", player, marked, "aoe",
			dmg, 95, &"biological", windup, now_t,
			{"status": "spored", "reach": lob_range, "recovery_ticks": 60, "force_formula_note": "spore sac pressure"}
		)
		enemy.set_meta("next_action_delay_override", windup)
		log_message.emit("Spore Lobber swells its sac — targeting (%d,%d)!" % [player.grid_pos.x, player.grid_pos.y])
		return

	if sees_player and dist == 1:
		var lbl := "Desperate Bite" if bool(caps.get("special_attack_disabled", false)) else "Crawler Snap"
		_declare_melee_intent(enemy, player, "lobber_melee", lbl, caps, now_t)
		return

	var can_move := bool(caps.get("can_move", true))
	if enemy.has_last_known_player_pos and can_move and _step_toward(enemy, enemy.last_known_player_pos):
		enemy.ai_state = "approaching"
		enemy.intent_text = "Approaching" if not bool(caps.get("special_attack_disabled", false)) else "Spore Sac Disabled — Closing"
	elif not can_move:
		enemy.ai_state = "crippled"
		enemy.intent_text = "Crippled — cannot move"
	else:
		enemy.ai_state = "searching"
		enemy.intent_text = "Searching"


func _ai_stationary_sentry(enemy: Actor, player: Actor, dist: int, sees_player: bool, caps: Dictionary, now_t: int) -> void:
	if bool(caps.get("special_attack_disabled", false)):
		enemy.ai_state = "disabled"
		enemy.intent_text = String(caps.get("special_disabled_reason", "Power core ruined — cannot fire"))
		return

	if enemy.special_cooldown > 0:
		enemy.special_cooldown -= 1
		enemy.ai_state = "recovering"
		enemy.intent_text = "Sentry cooling"
		return

	var aligned := (enemy.grid_pos.x == player.grid_pos.x or enemy.grid_pos.y == player.grid_pos.y)
	var s_range := enemy.data.ranged_range + enemy.special_range_mod
	if sees_player and aligned and dist >= 1 and dist <= s_range and grid.has_line_of_sight(enemy.grid_pos, player.grid_pos, true):
		var dir := Vector2i(signi(player.grid_pos.x - enemy.grid_pos.x), signi(player.grid_pos.y - enemy.grid_pos.y))
		var marked: Array[Vector2i] = []
		for step in range(1, s_range + 1):
			var p := enemy.grid_pos + dir * step
			if not grid.in_bounds(p) or not grid.cells.has(p) or not bool(grid.cells[p].get("walkable", false)):
				break
			if grid.blocks_projectiles(p):
				break
			marked.append(p)
		var windup := maxi(70, roundi(float(TickScheduler.get_typical_delay(enemy)) * 0.85))
		EnemyIntentService.declare_intent(
			enemy, grid, "sentry_line", "Sentry Line Shot", player, marked, "line",
			enemy.data.ranged_damage, 90 + int(caps.get("accuracy_mod", 0)), &"pierce", windup, now_t,
			{"dir": dir, "reach": s_range, "recovery_ticks": 75, "force_formula_note": "rail capacitor"}
		)
		enemy.set_meta("next_action_delay_override", windup)
		log_message.emit("Security Sentry locks a firing lane!")
		return

	enemy.ai_state = "scanning"
	enemy.intent_text = "Scanning lane"


func _ai_grafted_sentinel(enemy: Actor, player: Actor, dist: int, sees_player: bool, caps: Dictionary, now_t: int) -> void:
	var burst_ready := (enemy.special_cooldown <= 0) and not bool(caps.get("special_attack_disabled", false))
	if enemy.special_cooldown > 0:
		enemy.special_cooldown -= 1

	if sees_player and burst_ready and dist <= 2:
		var marked: Array[Vector2i] = []
		for n in grid.get_cardinal_neighbors(enemy.grid_pos):
			if grid.in_bounds(n) and grid.is_terrain_and_props_walkable(n):
				marked.append(n)
		var windup := maxi(65, roundi(float(TickScheduler.get_typical_delay(enemy)) * 0.85))
		var bdmg := maxi(8, roundi(float(enemy.data.base_melee_damage) * 0.85))
		EnemyIntentService.declare_intent(
			enemy, grid, "spore_burst", "Spore Burst", player, marked, "aoe",
			bdmg, 95, &"biological", windup, now_t,
			{"status": "spored", "reach": 1, "recovery_ticks": 65, "force_formula_note": "grafted vent surge"}
		)
		enemy.set_meta("next_action_delay_override", windup)
		log_message.emit("Grafted Sentinel builds spore pressure around itself!")
		return

	if sees_player and dist == 1:
		_declare_melee_intent(enemy, player, "sentinel_cleave", "Grafted Strike", caps, now_t)
		return

	var can_move := bool(caps.get("can_move", true))
	if enemy.has_last_known_player_pos and can_move and _step_toward(enemy, enemy.last_known_player_pos):
		enemy.ai_state = "approaching"
		enemy.intent_text = "Approaching"
	elif not can_move:
		enemy.ai_state = "crippled"
		enemy.intent_text = "Crippled — cannot move"
	else:
		enemy.ai_state = "searching"
		enemy.intent_text = "Searching"


func _ai_heavy_charger(enemy: Actor, player: Actor, dist: int, sees_player: bool, caps: Dictionary, now_t: int) -> void:
	if enemy.special_cooldown > 0:
		enemy.special_cooldown -= 1

	var aligned := (enemy.grid_pos.x == player.grid_pos.x or enemy.grid_pos.y == player.grid_pos.y)
	var can_charge := bool(caps.get("can_charge_or_lunge", true))
	if sees_player and can_charge and enemy.special_cooldown == 0 and aligned and dist >= 2 and dist <= 3 and grid.has_line_of_sight(enemy.grid_pos, player.grid_pos, true):
		var dir := Vector2i(signi(player.grid_pos.x - enemy.grid_pos.x), signi(player.grid_pos.y - enemy.grid_pos.y))
		var marked: Array[Vector2i] = []
		for step in range(1, 4):
			var p := enemy.grid_pos + dir * step
			if not grid.in_bounds(p) or not grid.is_terrain_and_props_walkable(p):
				break
			marked.append(p)
		if not marked.is_empty():
			var windup := maxi(85, roundi(float(TickScheduler.get_typical_delay(enemy)) * 0.85))
			EnemyIntentService.declare_intent(
				enemy, grid, "brute_charge", "Corridor Charge", player, marked, "charge",
				enemy.data.base_melee_damage, 90, &"blunt", windup, now_t,
				{"dir": dir, "reach": 3, "recovery_ticks": 85, "force_formula_note": "momentum slam + knockback", "posture_damage": 35}
			)
			enemy.set_meta("next_action_delay_override", windup)
			log_message.emit("Containment Brute lowers its head to charge!")
			return

	if sees_player and dist == 1:
		_declare_melee_intent(enemy, player, "brute_slam", "Heavy Slam", caps, now_t)
		return

	var can_move := bool(caps.get("can_move", true))
	if enemy.has_last_known_player_pos and can_move and _step_toward(enemy, enemy.last_known_player_pos):
		enemy.ai_state = "approaching"
		enemy.intent_text = "Advancing" if can_charge else "Limping (Charge Disabled)"
	elif not can_move:
		enemy.ai_state = "crippled"
		enemy.intent_text = "Crippled — cannot move"
	else:
		enemy.ai_state = "searching"
		enemy.intent_text = "Searching"


func _ai_rooted_custodian(boss: Actor, player: Actor, dist: int, _sees_player: bool, caps: Dictionary, now_t: int) -> void:
	if boss.recovering_turns > 0:
		boss.recovering_turns -= 1
		boss.ai_state = "recovering"
		boss.intent_text = "Recovering"
		return

	var typ := TickScheduler.get_typical_delay(boss)
	if dist == 1:
		var marked: Array[Vector2i] = []
		for n in grid.get_cardinal_neighbors(boss.grid_pos):
			if grid.in_bounds(n) and grid.is_terrain_and_props_walkable(n):
				marked.append(n)
		var dmg := maxi(10, roundi(22.0 * float(caps.get("melee_force_mult", 1.0))))
		EnemyIntentService.declare_intent(
			boss, grid, "mechanical_slam", "Mechanical Slam", player, marked, "aoe",
			dmg, 95, &"blunt", typ, now_t,
			{"reach": 1, "recovery_ticks": 75, "interruptible": false, "interrupt_conditions": "Immovable boss — evade or heavy shield/parry"}
		)
		boss.set_meta("next_action_delay_override", typ)
		log_message.emit("Rooted Custodian raises crushing branches for Mechanical Slam!")
		return

	if (boss.grid_pos.x == player.grid_pos.x or boss.grid_pos.y == player.grid_pos.y) and dist >= 2 and dist <= 5:
		var dir := Vector2i(signi(player.grid_pos.x - boss.grid_pos.x), signi(player.grid_pos.y - boss.grid_pos.y))
		var marked: Array[Vector2i] = []
		for step in range(1, 6):
			var p := boss.grid_pos + dir * step
			if not grid.in_bounds(p) or not grid.cells.has(p):
				break
			if not bool(grid.cells[p].get("walkable", false)) or grid.blocks_projectiles(p):
				break
			marked.append(p)
		EnemyIntentService.declare_intent(
			boss, grid, "electrical_sweep", "Electrical Sweep", player, marked, "line",
			16, 95, &"electrical", typ, now_t,
			{"dir": dir, "reach": 5, "recovery_ticks": 70, "interruptible": false, "interrupt_conditions": "Evade line or shield guard"}
		)
		boss.set_meta("next_action_delay_override", typ)
		log_message.emit("Rooted Custodian charges an Electrical Sweep!")
		return

	var marked_3x3: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p := player.grid_pos + Vector2i(dx, dy)
			if grid.in_bounds(p) and grid.is_terrain_and_props_walkable(p):
				marked_3x3.append(p)
	EnemyIntentService.declare_intent(
		boss, grid, "spore_discharge", "Spore Discharge", player, marked_3x3, "aoe",
		10, 95, &"biological", typ, now_t,
		{"status": "spored", "reach": 6, "recovery_ticks": 70, "interruptible": false, "interrupt_conditions": "Dash clear of 3x3 bloom"}
	)
	boss.set_meta("next_action_delay_override", typ)
	log_message.emit("Rooted Custodian aims Spore Discharge at your position!")
