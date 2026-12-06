class_name TurnManager
extends Node

enum State {
	PLAYER_INPUT,
	PLAYER_ACTION_RESOLVE,
	ENEMY_PHASE,
	ENVIRONMENT_PHASE,
	STATUS_AND_COOLDOWN_TICK,
	PRESENTATION,
	RUN_ENDED,
}

signal action_resolved(result: Dictionary)
signal turn_started(turn_index: int)
signal turn_completed(turn_index: int)
signal log_message(msg: String)
signal run_ended(outcome: String)

var state: State = State.PLAYER_INPUT
var turn_index: int = 0
var world_time_accum: int = 0
var scheduler: TickScheduler = TickScheduler.new()
var global_tick: int:
	get:
		return scheduler.global_tick
	set(v):
		scheduler.global_tick = v

var grid: GridService
var combat: CombatResolver
var interaction: InteractionResolver
var hazards: HazardSystem
var enemy_ai: EnemyAI
var player: Actor
var event_bus: PresentationEventBus
var cargo_service: CargoService
var capture_service: CaptureService
var get_enemies_cb: Callable
var refresh_fov_cb: Callable
var refresh_telegraphs_cb: Callable
var get_visible_cells_cb: Callable


func setup(
	p_grid: GridService,
	p_combat: CombatResolver,
	p_interaction: InteractionResolver,
	p_hazards: HazardSystem,
	p_enemy_ai: EnemyAI,
	p_player: Actor,
	p_get_enemies_cb: Callable,
	p_refresh_fov_cb: Callable,
	p_refresh_telegraphs_cb: Callable,
	p_get_visible_cells_cb: Callable = Callable()
) -> void:
	grid = p_grid
	combat = p_combat
	interaction = p_interaction
	hazards = p_hazards
	enemy_ai = p_enemy_ai
	player = p_player
	get_enemies_cb = p_get_enemies_cb
	refresh_fov_cb = p_refresh_fov_cb
	refresh_telegraphs_cb = p_refresh_telegraphs_cb
	get_visible_cells_cb = p_get_visible_cells_cb
	state = State.PLAYER_INPUT
	turn_index = 0
	world_time_accum = 0
	scheduler.reset()
	if player != null:
		player.readiness = 0
		player.next_ready_tick = 0


func can_accept_player_input() -> bool:
	return state == State.PLAYER_INPUT


func request_action(action: Dictionary) -> Dictionary:
	if state != State.PLAYER_INPUT or player == null or player.is_dead:
		return {"valid": false, "reason": "Busy."}

	if event_bus != null:
		event_bus.begin_turn(turn_index)

	var kind := String(action.get("type", ""))
	var res := _validate_and_resolve_player_action(kind, action)
	if not bool(res.get("valid", false)):
		var reason := String(res.get("reason", "Invalid action."))
		if reason != "":
			log_message.emit(reason)
		action_resolved.emit(res)
		return res

	if bool(res.get("extracted", false)):
		state = State.RUN_ENDED
		action_resolved.emit(res)
		run_ended.emit("extracted")
		return res

	var time_cost := maxi(1, int(res.get("time_cost", 100 if int(res.get("turn_cost", 0)) > 0 else 0)))
	if int(res.get("time_cost", 0)) <= 0 and int(res.get("turn_cost", 0)) <= 0:
		action_resolved.emit(res)
		return res

	# Valid world action -> advance player's next_ready_tick and run deterministic TickScheduler
	turn_started.emit(turn_index)
	state = State.PLAYER_ACTION_RESOLVE
	player.next_ready_tick = scheduler.global_tick + time_cost
	player.readiness = scheduler.global_tick - player.next_ready_tick
	if refresh_fov_cb.is_valid():
		refresh_fov_cb.call()

	if player.is_dead:
		_finish_death()
		return res

	if not _advance_scheduler_until_player_ready():
		return res

	if refresh_fov_cb.is_valid():
		refresh_fov_cb.call()
	if refresh_telegraphs_cb.is_valid():
		refresh_telegraphs_cb.call()
	turn_completed.emit(turn_index)
	action_resolved.emit(res)

	state = State.PRESENTATION
	_unlock_after_presentation()
	return res


