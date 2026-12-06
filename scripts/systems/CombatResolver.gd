class_name CombatResolver
extends Node

signal actor_health_changed(actor_id: String, old_hp: int, new_hp: int)
signal actor_defeated(actor_id: String, killer_id: String, drops: Array[Dictionary])
signal prop_destroyed(entity_id: String, pos: Vector2i)
signal boss_defeated(boss_id: String)
signal combat_log(msg: String)

var grid: GridService
var effect_resolver: EffectResolver
var drop_spawner: Callable
var event_bus: PresentationEventBus
var refresh_telegraphs_cb: Callable
var remains_service: RemainsService
var get_tick_cb: Callable
var _last_hit_label: String = "combat"
var _last_overkill: int = 0
var _attack_seq: int = 0


func setup(p_grid: GridService, p_effects: EffectResolver, p_drop_spawner: Callable, p_event_bus: PresentationEventBus = null, p_refresh_telegraphs: Callable = Callable(), p_remains: RemainsService = null, p_get_tick_cb: Callable = Callable()) -> void:
	grid = p_grid
	effect_resolver = p_effects
	drop_spawner = p_drop_spawner
	event_bus = p_event_bus
	refresh_telegraphs_cb = p_refresh_telegraphs
	remains_service = p_remains
	get_tick_cb = p_get_tick_cb


func _now_tick() -> int:
	if get_tick_cb.is_valid():
		return int(get_tick_cb.call())
	return 0


func _emit_event(ev: PresentationEvent) -> void:
	if event_bus != null:
		event_bus.emit_event(ev)


func compute_status_duration(target: Actor, status_id: String, base_duration: int) -> int:
	if target != null:
		for active_sid in target.status_effects.keys():
			if target.has_status(String(active_sid)):
				var sdata := ContentRegistry.get_status(StringName(active_sid))
				if sdata != null and sdata.blocks_statuses.has(StringName(status_id)):
					return 0
	var dur := base_duration
	if target != null and target.is_player:
		dur -= CampaignState.get_status_duration_reduction(status_id)
		if status_id == "spored" and ProtectionResolver.has_protection_tag(&"spore_resistance"):
			dur -= 1
	return maxi(0, dur)


func resolve_melee(attacker: Actor, defender: Actor) -> Dictionary:
	if attacker == null or defender == null:
		return {"valid": false}
	if attacker.is_player:
		var arts := WeaponArtResolver.get_active_weapon_arts(attacker)
		var fallback: WeaponArtData = null
		for a in arts:
			if a.is_basic_fallback:
				fallback = a
				break
		if fallback == null and not arts.is_empty():
			fallback = arts[0]
		if fallback != null:
			return resolve_weapon_art(attacker, fallback, defender.grid_pos, [defender.grid_pos])

	# Enemy melee through DefenceResolver + AnatomicalHitResolver pipeline
	attacker.set_facing_from_delta(defender.grid_pos - attacker.grid_pos)
	var att_caps := AnatomyCapabilityService.evaluate_actor_capabilities(attacker)
	var base := maxi(1, roundi(float(attacker.data.base_melee_damage) * float(att_caps.get("melee_force_mult", 1.0))))
	var now_t := _now_tick()
	var def_res := DefenceResolver.resolve_incoming_defence(attacker, defender, base, base, now_t, false)
	var outcome := String(def_res.get("outcome", "unblocked"))
	if outcome == "parried":
		var rec_t := int(def_res.get("parry_recovery_ticks", 55))
		EnemyIntentService.clear_intent(attacker, "PARRIED", now_t + rec_t, "Deflected")
		attacker.next_ready_tick = now_t + rec_t
		attacker.opening_turns = maxi(attacker.opening_turns, int(def_res.get("opening_turns", 2)))
		if bool(def_res.get("stagger_attacker", false)):
			attacker.apply_status("staggered", 1)
		attacker.record_history(now_t, "PARRIED", String(def_res.get("reason", "Parried")))
		combat_log.emit("PARRIED! %s" % String(def_res.get("reason", "")))
		_emit_event(PresentationEvent.make(
			&"armour_deflected", defender.entity_id, defender.data.display_name,
			attacker.entity_id, attacker.data.display_name,
			defender.grid_pos, attacker.grid_pos, &"active_parry", "PARRIED", 0, &"defence", &"parry"
		))
		if refresh_telegraphs_cb.is_valid():
			refresh_telegraphs_cb.call()
		return {"damage": 0, "defeated": false, "parried": true, "outcome": "parried"}

	var dmg := int(def_res.get("damage", base))
	if outcome in ["blocked", "overwhelmed"]:
		attacker.opening_turns = maxi(attacker.opening_turns, int(def_res.get("opening_turns", 1)))
		combat_log.emit("%s (%d dmg)" % [String(def_res.get("reason", "Blocked")), dmg])
		_emit_event(PresentationEvent.make(
			&"armour_deflected", defender.entity_id, defender.data.display_name,
			attacker.entity_id, attacker.data.display_name,
			defender.grid_pos, attacker.grid_pos, &"active_guard", "Guard Block", dmg, &"defence", &"armour_deflect"
		))
	else:
		if outcome in ["bypassed_arc", "failed_parry"] and String(def_res.get("reason", "")) != "":
			combat_log.emit(String(def_res.get("reason", "")))
		if defender.is_player:
			dmg = maxi(1, dmg + CampaignState.get_physical_melee_damage_taken_mod())
		combat_log.emit("%s strikes %s for %d damage." % [attacker.data.display_name, defender.data.display_name, dmg])

	var explicit_z := String(attacker.current_intent.get("target_body_zone", "")) if not attacker.current_intent.is_empty() else ""
	_attack_seq += 1
	var region_id := BodyConditionResolver.pick_struck_region(defender.anatomy_state, attacker.grid_pos, defender.grid_pos, defender.facing, null, explicit_z, now_t + _attack_seq)
	if event_bus != null:
		_emit_event(PresentationEvent.make(
			&"melee_performed", attacker.entity_id, attacker.data.display_name,
			defender.entity_id, defender.data.display_name,
			attacker.grid_pos, defender.grid_pos, &"enemy_melee", attacker.data.display_name, dmg, attacker.data.damage_channel, &"quick_strike", {}, [defender.grid_pos]
		))

	var prof := AttackProfile.from_enemy_intent(attacker, attacker.current_intent, dmg, attacker.data.damage_channel)
	prof.target_zone_id = region_id
	var res := apply_attack_profile(defender, prof, attacker.grid_pos, 0.90)
	if not defender.is_dead and outcome == "unblocked" and not bool(res.get("injury_prevented", false)):
		InjuryStatusService.try_apply_hit_bleed(defender, region_id, prof.damage_type, int(res.get("residual_damage", dmg)), null, now_t, event_bus)
	if attacker.has_tag(&"applies_charged_on_melee") and not defender.is_dead and not bool(res.get("injury_prevented", false)):
		var dur := compute_status_duration(defender, "charged", 2)
		if dur > 0:
			defender.apply_status("charged", dur)
	return res


