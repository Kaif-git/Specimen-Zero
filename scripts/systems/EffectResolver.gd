class_name EffectResolver
extends Node

signal log_message(msg: String)

var grid: GridService
var combat: CombatResolver
var hazards: HazardSystem


func setup(p_grid: GridService, p_combat: CombatResolver, p_hazards: HazardSystem) -> void:
	grid = p_grid
	combat = p_combat
	hazards = p_hazards


func apply_effects(effects: Array[EffectData], source: Actor, target_cells: Array[Vector2i], action_label: String) -> bool:
	var any_effect := false
	for eff in effects:
		if eff == null:
			continue
		match eff.effect_type:
			&"damage":
				for cell in target_cells:
					var victim := grid.get_actor_at(cell)
					if victim == null or victim.is_dead or victim == source:
						var prop := grid.get_destructible_entity_at(cell)
						if prop != null:
							combat.damage_prop(prop, eff.amount, action_label)
							any_effect = true
						continue
					var dmg := eff.amount
					if eff.requires_status != &"" and victim.has_status(String(eff.requires_status)):
						dmg += eff.bonus_amount
						if combat.event_bus == null:
							if eff.consume_required_status:
								log_message.emit("%s strikes %s %s for %d %s damage! (%s consumed)" % [
									action_label,
									String(eff.requires_status).capitalize(),
									victim.data.display_name,
									dmg,
									String(eff.damage_type),
									String(eff.requires_status).capitalize()
								])
							else:
								log_message.emit("%s hits %s for %d %s damage." % [action_label, victim.data.display_name, dmg, String(eff.damage_type)])
						if eff.consume_required_status:
							victim.remove_status(String(eff.requires_status))
					elif combat.event_bus == null:
						log_message.emit("%s hits %s for %d %s damage." % [action_label, victim.data.display_name, dmg, String(eff.damage_type)])
					combat.apply_damage(victim, dmg, action_label, source.entity_id if source != null else "", source.data.display_name if source != null else "", eff.damage_type, source.grid_pos if source != null else Vector2i.ZERO)
					any_effect = true

			&"push_actor":
				for cell in target_cells:
					var victim := grid.get_actor_at(cell)
					if victim == null or victim.is_dead or victim == source:
						continue
					var push_res := victim.has_tag(&"push_resistant") or victim.data.is_boss
					if push_res and victim.has_status("chilled") and not victim.data.is_boss:
						# Chilled reduces push resistance by 1 tier for 1 turn (Sec 8.3)
						push_res = false
					if push_res:
						log_message.emit("%s is rooted and resists being pushed." % victim.data.display_name)
						any_effect = true
						continue
					var raw_diff := victim.grid_pos - source.grid_pos
					var push_dir := Vector2i(signi(raw_diff.x), signi(raw_diff.y))
					if absi(push_dir.x) + absi(push_dir.y) != 1:
						continue
					var dest := victim.grid_pos + push_dir
					if grid.is_walkable(dest):
						grid.move_actor(victim, dest)
						var slid := false
						# Slippery Ice: slide at most 1 extra cell if walkable and empty (Sec 8.5)
						if hazards != null and hazards.env != null:
							var cf_dest := hazards.env.get_cell(dest)
							if cf_dest != null and cf_dest.surface_state == &"ice":
								var slide_dest := dest + push_dir
								if grid.is_walkable(slide_dest):
									grid.move_actor(victim, slide_dest)
									slid = true
						var reduced := bool(CampaignState.settings.get("reduced_animation", false))
						victim.sync_visual_position(true, reduced)
						if combat.event_bus != null:
							combat.event_bus.emit_event(PresentationEvent.make(
								&"actor_pushed", source.entity_id if source != null else "", source.data.display_name if source != null else "",
								victim.entity_id, victim.data.display_name,
								source.grid_pos if source != null else Vector2i.ZERO, victim.grid_pos,
								StringName(action_label.to_lower().replace(" ", "_")), action_label, 1, &"push", &"push_ring",
								{"slid_ice": slid}
							))
						elif slid:
							log_message.emit("%s pushes %s onto ice, sliding 1 extra cell!" % [action_label, victim.data.display_name])
						else:
							log_message.emit("%s pushes %s back!" % [action_label, victim.data.display_name])
					else:
						log_message.emit("%s stays pinned (push blocked)." % victim.data.display_name)
					any_effect = true

			&"apply_status":
				for cell in target_cells:
					var victim := grid.get_actor_at(cell)
					if victim == null or victim.is_dead:
						continue
					var dur := combat.compute_status_duration(victim, String(eff.status_id), eff.duration_turns)
					if dur > 0:
						victim.apply_status(String(eff.status_id), dur)
						log_message.emit("%s is %s (%d turns)." % [victim.data.display_name, String(eff.status_id).capitalize(), dur])
					else:
						log_message.emit("%s resists %s!" % [victim.data.display_name, String(eff.status_id).capitalize()])
					any_effect = true

			&"remove_status":
				for cell in target_cells:
					var victim := grid.get_actor_at(cell)
					if victim != null and not victim.is_dead and victim.has_status(String(eff.status_id)):
						victim.remove_status(String(eff.status_id))
						any_effect = true

			&"stabilize_bleed":
				for cell in target_cells:
					var target := grid.get_actor_at(cell)
					if target == null or target.is_dead:
						continue
					var msg := InjuryStatusService.reduce_or_stop_bleed(target, maxi(1, eff.amount))
					target.flash_hit(Color(0.45, 1.35, 0.75))
					target.refresh_badges()
					combat.actor_health_changed.emit(target.entity_id, 1, 1)
					log_message.emit("%s: %s" % [action_label, msg if msg != "" else "Bleeding stabilized."])
					any_effect = true

			&"treat_injury", &"heal_actor":
				for cell in target_cells:
					var target := grid.get_actor_at(cell)
					if target == null or target.is_dead:
						continue
					var amt := maxi(8, eff.amount)
					if target.is_player and action_label == "Field Medkit":
						amt += CampaignState.get_medkit_heal_bonus()
					if target.anatomy_state != null:
						var tr_res := target.anatomy_state.treat_injuries_and_restore(amt, true)
						var regs: Array = tr_res.get("regions", [])
						log_message.emit("%s treats trauma (+%d integrity%s)." % [
							action_label, amt, (": " + ", ".join(regs)) if not regs.is_empty() else ""
						])
					target.flash_hit(Color(0.4, 1.4, 0.7))
					target.refresh_badges()
					combat.actor_health_changed.emit(target.entity_id, 1, 1)
					if combat.event_bus != null:
						combat.event_bus.emit_event(PresentationEvent.make(
							&"actor_healed", source.entity_id if source != null else "", source.data.display_name if source != null else "",
							target.entity_id, target.data.display_name,
							target.grid_pos, target.grid_pos, &"heal", action_label, amt, &"healing"
						))
					any_effect = true

			&"repair_armor":
				var rep := ProtectionResolver.repair_armor_in_field(maxi(12, eff.amount))
				if not rep.is_empty():
					log_message.emit("%s repairs armor: %s." % [action_label, ", ".join(rep)])
					combat.actor_health_changed.emit(source.entity_id if source != null else "player", 1, 1)
					any_effect = true
				else:
					log_message.emit("%s: No damaged armor to patch." % action_label)

			&"create_temporary_field":
				var field_cells: Array[Vector2i] = []
				for center in target_cells:
					for dy in range(-eff.area_radius, eff.area_radius + 1):
						for dx in range(-eff.area_radius, eff.area_radius + 1):
							var p := center + Vector2i(dx, dy)
							if grid.in_bounds(p) and grid.cells.has(p) and bool(grid.cells[p].get("walkable", false)):
								if not field_cells.has(p):
									field_cells.append(p)
				if not field_cells.is_empty():
					hazards.register_temporary_field(eff.field_id, field_cells, eff.duration_turns)
					log_message.emit("%s deploys %s (%d turns)." % [action_label, String(eff.field_id).replace("_", " ").capitalize(), eff.duration_turns])
					any_effect = true

			&"create_liquid_field":
				if hazards != null and hazards.env != null:
					for center in target_cells:
						hazards.env.spawn_liquid(center, eff.field_id, maxi(1, eff.amount), source.entity_id if source != null else "effect")
					hazards.env.sync_visuals()
					any_effect = true

			&"create_gas_field":
				if hazards != null and hazards.env != null:
					for center in target_cells:
						hazards.env.spawn_gas_burst(center, eff.field_id, eff.area_radius, maxi(1, eff.amount), source.entity_id if source != null else "effect")
					hazards.env.sync_visuals()
					any_effect = true

			&"create_fire_field", &"ignite":
				if hazards != null and hazards.env != null:
					for center in target_cells:
						hazards.env.apply_ignition(center, source.entity_id if source != null else "effect")
						if eff.effect_type == &"create_fire_field":
							hazards.env.spawn_fire(center, maxi(1, eff.amount), maxi(1, eff.duration_turns), source.entity_id if source != null else "effect")
					hazards.env.sync_visuals()
					any_effect = true

			&"set_temperature":
				if hazards != null and hazards.env != null:
					for center in target_cells:
						hazards.env.set_temperature(center, eff.amount, maxi(1, eff.duration_turns))
					hazards.env.sync_visuals()
					any_effect = true

	return any_effect