func _advance_scheduler_until_player_ready() -> bool:
	var guard_iters := 0
	var enemy_streak: Dictionary = {}
	while scheduler.global_tick < player.next_ready_tick and guard_iters < 64:
		guard_iters += 1
		var enemies := _sorted_living_enemies()
		for en in enemies:
			if en.next_ready_tick < scheduler.global_tick:
				en.next_ready_tick = scheduler.global_tick

		var next_actor := TickScheduler.select_next_actor(player, enemies)
		if next_actor == null:
			break

		var target_tick := mini(next_actor.next_ready_tick, player.next_ready_tick)
		if target_tick > scheduler.global_tick:
			if not _advance_global_tick_to(target_tick):
				return false

		player.readiness = scheduler.global_tick - player.next_ready_tick
		for en in enemies:
			en.readiness = scheduler.global_tick - en.next_ready_tick

		if next_actor == player or player.next_ready_tick <= scheduler.global_tick:
			break

		if not is_instance_valid(next_actor) or next_actor.is_dead:
			continue

		state = State.ENEMY_PHASE
		var cnt := int(enemy_streak.get(next_actor.entity_id, 0)) + 1
		enemy_streak[next_actor.entity_id] = cnt
		if cnt == 2 and next_actor.alerted:
			log_message.emit("%s acts swiftly (%dx) during your action recovery!" % [next_actor.data.display_name, cnt])
		elif cnt > 2 and next_actor.alerted:
			log_message.emit("%s presses its tempo advantage (%dx)!" % [next_actor.data.display_name, cnt])

		var pre_pos := next_actor.grid_pos
		next_actor.remove_meta("next_action_delay_override") if next_actor.has_meta("next_action_delay_override") else null
		enemy_ai.take_turn(next_actor, player)
		if player.is_dead:
			_finish_death()
			return false
		# Spear Lance Brace interrupt when enemy steps/charges into player's braced lane!
		if not next_actor.is_dead and next_actor.grid_pos != pre_pos and player.brace_turns > 0 and _is_in_brace_lane(next_actor.grid_pos):
			player.brace_turns = 0
			var brace_art := ContentRegistry.get_weapon_art(&"spear_thrust")
			if brace_art != null:
				log_message.emit("Your braced spear intercepts %s mid-advance!" % next_actor.data.display_name)
				combat.resolve_weapon_art(player, brace_art, next_actor.grid_pos, [next_actor.grid_pos])
				if not next_actor.is_dead:
					EnemyIntentService.clear_intent(next_actor, "STAGGERED", scheduler.global_tick + 85, "Spear Brace")
					next_actor.apply_status("staggered", 1)
					next_actor.set_meta("next_action_delay_override", 85)

		if not next_actor.is_dead:
			var ovr := int(next_actor.get_meta("next_action_delay_override", -1))
			if next_actor.has_meta("next_action_delay_override"):
				next_actor.remove_meta("next_action_delay_override")
			var en_delay := ovr if ovr > 0 else maxi(1, _compute_enemy_action_delay(next_actor))
			next_actor.next_ready_tick = scheduler.global_tick + en_delay
			next_actor.readiness = scheduler.global_tick - next_actor.next_ready_tick
			var is_vis := get_visible_cells_cb.is_valid() and (get_visible_cells_cb.call() as Dictionary).has(next_actor.grid_pos)
			EnemyIntentService.refresh_intent_phase(next_actor, scheduler.global_tick, is_vis)

	if scheduler.global_tick < player.next_ready_tick:
		if not _advance_global_tick_to(player.next_ready_tick):
			return false
	player.readiness = 0
	for en in _sorted_living_enemies():
		en.readiness = scheduler.global_tick - en.next_ready_tick
		var vis_e := get_visible_cells_cb.is_valid() and (get_visible_cells_cb.call() as Dictionary).has(en.grid_pos)
		EnemyIntentService.refresh_intent_phase(en, scheduler.global_tick, vis_e)

	if player.stamina != null:
		CampaignState.run_player_stamina = player.stamina.current_stamina
	return true