func resolve_weapon_art(attacker: Actor, art: WeaponArtData, target_pos: Vector2i, affected_cells: Array[Vector2i], explicit_region: String = "") -> Dictionary:
	if attacker == null or art == null or grid == null:
		return {"valid": false}
	var origin_cell := attacker.grid_pos
	var reduced := bool(CampaignState.settings.get("reduced_animation", false))
	attacker.set_facing_from_delta(target_pos - origin_cell)

	# Handle purely defensive/prepared weapon arts (Weapon Guard, Deflect, Shield Advance, Lance Brace)
	if art.targeting_shape in [&"self_guard", &"self_lane"]:
		var dir := target_pos - origin_cell
		var orth := Vector2i(signi(dir.x), signi(dir.y))
		var now_g := _now_tick()
		if art.sets_guard_turns > 0 or art.parry_window_ticks > 0:
			attacker.guard_turns = maxi(1, art.sets_guard_turns)
			attacker.guard_dir = orth
			attacker.set_meta("guard_arc_mode", String(art.shield_arc_mode if art.shield_arc_mode != &"" else &"front_narrow"))
			attacker.set_meta("guard_mit_ratio", art.mitigation_ratio if art.mitigation_ratio > 0.0 else 0.65)
			attacker.set_meta("guard_art_id", String(art.id))
			if art.parry_window_ticks > 0:
				attacker.parry_active_until_tick = now_g + art.parry_window_ticks
				attacker.parry_arc_dir = orth
				attacker.parry_art_id = art.id
			if art.id == &"shield_advance" and grid.is_walkable(target_pos) and grid.get_actor_at(target_pos) == null:
				grid.move_actor(attacker, target_pos)
				attacker.sync_visual_position(true, reduced)
			combat_log.emit("You raise %s toward the %s%s." % [
				art.display_name,
				_dir_name(orth),
				" (Parry window %dt)" % art.parry_window_ticks if art.parry_window_ticks > 0 else " (Active Guard)"
			])
		elif art.sets_brace_turns > 0:
			attacker.brace_turns = art.sets_brace_turns
			attacker.brace_dir = orth
			combat_log.emit("You brace your spear along the %s lane." % _dir_name(orth))
		_emit_event(PresentationEvent.make(
			&"melee_performed", attacker.entity_id, attacker.data.display_name,
			"", "", origin_cell, target_pos, art.id, art.display_name, 0, art.damage_channel, art.vfx_id, {}, affected_cells
		))
		return {"valid": true, "hit": false}

	# Movement before or as part of attack (Lunge, Advancing Thrust, Crushing Leap, Slip Inside, Passing Cut)
	var diff := target_pos - origin_cell
	var step_dir := Vector2i(signi(diff.x), signi(diff.y))

	if art.movement_pattern == &"advance_to_target":
		var adv := origin_cell + step_dir
		if grid.is_walkable(adv) and grid.get_actor_at(adv) == null and grid.has_diagonal_step_clearance(origin_cell, adv):
			grid.move_actor(attacker, adv)
			attacker.sync_visual_position(true, reduced)
			if art.targeting_shape == &"arc":
				affected_cells = WeaponArtResolver.compute_affected_cells(grid, attacker.grid_pos, target_pos, art)
	elif art.movement_pattern == &"crushing_leap":
		var land := WeaponArtResolver._find_leap_landing(grid, origin_cell, target_pos)
		if land != Vector2i(-1, -1):
			grid.move_actor(attacker, land)
			attacker.sync_visual_position(true, reduced)
	elif art.movement_pattern == &"side_step":
		var cand := _pick_flank_step(attacker.grid_pos, target_pos)
		if cand != attacker.grid_pos:
			grid.move_actor(attacker, cand)
			attacker.sync_visual_position(true, reduced)

	var w: WeaponData = CombatForecastService._resolve_art_weapon(art)
	var now_t := _now_tick()
	var str_score := attacker.attributes.strength if attacker.attributes != null else 5
	var handling_req := (w.handling_requirement if w != null else 4) + art.handling_requirement_bonus
	var handling_mult := 1.0 if str_score >= handling_req else 0.75
	if handling_mult < 1.0 and attacker.is_player:
		combat_log.emit("%s handling strain (-25%% impact; requires Str %d)." % [art.display_name, handling_req])

	var force_score := attacker.attributes.get_displacement_force() if attacker.attributes != null else 2
	var heavy_bonus := attacker.attributes.get_heavy_impact_bonus() if (attacker.attributes != null and w != null and w.mass_class in [&"medium", &"heavy"]) else 0

	var hit_any := false
	var last_res: Dictionary = {}

	var vfx_event_type := &"projectile_fired" if art.disarms_weapon else &"melee_performed"
	var pres_key := art.vfx_id if art.vfx_id != &"" else art.animation_id
	_emit_event(PresentationEvent.make(
		vfx_event_type, attacker.entity_id, attacker.data.display_name,
		"", "", origin_cell, target_pos, art.id, art.display_name, maxi(1, (w.damage if w != null else 8) + art.base_damage_bonus), art.damage_channel, pres_key, {}, affected_cells
	))

	for idx_c in range(affected_cells.size()):
		var cell := affected_cells[idx_c]
		var defender := grid.get_actor_at(cell)
		if defender == null or defender.is_dead or defender == attacker:
			var prop := grid.get_destructible_entity_at(cell)
			if prop != null:
				damage_prop(prop, maxi(1, roundi(((w.damage if w != null else 8) + art.base_damage_bonus) * art.damage_multiplier)), art.display_name)
				hit_any = true
			continue

		# Special Hard Parry active clash against winding/committed enemy
		if art.movement_pattern == &"hard_parry" and (not defender.current_intent.is_empty() or defender.combat_state in ["WINDING_UP", "COMMITTED"]):
			EnemyIntentService.clear_intent(defender, "PARRIED", now_t + 75, "Hard Parry")
			defender.next_ready_tick = now_t + 75
			defender.opening_turns = maxi(defender.opening_turns, 2)
			defender.apply_status("staggered", 1)
			defender.record_history(now_t, "PARRIED", "Broken by Hard Parry (+75 ticks)")
			combat_log.emit("PARRIED! %s clashes into %s's swing (+75t Opening)!" % [art.display_name, defender.data.display_name])
			_emit_event(PresentationEvent.make(
				&"armour_deflected", attacker.entity_id, attacker.data.display_name,
				defender.entity_id, defender.data.display_name,
				attacker.grid_pos, defender.grid_pos, art.id, "HARD PARRY", 0, &"parry", &"parry"
			))
			if refresh_telegraphs_cb.is_valid():
				refresh_telegraphs_cb.call()
			hit_any = true
			continue
		elif art.parry_window_ticks > 0:
			attacker.parry_active_until_tick = now_t + art.parry_window_ticks
			attacker.parry_arc_dir = step_dir
			attacker.parry_art_id = art.id

		var use_explicit := explicit_region
		var hit_roll := AnatomicalHitResolver.resolve_precision_roll(attacker, defender, use_explicit, art, now_t + idx_c)
		var roll_out := String(hit_roll.get("outcome", "hit"))
		if roll_out in ["miss", "blocked_zone"]:
			combat_log.emit("%s -> %s" % [art.display_name, String(hit_roll.get("reason", "Missed target zone."))])
			defender.record_history(now_t, "Evaded", "%s missed %s" % [art.display_name, use_explicit])
			_emit_event(PresentationEvent.make(
				&"attack_missed_or_blocked", attacker.entity_id, attacker.data.display_name,
				defender.entity_id, defender.data.display_name,
				attacker.grid_pos, defender.grid_pos, art.id, "MISSED", 0, art.damage_channel, &"miss",
				{"action_name": art.display_name, "outcome": roll_out, "reason": String(hit_roll.get("reason", "Missed target zone."))}
			))
			continue

		hit_any = true
		var region_id := String(hit_roll.get("actual_zone", ""))
		if roll_out == "graze_plate":
			combat_log.emit(String(hit_roll.get("reason", "Deflected onto outer plating.")))

		var dmg_prof := AnatomicalHitResolver.compute_damage_profile(attacker, defender, region_id, art, w, idx_c)
		var final_dmg := int(dmg_prof["per_hit_damage"])
		var armor := int(dmg_prof["effective_armor"])
		var reg_share := float(dmg_prof["region_share"])
		var hits := int(dmg_prof["hits"])

		for h in range(hits):
			if defender.is_dead:
				break
			var raw_pre := maxi(1, int(dmg_prof.get("raw_pre_armor_per_hit", final_dmg)))
			var prof := AttackProfile.from_weapon_art(attacker, w, art, raw_pre, region_id)
			last_res = apply_attack_profile(defender, prof, attacker.grid_pos, reg_share)
			if hits == 1 and event_bus == null:
				var reg_name := _get_region_name(defender, region_id)
				var reg_part := (" (%s)" % reg_name) if reg_name != "" else ""
				combat_log.emit("%s hits %s%s for %d %s damage." % [art.display_name, defender.data.display_name, reg_part, int(last_res.get("damage", final_dmg)), String(prof.damage_type)])

		if hits > 1:
			combat_log.emit("%s strikes %s %d times!" % [art.display_name, defender.data.display_name, hits])

		if not defender.is_dead:
			defender.record_history(now_t, "%s hit (%d dmg)" % [art.display_name, final_dmg * hits], _get_region_name(defender, region_id))
			var b_res := InjuryStatusService.try_apply_hit_bleed(defender, region_id, art.damage_channel, final_dmg * hits, art, now_t, event_bus)
			if bool(b_res.get("applied", false)):
				if String(b_res.get("status_id", "")) == "fluid_leak":
					combat_log.emit("%s suffers Hydraulic Fluid Leak (+15%% action delay, %d pulses)!" % [defender.data.display_name, int(b_res["pulses"])])
				else:
					combat_log.emit("%s starts Bleeding (Sev %d, %d pulses)!" % [defender.data.display_name, int(b_res["severity"]), int(b_res["pulses"])])
			if art.applies_opening_turns > 0:
				defender.opening_turns = maxi(defender.opening_turns, art.applies_opening_turns)
				combat_log.emit("%s leaves %s off-guard (Opening %dt)." % [art.display_name, defender.data.display_name, art.applies_opening_turns])

			# Posture & Interrupts (scaled by anatomical stabilizer vulnerability!)
			var d_caps := AnatomyCapabilityService.evaluate_actor_capabilities(defender)
			var p_vuln := float(d_caps.get("posture_vuln_mult", 1.0))
			var eff_posture_dmg := roundi(float(art.posture_damage + heavy_bonus * 2) * p_vuln)
			var p_res := defender.update_posture(eff_posture_dmg)
			if art.interrupt_power > 0 and (not defender.pending_telegraph.is_empty() or not defender.current_intent.is_empty()):
				var is_res := defender.data.is_boss or defender.has_tag(&"interrupt_resistant") or (art.interrupt_power < 22 and defender.data.mass_class == &"heavy") or (defender.combat_state == "COMMITTED" and art.interrupt_power < 30)
				if is_res:
					combat_log.emit("%s absorbs the blow without breaking stance (%s)." % [defender.data.display_name, defender.combat_state])
				else:
					EnemyIntentService.clear_intent(defender, "RECOVERING", now_t + 60, "Interrupted")
					defender.next_ready_tick = maxi(defender.next_ready_tick, now_t + 60)
					defender.special_cooldown = maxi(defender.special_cooldown, 2)
					defender.record_history(now_t, "Interrupted", "Broken by %s" % art.display_name)
					if refresh_telegraphs_cb.is_valid():
						refresh_telegraphs_cb.call()
					combat_log.emit("%s interrupts %s's telegraphed attack (+60t recovery)!" % [art.display_name, defender.data.display_name])
					_emit_event(PresentationEvent.make(
						&"actor_interrupted", attacker.entity_id, attacker.data.display_name,
						defender.entity_id, defender.data.display_name,
						attacker.grid_pos, defender.grid_pos, art.id, art.display_name, 0, &"interrupt", &"interrupt_ring"
					))

			if art.stagger_turns > 0 or String(p_res.get("state", "steady")) == "staggered":
				var heavy_res := defender.data.is_boss or defender.has_tag(&"stagger_resistant") or (now_t < defender.stagger_immunity_until_tick)
				if not heavy_res:
					var sdur := compute_status_duration(defender, "staggered", maxi(1, art.stagger_turns))
					if sdur > 0:
						defender.apply_status("staggered", sdur)
						defender.stagger_immunity_until_tick = now_t + 160 # Bounded anti infinite stun-lock!
						EnemyIntentService.clear_intent(defender, "STAGGERED", now_t + 85, art.display_name)
						defender.next_ready_tick = maxi(defender.next_ready_tick, now_t + 85)
						if refresh_telegraphs_cb.is_valid():
							refresh_telegraphs_cb.call()
						_emit_event(PresentationEvent.make(
							&"actor_staggered", attacker.entity_id, attacker.data.display_name,
							defender.entity_id, defender.data.display_name,
							attacker.grid_pos, defender.grid_pos, art.id, art.display_name, sdur, &"stagger"
						))

			# Shared Displacement (Knockback / Pull / Passing / Clinch)
			if art.knockback_distance > 0:
				var pre_kb := defender.grid_pos
				var kb_res := DisplacementResolver.resolve_displacement(grid, defender, defender.grid_pos - attacker.grid_pos, art.knockback_distance, force_score, reduced)
				if int(kb_res.get("moved", 0)) > 0:
					combat_log.emit("%s drives %s back %d tile(s)." % [art.display_name, defender.data.display_name, int(kb_res["moved"])])
					_emit_event(PresentationEvent.make(
						&"actor_displaced", attacker.entity_id, attacker.data.display_name,
						defender.entity_id, defender.data.display_name,
						pre_kb, defender.grid_pos, art.id, art.display_name, int(kb_res["moved"]), &"knockback", &"knockback",
						{"collided": bool(kb_res.get("collided", false))}
					))
				elif kb_res.has("reason"):
					combat_log.emit(String(kb_res["reason"]))
				if bool(kb_res.get("collided", false)):
					var cdmg := int(kb_res.get("collision_damage", 4))
					combat_log.emit("%s slams into %s for +%d impact damage!" % [defender.data.display_name, String(kb_res.get("collision_name", "obstacle")), cdmg])
					apply_damage(defender, cdmg, "Collision Impact", attacker.entity_id, attacker.data.display_name, &"blunt", defender.grid_pos)
			elif art.pull_distance > 0:
				var pre_pull := defender.grid_pos
				var pull_res := DisplacementResolver.resolve_displacement(grid, defender, attacker.grid_pos - defender.grid_pos, art.pull_distance, force_score, reduced)
				if int(pull_res.get("moved", 0)) > 0:
					combat_log.emit("%s hooks %s closer." % [art.display_name, defender.data.display_name])
					_emit_event(PresentationEvent.make(
						&"actor_displaced", attacker.entity_id, attacker.data.display_name,
						defender.entity_id, defender.data.display_name,
						pre_pull, defender.grid_pos, art.id, art.display_name, int(pull_res["moved"]), &"pull", &"hook"
					))
				elif pull_res.has("reason"):
					combat_log.emit(String(pull_res["reason"]))

			if art.movement_pattern == &"clinch_turn":
				defender.set_facing_from_delta(defender.grid_pos - attacker.grid_pos)
				combat_log.emit("Clinch twists %s off-line." % defender.data.display_name)

			if attacker.has_tag(&"applies_charged_on_melee"):
				var cdur := compute_status_duration(defender, "charged", 2)
				if cdur > 0:
					defender.apply_status("charged", cdur)

	# Post-hit repositioning (Draw Cut / Retreating Thrust / Passing Cut)
	if art.movement_pattern == &"retreat_step":
		var back_cell := attacker.grid_pos - step_dir
		if grid.is_walkable(back_cell) and grid.get_actor_at(back_cell) == null and grid.has_diagonal_step_clearance(attacker.grid_pos, back_cell):
			grid.move_actor(attacker, back_cell)
			attacker.sync_visual_position(true, reduced)
	elif art.movement_pattern == &"pass_through":
		var pass_dest := target_pos + step_dir
		if grid.is_walkable(pass_dest) and grid.get_actor_at(pass_dest) == null and grid.has_diagonal_step_clearance(target_pos, pass_dest):
			grid.move_actor(attacker, pass_dest)
			attacker.sync_visual_position(true, reduced)
			attacker.set_facing_from_delta(target_pos - attacker.grid_pos)

	# Axe Hurl drops recoverable thrown weapon on target tile (or origin if invalid)
	if art.disarms_weapon and attacker.is_player:
		var drop_cell := target_pos if grid.in_bounds(target_pos) else attacker.grid_pos
		CampaignState.run_thrown_weapon_id = CampaignState.run_equipped_primary_weapon
		CampaignState.run_thrown_weapon_cell = drop_cell
		combat_log.emit("Hurled %s lands at (%d, %d) — step onto it to retrieve!" % [w.display_name if w != null else "weapon", drop_cell.x, drop_cell.y])

	return {"valid": true, "hit": hit_any, "last_res": last_res}


func resolve_ranged(attacker: Actor, defender: Actor, base_damage: int, weapon_name: String, proj_key: StringName = &"drone_bolt") -> Dictionary:
	var prof := AttackProfile.make_projectile_profile(
		attacker.entity_id if attacker != null else "",
		attacker.data.display_name if (attacker != null and attacker.data != null) else "Shooter",
		weapon_name,
		base_damage,
		2 if proj_key == &"sentry_beam" else 1,
		&"pierce"
	)
	return resolve_ranged_profile(attacker, defender, prof, proj_key)


func resolve_ranged_profile(attacker: Actor, defender: Actor, profile: AttackProfile, proj_key: StringName = &"drone_bolt") -> Dictionary:
	if attacker != null:
		attacker.set_facing_from_delta(defender.grid_pos - attacker.grid_pos)
	var now_t := _now_tick()
	var base_damage := profile.base_damage
	var def_res := DefenceResolver.resolve_incoming_defence(attacker, defender, base_damage, base_damage, now_t, false)
	var dmg := maxi(1, int(def_res.get("damage", base_damage)))
	var outcome := String(def_res.get("outcome", "unblocked"))
	if outcome == "parried":
		dmg = maxi(1, roundi(float(base_damage) * 0.25))
		combat_log.emit("Your guard/parry deflects %s's %s! (%d dmg)" % [profile.source_name, profile.action_name, dmg])
	elif outcome in ["blocked", "overwhelmed"]:
		combat_log.emit("%s (%d dmg)" % [String(def_res.get("reason", "Blocked")), dmg])
	else:
		if outcome == "bypassed_arc":
			combat_log.emit(String(def_res.get("reason", "")))
	if attacker != null:
		_emit_event(PresentationEvent.make(
			&"projectile_fired", attacker.entity_id, profile.source_name,
			defender.entity_id, defender.data.display_name,
			attacker.grid_pos, defender.grid_pos, profile.action_id, profile.action_name, dmg, profile.damage_type, proj_key
		))
	var explicit_z := profile.target_zone_id
	if explicit_z == "" and attacker != null and not attacker.current_intent.is_empty():
		explicit_z = String(attacker.current_intent.get("target_body_zone", ""))
	var atk_pos := attacker.grid_pos if attacker != null else defender.grid_pos + Vector2i(0, -1)
	_attack_seq += 1
	var region_id := BodyConditionResolver.pick_struck_region(defender.anatomy_state, atk_pos, defender.grid_pos, defender.facing, null, explicit_z, now_t + _attack_seq)
	profile.base_damage = dmg
	profile.target_zone_id = region_id
	return apply_attack_profile(defender, profile, atk_pos, 0.90)