func _advance_global_tick_to(target_tick: int) -> bool:
	while scheduler.world_pulse_next_tick <= target_tick:
		scheduler.global_tick = scheduler.world_pulse_next_tick
		scheduler.world_pulse_next_tick += 100
		if not _run_world_pulse():
			return false
		if player.is_dead:
			_finish_death()
			return false
	scheduler.global_tick = target_tick
	return true


func _run_world_pulse() -> bool:
	state = State.ENVIRONMENT_PHASE
	var all_actors: Array[Actor] = [player]
	for en in _sorted_living_enemies():
		all_actors.append(en)
	var player_died_hazard := hazards.resolve_environment_phase(all_actors)
	if player_died_hazard or player.is_dead:
		_finish_death()
		return false

	state = State.STATUS_AND_COOLDOWN_TICK
	_tick_all_statuses_and_cooldowns()
	InjuryStatusService.process_world_pulse_bleeds(all_actors, combat, scheduler.global_tick, func(m: String) -> void: log_message.emit(m))
	hazards.tick_temporary_fields()
	if player.is_dead:
		_finish_death()
		return false

	# Modest passive stamina & posture recovery on world tick
	for a in all_actors:
		if not is_instance_valid(a) or a.is_dead:
			continue
		if a.guard_turns > 0:
			a.guard_turns -= 1
		if a.brace_turns > 0:
			a.brace_turns -= 1
		if a.opening_turns > 0:
			a.opening_turns -= 1
		a.recover_posture(8)
	if player.stamina != null:
		var pas_rec := roundi(3.0 * BodyConditionResolver.get_recovery_multiplier(player.anatomy_state))
		player.stamina.recover(maxi(1, pas_rec))

	turn_index += 1
	return true


func _is_in_brace_lane(cell: Vector2i) -> bool:
	if player == null or player.brace_dir == Vector2i.ZERO:
		return false
	for r in [1, 2]:
		if player.grid_pos + player.brace_dir * r == cell:
			return true
	return false


func _compute_enemy_action_delay(en: Actor) -> int:
	return TickScheduler.get_typical_delay(en)


func get_upcoming_timeline(limit: int = 6) -> Array[Dictionary]:
	var vis: Dictionary = get_visible_cells_cb.call() if get_visible_cells_cb.is_valid() else {}
	return TickScheduler.get_upcoming_timeline(player, _sorted_living_enemies(), vis, limit)


func to_scheduler_dict() -> Dictionary:
	return scheduler.to_dict(player, _sorted_living_enemies())


func from_scheduler_dict(d: Dictionary) -> void:
	scheduler.from_dict(d, player, _sorted_living_enemies())


func _unlock_after_presentation() -> void:
	if state == State.RUN_ENDED:
		return
	var reduced := bool(CampaignState.settings.get("reduced_animation", false))
	if reduced or DisplayServer.get_name() == "headless" or not is_inside_tree():
		state = State.PLAYER_INPUT
		return
	var wait_sec := 0.14 if (event_bus != null and event_bus.has_visual_events_this_turn) else 0.04
	await get_tree().create_timer(wait_sec).timeout
	if state == State.PRESENTATION:
		state = State.PLAYER_INPUT


func _finish_death() -> void:
	state = State.RUN_ENDED
	if refresh_telegraphs_cb.is_valid():
		refresh_telegraphs_cb.call()
	run_ended.emit("died")