func apply_attack_profile(target: Actor, profile: AttackProfile, source_cell: Vector2i = Vector2i.ZERO, region_share: float = 0.65) -> Dictionary:
	if target == null or target.is_dead:
		return {"damage": 0, "residual_damage": 0, "defeated": true, "injury_prevented": true}
	var dmg_type := profile.damage_type
	var raw_amt := maxi(1, profile.base_damage)
	var haz_mit := ProtectionResolver.get_hazard_mitigation(dmg_type)
	if target.is_player and float(haz_mit.get("reduction_ratio", 0.0)) > 0.0:
		raw_amt = maxi(1, roundi(float(raw_amt) * (1.0 - float(haz_mit["reduction_ratio"]))))

	_attack_seq += 1
	var use_reg := profile.target_zone_id
	if target.anatomy_state != null and (use_reg == "" or not target.anatomy_state.region_states.has(use_reg)):
		use_reg = BodyConditionResolver.pick_struck_region(target.anatomy_state, source_cell, target.grid_pos, target.facing, null, "", _now_tick() + _attack_seq)

	var armor_res := ProtectionResolver.resolve_armor_hit(target, use_reg, profile, raw_amt)
	var residual := int(armor_res.get("residual_damage", raw_amt))
	var absorbed := int(armor_res.get("absorbed_damage", 0))
	var armor_broken := (String(armor_res.get("outcome", "")) == "broken")
	var penetrated := bool(armor_res.get("penetrated", false))
	var injury_prevented := bool(armor_res.get("injury_prevented", false)) or residual <= 0
	var rname := _get_region_name(target, use_reg)

	if target.is_player and bool(armor_res.get("is_armored", false)) and (absorbed > 0 or int(armor_res.get("durability_loss", 0)) > 0):
		_emit_event(PresentationEvent.make(
			&"armour_deflected", profile.source_id, profile.source_name,
			target.entity_id, target.data.display_name,
			source_cell, target.grid_pos, profile.action_id, String(armor_res.get("armor_name", "Armor")), absorbed, dmg_type, &"armour_deflect",
			{"region_id": use_reg, "region_name": rname, "absorbed": absorbed, "durability": int(armor_res.get("durability_after", 0)), "max_durability": int(armor_res.get("max_durability", 1))}
		))

	var old_hp := target.current_hp
	if not target.is_player and profile.source_id == "player":
		RelationshipResolver.dynamic_overrides["%s->player" % target.entity_id] = &"hostile"
		target.alerted = true
	var pre_caps: Dictionary = AnatomyCapabilityService.evaluate_actor_capabilities(target) if target.anatomy_state != null else {}
	var pre_armor_res_val := int(armor_res.get("structure_resistance", 0))
	if not target.is_player and target.anatomy_state == null:
		target.current_hp = maxi(0, target.current_hp - residual)
	_last_hit_label = profile.action_name
	_last_overkill = 0
	if profile.source_id == "player":
		CampaignState.run_telemetry["damage_dealt"] = int(CampaignState.run_telemetry.get("damage_dealt", 0)) + maxi(0, residual)
	elif target.is_player:
		CampaignState.run_telemetry["damage_taken"] = int(CampaignState.run_telemetry.get("damage_taken", 0)) + maxi(0, residual)

	var reg_hit_meta: Dictionary = {
		"armor": armor_res,
		"region_id": use_reg,
		"region_name": rname,
		"action_id": String(profile.action_id),
		"action_name": profile.action_name,
		"source_id": profile.source_id,
		"source_name": profile.source_name,
		"delivery_kind": String(profile.delivery_kind),
		"damage_type": String(dmg_type),
		"raw_amount": raw_amt,
		"residual_damage": residual,
		"absorbed_damage": absorbed,
		"penetration": profile.penetration,
		"penetrated": penetrated,
		"armor_broken": armor_broken,
		"injury_prevented": injury_prevented,
	}
	var local_dmg := 0
	var inj_added := {}

	if target.anatomy_state != null and residual > 0:
		var eff_share := clampf(region_share, 0.70, 1.50)
		local_dmg = maxi(1, roundi(float(residual) * eff_share))
		var td := ContentRegistry.get_anatomy(target.anatomy_state.definition_id)
		var bleed_cap := td.bleed_capable if td != null else true
		var is_mech := (td != null and td.tissue_type == &"mechanical")
		var spill_dmg := 0
		if target.anatomy_state.region_states.has(use_reg):
			var pre_rs: Dictionary = target.anatomy_state.region_states[use_reg]
			var pre_int := int(pre_rs.get("integrity", 1))
			if pre_int <= 0:
				var p_id := String(pre_rs.get("parent_region_id", ""))
				if p_id != "" and target.anatomy_state.region_states.has(p_id) and int(target.anatomy_state.region_states[p_id].get("integrity", 0)) > 0:
					use_reg = p_id
					rname = _get_region_name(target, use_reg)
				elif not is_mech:
					# Repeated blows into an already destroyed biological limb/skin transfer shock into the trunk torso (and vitals)
					if target.anatomy_state.region_states.has("torso") and int(target.anatomy_state.region_states["torso"].get("integrity", 0)) > 0:
						use_reg = "torso"
						rname = _get_region_name(target, use_reg)
					elif target.anatomy_state.region_states.has("chest") and int(target.anatomy_state.region_states["chest"].get("integrity", 0)) > 0:
						use_reg = "chest"
						rname = _get_region_name(target, use_reg)
					elif td != null:
						for vn in td.vital_node_ids:
							var vns := String(vn)
							if target.anatomy_state.region_states.has(vns) and int(target.anatomy_state.region_states[vns].get("integrity", 0)) > 0:
								use_reg = vns
								rname = _get_region_name(target, use_reg)
								break
			elif local_dmg > pre_int:
				spill_dmg = maxi(1, local_dmg - pre_int)
		var anat_res := target.anatomy_state.damage_region(use_reg, local_dmg, dmg_type, penetrated, bleed_cap and not injury_prevented)
		# Overkill shock on a severed biological region/chassis core cascades into connected core organs/vitals
		if spill_dmg > 0 and td != null:
			var allow_vital_spill := (not is_mech) or (use_reg in ["chassis_shell", "processor_bay"])
			if allow_vital_spill:
				var shocked := false
				for oid in target.anatomy_state.organ_states.keys():
					var org: Dictionary = target.anatomy_state.organ_states[oid]
					if bool(org.get("is_vital", false)) and int(org.get("integrity", 0)) > 0 and (String(org.get("region_id", "")) == use_reg or not is_mech):
						var o_cur := int(org.get("integrity", 0))
						var o_mx := maxi(1, int(org.get("max_integrity", 20)))
						var o_nx := maxi(0, o_cur - spill_dmg)
						org["integrity"] = o_nx
						org["state"] = AnatomyState.classify_organ_state(float(o_nx) / float(o_mx))
						shocked = true
						break
				if not shocked and not is_mech:
					for vn in td.vital_node_ids:
						var vns := String(vn)
						if vns != use_reg and target.anatomy_state.region_states.has(vns) and int(target.anatomy_state.region_states[vns].get("integrity", 0)) > 0:
							target.anatomy_state.damage_region(vns, spill_dmg, dmg_type, true, false)
							break
		inj_added = anat_res.get("injury_added", {})
		var cur_rs := target.anatomy_state.get_region(use_reg)
		var old_st := String(anat_res.get("old_state", "normal"))
		var new_st := String(anat_res.get("new_state", "normal"))
		var eff_note := ""
		if target.is_player:
			var p_caps := AnatomyCapabilityService.evaluate_actor_capabilities(target)
			for p in (p_caps.get("provenance", []) as Array):
				var pd: Dictionary = p
				if String(pd.get("region_id", "")) == use_reg:
					eff_note = String(pd.get("explanation", ""))
					break
		reg_hit_meta.merge({
			"region_id": use_reg,
			"region_name": rname,
			"local_dmg": local_dmg,
			"hp_dmg": residual,
			"old_state": old_st,
			"new_state": new_st,
			"integrity": int(cur_rs.get("integrity", 0)),
			"max_integrity": int(cur_rs.get("max_integrity", 1)),
			"effect_summary": eff_note if eff_note != "" else String(inj_added.get("effect_summary", "")),
			"injury_title": String(inj_added.get("title", "")),
			"injury_severity": String(inj_added.get("severity", "")),
			"injury_category": String(inj_added.get("category", "")),
			"injury_bleeding": bool(inj_added.get("bleeding", false)),
			"bleed_rate": int(inj_added.get("bleed_rate", 0)),
			"injury_effect": String(inj_added.get("effect_summary", "")),
			"vital_impacted": anat_res.get("vital_impacted", []),
			"organs_affected": anat_res.get("organs_affected", []),
			"condition_triggered": String(anat_res.get("condition_triggered", "")),
		}, true)
		if not target.is_player:
			var sum_int := 0
			for rs_v in target.anatomy_state.region_states.values():
				sum_int += int(rs_v.get("integrity", 0))
			target.current_hp = maxi(1 if sum_int > 0 else 0, target.current_hp - residual)
	elif target.is_player and residual <= 0:
		injury_prevented = true

	# Concise causal combat log entry (Sec 8.5): Attack -> Hit Part -> Armor Result -> Residual Body Effect -> Injury
	var arm_summary := "Unarmored"
	if bool(armor_res.get("is_armored", false)):
		arm_summary = "%s %s (%d/%d)" % [
			String(armor_res.get("armor_name", "Armor")),
			String(armor_res.get("outcome", "absorbed")).to_upper(),
			int(armor_res.get("durability_after", 0)),
			int(armor_res.get("max_durability", 1)),
		]
	var inj_str := ""
	if not inj_added.is_empty():
		inj_str = " -> " + String(inj_added.get("title", "Injury"))
		if bool(inj_added.get("bleeding", false)):
			inj_str += " [BLEEDING]"
	elif injury_prevented:
		inj_str = " -> No injury"
	combat_log.emit("%s -> %s (%s) -> %s%s" % [
		profile.action_name,
		rname if rname != "" else target.data.display_name,
		arm_summary,
		("%d body dmg" % local_dmg) if local_dmg > 0 else "0 dmg",
		inj_str,
	])
	if armor_broken:
		combat_log.emit("[ALERT] %s's %s is BROKEN (0 durability)!" % [target.data.display_name, String(armor_res.get("armor_name", "Armor"))])

	# Causal survival check (Player: Vital Systems ONLY; Enemy: Species Causal Collapse!)
	var defeated := false
	if target.is_player:
		if target.anatomy_state != null:
			var p_def := ContentRegistry.get_anatomy(target.anatomy_state.definition_id)
			var vf := target.anatomy_state.check_vital_failure(p_def)
			if bool(vf.get("failed", false)):
				defeated = true
				target.anatomy_state.defeat_cause = String(vf.get("cause", "Vital failure"))
				target.anatomy_state.causal_defeat_nodes = (vf.get("failed_nodes", []) as Array).duplicate()
				combat_log.emit("CRITICAL VITAL FAILURE: %s" % target.anatomy_state.defeat_cause)
				_handle_defeat(target, profile.source_id)
	else:
		var causal := _evaluate_and_apply_causal_survival(target, use_reg, profile.action_name, residual)
		if bool(causal.get("forced_defeat", false)) or (target.anatomy_state == null and target.current_hp <= 0):
			defeated = true
			target.current_hp = 0
			if target.anatomy_state != null and target.anatomy_state.defeat_cause != "":
				combat_log.emit(target.anatomy_state.defeat_cause)
			_handle_defeat(target, profile.source_id)

	target.flash_hit(Color(0.65, 0.85, 1.35) if residual <= 0 else Color(1.6, 0.35, 0.35))
	target.refresh_badges()
	actor_health_changed.emit(target.entity_id, old_hp, target.current_hp)

	if target.anatomy_state != null:
		reg_hit_meta["target_body_status"] = target.get_overall_body_status()
	reg_hit_meta["target_defeated"] = defeated

	var post_caps: Dictionary = AnatomyCapabilityService.evaluate_actor_capabilities(target) if target.anatomy_state != null else {}
	var cap_deltas: Array[String] = _diff_capability_changes(pre_caps, post_caps)
	var inj_label := "none"
	if not inj_added.is_empty():
		inj_label = "%s (%s)" % [String(inj_added.get("severity", "minor")), String(inj_added.get("title", "injury"))]
	CombatTraceLogger.record_attack({
		"tick": _now_tick(),
		"attacker": profile.source_id if profile.source_id != "" else profile.source_name,
		"attack": String(profile.action_id if profile.action_id != &"" else profile.action_name),
		"threat_class": String(profile.get_threat_class() if profile.has_method("get_threat_class") else "moderate"),
		"target": target.entity_id if target.entity_id != "" else target.data.display_name,
		"hit_structure": use_reg if use_reg != "" else "body",
		"raw_force": raw_amt,
		"armor_absorbed": absorbed,
		"penetration_after_armor": residual,
		"structure_resistance": pre_armor_res_val,
		"final_integrity_loss": local_dmg,
		"injury": inj_label,
		"capability_changes": cap_deltas,
		"survival_check": ("FAILED: %s" % target.anatomy_state.defeat_cause) if (defeated and target.anatomy_state != null and target.anatomy_state.defeat_cause != "") else ("failed" if defeated else "passed"),
	})

	if event_bus != null:
		_emit_event(PresentationEvent.make(
			&"damage_applied", profile.source_id, profile.source_name if profile.source_name != "" else profile.action_name,
			target.entity_id, target.data.display_name,
			source_cell, target.grid_pos, profile.action_id, profile.action_name, residual, dmg_type
		))
		if use_reg != "":
			_emit_event(PresentationEvent.make(
				&"body_region_hit", profile.source_id, profile.source_name if profile.source_name != "" else profile.action_name,
				target.entity_id, target.data.display_name,
				source_cell, target.grid_pos, StringName(use_reg), String(reg_hit_meta.get("region_name", use_reg)), residual, dmg_type, &"region_hit",
				reg_hit_meta
			))

	return {
		"damage": residual,
		"residual_damage": residual,
		"absorbed_damage": absorbed,
		"armor": armor_res,
		"injury_prevented": injury_prevented,
		"defeated": defeated,
		"region_id": use_reg,
		"old_hp": old_hp,
		"new_hp": target.current_hp,
	}


func apply_damage(target: Actor, amount: int, source_label: String, killer_id: String = "", source_name: String = "", damage_type: StringName = &"physical", source_cell: Vector2i = Vector2i.ZERO, region_id: String = "", region_share: float = 0.35) -> Dictionary:
	var prof := AttackProfile.new()
	prof.source_id = killer_id
	prof.source_name = source_name if source_name != "" else source_label
	prof.action_id = StringName(source_label.to_lower().replace(" ", "_"))
	prof.action_name = source_label
	prof.delivery_kind = &"hazard" if damage_type in [&"electrical", &"corrosive", &"heat", &"biological", &"spored"] else &"melee"
	prof.damage_type = &"blunt" if damage_type == &"physical" else damage_type
	prof.base_damage = maxi(1, amount)
	prof.target_zone_id = region_id
	prof.penetration = 2 if prof.damage_type in [&"electrical", &"corrosive", &"heat"] else 0
	return apply_attack_profile(target, prof, source_cell, maxf(0.45, region_share))


func _evaluate_and_apply_causal_survival(target: Actor, hit_region: String, source_label: String, eff_dmg: int) -> Dictionary:
	if target == null or target.anatomy_state == null or target.is_player:
		return {"forced_defeat": false}
	var anat := target.anatomy_state
	var anat_def := ContentRegistry.get_anatomy(anat.definition_id)
	var surv := SurvivalResolver.evaluate_survival(target)
	if not bool(surv.get("defeated", false)):
		return {"forced_defeat": false}

	var failed_nodes: Array = surv.get("failed_nodes", [])
	anat.causal_defeat_nodes = []
	for fn in failed_nodes:
		anat.causal_defeat_nodes.append(String(fn))
	var reason_detail := ", ".join(anat.causal_defeat_nodes)
	if reason_detail == "" and hit_region != "":
		reason_detail = _get_region_name(target, hit_region)
	if source_label != "" and eff_dmg > 0:
		reason_detail = "%s via %s (%d dmg)" % [reason_detail if reason_detail != "" else String(surv.get("cause", "Vital failure")), source_label, eff_dmg]
	if anat_def != null and anat_def.defeat_cause_template != "" and anat_def.defeat_cause_template.contains("%s"):
		anat.defeat_cause = anat_def.defeat_cause_template % reason_detail
	elif anat_def != null and anat_def.defeat_cause_template != "":
		anat.defeat_cause = "%s (%s)" % [anat_def.defeat_cause_template, reason_detail]
	else:
		anat.defeat_cause = String(surv.get("cause", "Defeated: %s" % reason_detail))
	return {"forced_defeat": true, "causal_nodes": anat.causal_defeat_nodes}