func _validate_and_resolve_player_action(kind: String, action: Dictionary) -> Dictionary:
	var reduced := bool(CampaignState.settings.get("reduced_animation", false))
	var vis_cells: Dictionary = get_visible_cells_cb.call() if get_visible_cells_cb.is_valid() else {}
	var spd_factor := float(MovementResolver.get_walk_timing(player).get("attr_factor", 1.0))
	var move_delay := MovementResolver.get_walk_time_cost(player)

	match kind:
		"move":
			var dir: Vector2i = action.get("dir", Vector2i.ZERO)
			if absi(dir.x) + absi(dir.y) != 1:
				return {"valid": false, "reason": "Cardinal movement only."}
			var target_pos := player.grid_pos + dir
			if not grid.in_bounds(target_pos) or not grid.cells.has(target_pos):
				return {"valid": false, "reason": "Blocked: wall."}
			var occ_actor := grid.get_actor_at(target_pos)
			if occ_actor != null and not occ_actor.is_dead and not occ_actor.is_player:
				# Bump-to-attack uses basic weapon fallback (or unarmed jab if winded & jab affordable)
				var arts := WeaponArtResolver.get_active_weapon_arts(player)
				var basic_art: WeaponArtData = null
				for a in arts:
					if a.is_basic_fallback:
						basic_art = a
						break
				if basic_art == null and not arts.is_empty():
					basic_art = arts[0]
				if basic_art == null:
					basic_art = ContentRegistry.get_weapon_art(&"unarmed_quick_jab")
				var cost := WeaponArtResolver.get_effective_stamina_cost(player, basic_art)
				if player.stamina != null and not player.stamina.can_pay(cost):
					var jab := ContentRegistry.get_weapon_art(&"unarmed_quick_jab")
					var jab_cost := WeaponArtResolver.get_effective_stamina_cost(player, jab)
					if jab != null and player.stamina.can_pay(jab_cost):
						basic_art = jab
						cost = jab_cost
					else:
						return {"valid": false, "reason": "Too winded for %s (%d/%d Stm). Press [F] to Recover." % [basic_art.display_name, player.stamina.current_stamina, cost]}
				player.stamina.spend(cost)
				combat.resolve_weapon_art(player, basic_art, occ_actor.grid_pos, [occ_actor.grid_pos])
				CampaignState.run_telemetry["arts_used"] = int(CampaignState.run_telemetry.get("arts_used", 0)) + 1
				CampaignState.record_weapon_mastery_use(String(CampaignState.run_equipped_primary_weapon))
				return {"valid": true, "turn_cost": 1, "time_cost": WeaponArtResolver.get_effective_time_cost(player, basic_art), "action": "bump_attack"}

			var destructible_prop := grid.get_destructible_entity_at(target_pos)
			if destructible_prop != null:
				var melee_dmg := CampaignState.get_melee_damage()
				var w := CampaignState.get_primary_weapon()
				combat.damage_prop(destructible_prop, melee_dmg, w.display_name if w != null else "Melee")
				return {"valid": true, "turn_cost": 1, "time_cost": move_delay, "action": "melee_prop"}

			if not grid.is_walkable(target_pos):
				for ent in grid.get_entities_at(target_pos):
					if ent.blocks_movement():
						if ent.data.entity_type == &"door" and not ent.state.is_open:
							return {"valid": false, "reason": "Blocked: closed door (press E to open)."}
						return {"valid": false, "reason": "Blocked: %s." % ent.get_display_name()}
				return {"valid": false, "reason": "Blocked: wall."}

			var old_pos := player.grid_pos
			player.set_facing_from_delta(dir)
			grid.move_actor(player, target_pos)
			if cargo_service != null:
				cargo_service.on_player_moved(old_pos)
			player.sync_visual_position(true, reduced)
			if CampaignState.run_thrown_weapon_cell == target_pos and CampaignState.run_thrown_weapon_id != "":
				var rw := ContentRegistry.get_weapon(StringName(CampaignState.run_thrown_weapon_id))
				CampaignState.run_thrown_weapon_cell = Vector2i(-1, -1)
				CampaignState.run_thrown_weapon_id = ""
				log_message.emit("Retrieved thrown %s!" % (rw.display_name if rw != null else "weapon"))
				CampaignState.campaign_changed.emit()
			if player.stamina != null:
				player.stamina.recover(3)
			var room := grid.get_room_at(target_pos)
			if room != null:
				CampaignState.record_room_visited(String(room.id))
			return {"valid": true, "turn_cost": 1, "time_cost": move_delay, "action": "move"}

		"run_move":
			var r_dir: Vector2i = action.get("dir", Vector2i.ZERO)
			var r_res := MovementResolver.resolve_run(grid, player, r_dir, cargo_service, event_bus, reduced)
			if not bool(r_res.get("valid", false)):
				return r_res
			for step_c in (r_res.get("path", []) as Array):
				var sc: Vector2i = step_c
				if CampaignState.run_thrown_weapon_cell == sc and CampaignState.run_thrown_weapon_id != "":
					var rw2 := ContentRegistry.get_weapon(StringName(CampaignState.run_thrown_weapon_id))
					CampaignState.run_thrown_weapon_cell = Vector2i(-1, -1)
					CampaignState.run_thrown_weapon_id = ""
					log_message.emit("Retrieved thrown %s!" % (rw2.display_name if rw2 != null else "weapon"))
					CampaignState.campaign_changed.emit()
				var rm_r := grid.get_room_at(sc)
				if rm_r != null:
					CampaignState.record_room_visited(String(rm_r.id))
			var stopped_by := String(r_res.get("stopped_by", ""))
			if stopped_by != "":
				log_message.emit("Run stops before %s." % stopped_by)
			return r_res

		"dash":
			var d_dir: Vector2i = action.get("dir", Vector2i.ZERO)
			var d_res := MovementResolver.resolve_dash(grid, player, d_dir, cargo_service, event_bus, reduced)
			if not bool(d_res.get("valid", false)):
				return d_res
			for step_d in (d_res.get("path", []) as Array):
				var sd: Vector2i = step_d
				if CampaignState.run_thrown_weapon_cell == sd and CampaignState.run_thrown_weapon_id != "":
					var rw3 := ContentRegistry.get_weapon(StringName(CampaignState.run_thrown_weapon_id))
					CampaignState.run_thrown_weapon_cell = Vector2i(-1, -1)
					CampaignState.run_thrown_weapon_id = ""
					log_message.emit("Retrieved thrown %s!" % (rw3.display_name if rw3 != null else "weapon"))
					CampaignState.campaign_changed.emit()
				var rm_d := grid.get_room_at(sd)
				if rm_d != null:
					CampaignState.record_room_visited(String(rm_d.id))
			log_message.emit("Dashed %d cell(s) (-%d Stm, %d Ticks)." % [
				(d_res.get("path", []) as Array).size(),
				int(d_res.get("stamina_spent", 18)),
				int(d_res.get("time_cost", 145)),
			])
			return d_res

		"weapon_art":
			var art_id := StringName(action.get("art_id", &""))
			var art := ContentRegistry.get_weapon_art(art_id)
			if art == null:
				return {"valid": false, "reason": "Unknown weapon art."}
			var target_pos_a: Vector2i = action.get("target_pos", Vector2i(-999, -999))
			var val := WeaponArtResolver.validate_art_target(grid, player, art, target_pos_a, vis_cells)
			if not bool(val.get("valid", false)):
				return {"valid": false, "reason": String(val.get("reason", "Invalid target."))}
			var cost := WeaponArtResolver.get_effective_stamina_cost(player, art)
			if player.stamina != null and not player.stamina.spend(cost):
				return {"valid": false, "reason": "Insufficient stamina."}
			var aff := WeaponArtResolver.compute_affected_cells(grid, player.grid_pos, target_pos_a, art)
			var exp_reg := String(action.get("target_region", ""))
			combat.resolve_weapon_art(player, art, target_pos_a, aff, exp_reg)
			CampaignState.run_telemetry["arts_used"] = int(CampaignState.run_telemetry.get("arts_used", 0)) + 1
			CampaignState.record_weapon_mastery_use(String(CampaignState.run_equipped_primary_weapon))
			return {"valid": true, "turn_cost": 1, "time_cost": WeaponArtResolver.get_effective_time_cost(player, art), "action": "weapon_art"}

		"recover_stamina":
			var rec_amt := int(StatResolver.resolve_stamina_recovery(player).get("final_value", 24))
			var gained := player.stamina.recover(maxi(6, rec_amt)) if player.stamina != null else 0
			var bleed_msg := InjuryStatusService.reduce_or_stop_bleed(player, 1)
			var rec_time := int(StatResolver.resolve_recover_stamina_timing(player).get("final_value", 90))
			CampaignState.run_telemetry["recover_actions"] = int(CampaignState.run_telemetry.get("recover_actions", 0)) + 1
			log_message.emit("You catch your breath (+%d Stamina%s)." % [gained, (", " + bleed_msg) if bleed_msg != "" else ""])
			return {"valid": true, "turn_cost": 1, "time_cost": rec_time, "action": "recover_stamina"}

		"wait":
			var w_gain := player.stamina.recover(6) if player.stamina != null else 0
			log_message.emit("You hold position (+%d Stamina)." % w_gain)
			return {"valid": true, "turn_cost": 1, "time_cost": 100, "action": "wait"}

		"use_consumable":
			var item_id := StringName(action.get("item_id", &""))
			var qty := int(CampaignState.run_consumables.get(String(item_id), 0))
			if qty <= 0:
				return {"valid": false, "reason": "None remaining."}
			var med := ContentRegistry.get_medical_item(item_id)
			if med == null:
				return {"valid": false, "reason": "Unknown item."}
			var target_cells: Array[Vector2i] = []
			if med.target_mode == &"self":
				var is_armor_repair := false
				var is_medical := false
				for eff in med.effects:
					if eff != null and eff.effect_type == &"repair_armor":
						is_armor_repair = true
					elif eff != null and eff.effect_type in [&"heal_actor", &"treat_injury", &"stabilize_bleed"]:
						is_medical = true
				if is_armor_repair and not is_medical:
					var any_worn := false
					for sl_e in ProtectionResolver.get_player_armor_slots().values():
						if int(sl_e.get("durability", 0)) < int(sl_e.get("max_durability", 1)):
							any_worn = true
							break
					if not any_worn:
						return {"valid": false, "reason": "All equipped armor is at full durability."}
				elif is_medical and player.anatomy_state != null:
					var has_trauma := (not player.bleed_state.is_empty()) or (not player.anatomy_state.injuries.is_empty()) or (not player.anatomy_state.active_conditions.is_empty())
					if not has_trauma:
						for rs in player.anatomy_state.region_states.values():
							if int(rs.get("integrity", 0)) < int(rs.get("max_integrity", 1)):
								has_trauma = true
								break
					if not has_trauma:
						for org in player.anatomy_state.organ_states.values():
							if int(org.get("integrity", 0)) < int(org.get("max_integrity", 1)):
								has_trauma = true
								break
					if not has_trauma:
						return {"valid": false, "reason": "All body systems and regions are healthy."}
				target_cells = [player.grid_pos]
			else:
				var target_pos: Vector2i = action.get("target_pos", player.grid_pos)
				var dist := GridService.manhattan(player.grid_pos, target_pos)
				if dist > med.range:
					return {"valid": false, "reason": "Target out of range (%d/%d)." % [dist, med.range]}
				if not vis_cells.is_empty() and not vis_cells.has(target_pos):
					return {"valid": false, "reason": "Target tile not visible."}
				if not grid.has_line_of_sight(player.grid_pos, target_pos, true):
					return {"valid": false, "reason": "Line of sight blocked."}
				target_cells = [target_pos]

			CampaignState.run_consumables[String(item_id)] = qty - 1
			if item_id == &"field_medkit":
				CampaignState.run_telemetry["medkits_used"] = int(CampaignState.run_telemetry.get("medkits_used", 0)) + 1
			combat.effect_resolver.apply_effects(med.effects, player, target_cells, med.display_name)
			CampaignState.campaign_changed.emit()
			return {"valid": true, "turn_cost": 1, "time_cost": roundi(95.0 * spd_factor), "action": "consumable"}

		"interact":
			var target_ent: WorldEntity = action.get("entity", null)
			var verb: StringName = action.get("verb", &"")
			if target_ent != null and action.has("option_id"):
				target_ent.state.custom_meta["pending_option_id"] = String(action["option_id"])
			var i_res := interaction.resolve_interaction(player, target_ent, verb)
			if int(i_res.get("turn_cost", 0)) > 0 and not i_res.has("time_cost"):
				i_res["time_cost"] = 100
			return i_res

		"capture_stasis":
			if capture_service == null:
				return {"valid": false, "reason": "Capture system unavailable."}
			var target_pos_c: Vector2i = action.get("target_pos", Vector2i(-999, -999))
			var cres := capture_service.apply_stasis_net(player, target_pos_c, vis_cells)
			if bool(cres.get("valid", false)):
				var t_act: Actor = cres.get("target", null)
				log_message.emit("Stasis Net immobilizes %s (Disabled 3 turns)." % (t_act.data.display_name if t_act != null else "target"))
				cres["time_cost"] = 100
			return cres

		"contain_target":
			if capture_service == null:
				return {"valid": false, "reason": "Capture system unavailable."}
			var target_act: Actor = action.get("target_actor", null)
			var con_res := capture_service.contain_disabled_actor(player, target_act)
			if bool(con_res.get("valid", false)):
				log_message.emit("Contained live specimen in Containment Capsule.")
				con_res["time_cost"] = 100
			return con_res

		"drop_cargo":
			if cargo_service == null:
				return {"valid": false, "reason": "No cargo service."}
			var d_res := cargo_service.drop_carried_cargo(player.grid_pos)
			if bool(d_res.get("valid", false)):
				log_message.emit("Dropped carried cargo onto floor.")
			return d_res

		"release_drag":
			if cargo_service == null:
				return {"valid": false, "reason": "No cargo service."}
			cargo_service.release_dragged_remains()
			log_message.emit("Released dragged remains.")
			return {"valid": true, "turn_cost": 0}

	return {"valid": false, "reason": "Unknown action."}