func _check_active_guard_redirection(attacker: Actor, defender: Actor) -> Dictionary:
	if defender == null or defender.guard_turns <= 0 or defender.guard_dir == Vector2i.ZERO:
		return {"redirected": false}
	var inc_vec := attacker.grid_pos - defender.grid_pos
	var inc_dir := Vector2i(signi(inc_vec.x), signi(inc_vec.y))
	var dot := inc_dir.x * defender.guard_dir.x + inc_dir.y * defender.guard_dir.y
	return {"redirected": dot > 0} # Attacker stands in the guarded frontal arc!


func _pick_flank_step(origin: Vector2i, target: Vector2i) -> Vector2i:
	for n in grid.get_cardinal_neighbors(target):
		if n != origin and grid.is_walkable(n) and grid.get_actor_at(n) == null and GridService.manhattan(origin, n) <= 2:
			return n
	return origin


func _get_region_name(actor: Actor, reg_id: String) -> String:
	if actor == null or actor.anatomy_state == null or reg_id == "":
		return ""
	var rs := actor.anatomy_state.get_region(reg_id)
	return String(rs.get("display_name", ""))


func _diff_capability_changes(before_c: Dictionary, after_c: Dictionary) -> Array[String]:
	var diffs: Array[String] = []
	if before_c.is_empty() or after_c.is_empty():
		return diffs
	var checks := [
		["movement_delay_mult", "move_delay", true],
		["melee_force_mult", "melee_force", false],
		["grip_effectiveness", "grip", false],
		["stamina_recovery_mult", "stamina_rec", false],
		["accuracy_mod", "accuracy", false],
		["sight_range_delta", "sight", false],
	]
	for item in checks:
		var k: String = item[0]
		var lbl: String = item[1]
		var bv := float(before_c.get(k, 0.0))
		var av := float(after_c.get(k, 0.0))
		if absf(av - bv) >= 0.01:
			if k in ["accuracy_mod", "sight_range_delta"]:
				diffs.append("%s %+d" % [lbl, roundi(av - bv)])
			else:
				diffs.append("%s %+d%%" % [lbl, roundi((av - bv) * 100.0)])
	for bk in ["can_move", "can_track", "can_charge_or_lunge", "special_attack_disabled"]:
		if bool(before_c.get(bk, true)) != bool(after_c.get(bk, true)):
			diffs.append("%s=%s" % [bk, str(after_c.get(bk, false))])
	return diffs


func _dir_name(d: Vector2i) -> String:
	if d == Vector2i(0, -1): return "North"
	if d == Vector2i(0, 1): return "South"
	if d == Vector2i(-1, 0): return "West"
	if d == Vector2i(1, 0): return "East"
	return "Front"


func _handle_defeat(target: Actor, killer_id: String) -> void:
	target.is_dead = true
	target.pending_telegraph.clear()
	grid.unregister_actor(target)

	var spawned_drops: Array[Dictionary] = []
	if not target.is_player:
		DefeatSnapshotService.capture_defeat_snapshot(target, killer_id, _last_hit_label, _now_tick())
		CampaignState.record_enemy_defeated(String(target.data.id))
		CampaignState.record_entity_discovered(String(target.data.id))
		if killer_id == "player":
			CampaignState.award_xp(12 if not target.data.is_boss else 45, "Defeated %s" % target.data.display_name)
		if event_bus == null:
			combat_log.emit("%s is defeated!" % target.data.display_name)
		if remains_service != null:
			remains_service.create_remains_for_actor(target, _last_hit_label, _last_overkill)
		if target.data.is_boss:
			CampaignState.run_boss_defeated = true
			CampaignState.boss_defeated_ever = true
			CampaignState.record_knowledge_note("note_boss_defeated")
			boss_defeated.emit(target.entity_id)
	actor_defeated.emit(target.entity_id, killer_id, spawned_drops)
	if not target.is_player:
		target.queue_free()