func _sorted_living_enemies() -> Array[Actor]:
	var raw: Array = get_enemies_cb.call() if get_enemies_cb.is_valid() else []
	var out: Array[Actor] = []
	for e in raw:
		if is_instance_valid(e) and e is Actor and not e.is_dead:
			out.append(e)
	out.sort_custom(func(a: Actor, b: Actor) -> bool:
		if a.spawn_order != b.spawn_order:
			return a.spawn_order < b.spawn_order
		return a.entity_id < b.entity_id
	)
	return out


func _tick_all_statuses_and_cooldowns() -> void:
	var all: Array[Actor] = [player]
	for en in _sorted_living_enemies():
		all.append(en)

	for actor in all:
		if not is_instance_valid(actor) or actor.is_dead:
			continue
		actor.tick_cooldowns()
		var to_remove: Array[String] = []
		for sid in actor.status_effects.keys():
			if sid == "bleeding":
				continue # Handled deterministically by InjuryStatusService.process_world_pulse_bleeds
			var st: Dictionary = actor.status_effects[sid]
			if bool(st.get("just_applied", false)):
				st["just_applied"] = false
				continue
			var sdata := ContentRegistry.get_status(StringName(sid))
			if sdata != null and sdata.tick_damage > 0:
				var tick_dmg := sdata.tick_damage * 2 if actor.is_player else sdata.tick_damage
				log_message.emit("%s takes %d %s damage." % [actor.data.display_name, tick_dmg, sdata.display_name])
				combat.apply_damage(actor, tick_dmg, sdata.display_name, "status", "", StringName(sid))
				if actor.is_player and actor.is_dead:
					return
			st["duration"] = int(st.get("duration", 0)) - 1
			if int(st["duration"]) <= 0:
				to_remove.append(sid)
		for sid in to_remove:
			actor.remove_status(sid)
		actor.refresh_badges()