func damage_prop(ent: WorldEntity, amount: int, source_label: String) -> Dictionary:
	if ent == null or not is_instance_valid(ent) or ent.data == null:
		return {"damage": 0, "destroyed": false}
	if not ent.data.destructible or ent.state.current_hp <= 0:
		return {"damage": 0, "destroyed": false}
	var dmg := maxi(1, amount)
	var old_hp := ent.state.current_hp
	ent.state.current_hp = maxi(0, old_hp - dmg)
	combat_log.emit("%s strikes %s for %d damage (%d/%d HP)." % [
		source_label, ent.get_display_name(), dmg, ent.state.current_hp, ent.data.max_hp
	])
	if ent.state.current_hp <= 0:
		var pos := ent.state.origin_cell
		var eid := ent.state.entity_id
		if not ent.state.is_searched and not ent.state.contained_items.is_empty() and drop_spawner.is_valid():
			drop_spawner.call(pos, ent.state.contained_items)
			ent.state.contained_items.clear()
		if effect_resolver != null and effect_resolver.hazards != null and effect_resolver.hazards.env != null:
			var env := effect_resolver.hazards.env
			if ent.data.on_destroy_liquid_id != &"":
				for occ in ent.get_occupied_cells():
					env.spawn_liquid(occ, ent.data.on_destroy_liquid_id, 2, eid)
				combat_log.emit("%s shatters, spilling %s!" % [ent.get_display_name(), String(ent.data.on_destroy_liquid_id)])
			if ent.data.on_destroy_gas_id != &"":
				env.spawn_gas_burst(pos, ent.data.on_destroy_gas_id, maxi(1, ent.data.max_radius), 2, eid)
				combat_log.emit("%s ruptures and releases %s!" % [ent.get_display_name(), String(ent.data.on_destroy_gas_id).replace("_", " ")])
			env.sync_visuals()
		grid.unregister_entity(ent)
		combat_log.emit("%s shatters!" % ent.get_display_name())
		prop_destroyed.emit(eid, pos)
		ent.queue_free()
		return {"damage": dmg, "destroyed": true, "old_hp": old_hp, "new_hp": 0}
	return {"damage": dmg, "destroyed": false, "old_hp": old_hp, "new_hp": ent.state.current_hp}
