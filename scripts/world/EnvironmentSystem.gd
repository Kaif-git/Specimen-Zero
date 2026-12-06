class_name EnvironmentSystem
extends Node

signal fields_changed
signal log_message(msg: String)

const MAX_ACTIVE_ELEC_DIST := 6
const MAX_ACTIVE_ELEC_CELLS := 24
const MAX_ELEC_TARGETS := 8

var grid: GridService
var combat: CombatResolver
var field_layer: Node2D
var get_entities_cb: Callable

var cell_fields: Dictionary = {}      # Vector2i -> CellFieldState
var active_cells: Array[Vector2i] = [] # Deterministic sorted (y, x)
var _visual_nodes: Dictionary = {}    # Vector2i -> Node2D container

# Independent debug toggles per simulation family (Sec 0.4)
var enable_liquids: bool = true
var enable_gases: bool = true
var enable_fire_thermal: bool = true
var enable_cold_ice: bool = true
var enable_electricity: bool = true

var overlay_mode: StringName = &"" # &"", &"liquid", &"gas", &"thermal", &"electric"


func setup(p_grid: GridService, p_combat: CombatResolver, p_layer: Node2D, p_get_entities_cb: Callable = Callable()) -> void:
	grid = p_grid
	combat = p_combat
	field_layer = p_layer
	get_entities_cb = p_get_entities_cb
	clear_all()


func clear_all() -> void:
	cell_fields.clear()
	active_cells.clear()
	for v in _visual_nodes.values():
		if is_instance_valid(v):
			v.queue_free()
	_visual_nodes.clear()


func get_cell(pos: Vector2i) -> CellFieldState:
	return cell_fields.get(pos, null)


func get_or_create_cell(pos: Vector2i) -> CellFieldState:
	if cell_fields.has(pos):
		return cell_fields[pos]
	var c := CellFieldState.new()
	cell_fields[pos] = c
	_add_active_cell(pos)
	return c


func _add_active_cell(pos: Vector2i) -> void:
	if not active_cells.has(pos):
		active_cells.append(pos)
		active_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			if a.y != b.y:
				return a.y < b.y
			return a.x < b.x
		)


func _prune_inactive_cells() -> void:
	for i in range(active_cells.size() - 1, -1, -1):
		var p := active_cells[i]
		var cf: CellFieldState = cell_fields.get(p, null)
		if cf == null or cf.is_empty():
			cell_fields.erase(p)
			active_cells.remove_at(i)


func spawn_liquid(pos: Vector2i, lid: StringName, depth: int, src_id: String, dir: Vector2i = Vector2i.ZERO) -> void:
	if not enable_liquids or grid == null or not grid.is_terrain_and_props_walkable(pos):
		if grid != null and grid.cells.has(pos) and bool(grid.cells[pos].get("walkable", false)):
			var blocked := false
			for ent in grid.get_entities_at(pos):
				if ent.data != null and (ent.data.blocks_liquid or (ent.data.entity_type == &"door" and not ent.state.is_open)):
					blocked = true
					break
			if blocked:
				return
		else:
			return
	var ldata := ContentRegistry.get_liquid(lid)
	if ldata == null:
		return
	var cf := get_or_create_cell(pos)
	if cf.liquid_id != &"" and cf.liquid_id != lid:
		# Authored liquid interaction: coolant + water triggers cold/freezing reaction threshold
		if (cf.liquid_id == &"water" and lid == &"coolant") or (cf.liquid_id == &"coolant" and lid == &"water"):
			cf.set_liquid(&"water", cf.liquid_depth, src_id)
			cf.temperature_level = mini(cf.temperature_level, -2)
			return
	cf.set_liquid(lid, maxi(cf.liquid_depth, mini(depth, ldata.max_depth)), src_id, dir)
	if ldata.thermal_target != 0:
		cf.temperature_level = ldata.thermal_target
		cf.thermal_source_turns = maxi(cf.thermal_source_turns, 1)
	if cf.liquid_id == &"water" and cf.fire_intensity > 0:
		cf.fire_intensity = 0
		cf.fire_turns_remaining = 0


func spawn_gas(pos: Vector2i, gid: StringName, density: int, turns: int, src_id: String) -> void:
	if not enable_gases or grid == null or not grid.cells.has(pos) or not bool(grid.cells[pos].get("walkable", false)):
		return
	for ent in grid.get_entities_at(pos):
		if ent.data != null and (ent.data.blocks_gas or (ent.data.entity_type == &"door" and not ent.state.is_open)):
			return
	var gdata := ContentRegistry.get_gas(gid)
	if gdata == null:
		return
	var cf := get_or_create_cell(pos)
	var cur_d := cf.get_gas_density(gid)
	cf.set_gas(gid, maxi(cur_d, mini(density, gdata.max_density)), maxi(turns, gdata.dissipation_turns), src_id)
	sync_sight_cache()


func spawn_gas_burst(origin: Vector2i, gid: StringName, radius: int, density: int, src_id: String) -> void:
	var gdata := ContentRegistry.get_gas(gid)
	if gdata == null:
		return
	var r := mini(radius, gdata.spread_radius)
	var count := 0
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if absi(dx) + absi(dy) > r:
				continue
			var p := origin + Vector2i(dx, dy)
			if not grid.in_bounds(p) or not grid.cells.has(p) or not bool(grid.cells[p].get("walkable", false)):
				continue
			if p != origin and _cell_blocks_gas(p):
				continue
			spawn_gas(p, gid, density, gdata.dissipation_turns, src_id)
			count += 1
			if count >= gdata.max_active_cells:
				return


func spawn_fire(pos: Vector2i, intensity: int, turns: int, src_id: String) -> void:
	if not enable_fire_thermal or grid == null or not grid.cells.has(pos) or not bool(grid.cells[pos].get("walkable", false)):
		return
	var cf := get_or_create_cell(pos)
	if cf.surface_state == &"ice" or (cf.liquid_id == &"water" and cf.liquid_depth >= 1):
		return
	cf.fire_intensity = clampi(maxi(cf.fire_intensity, intensity), 1, 3)
	cf.fire_turns_remaining = maxi(cf.fire_turns_remaining, turns)
	cf.fire_source_id = src_id
	cf.temperature_level = maxi(cf.temperature_level, 2)


func set_temperature(pos: Vector2i, temp: int, source_turns: int = 1) -> void:
	if grid == null or not grid.cells.has(pos):
		return
	var cf := get_or_create_cell(pos)
	cf.temperature_level = clampi(temp, -2, 2)
	cf.thermal_source_turns = maxi(cf.thermal_source_turns, source_turns)


func apply_ignition(pos: Vector2i, src_id: String = "ignition") -> bool:
	if not enable_fire_thermal or grid == null or not grid.cells.has(pos):
		return false
	var triggered := false
	var cf := get_cell(pos)
	if cf != null and cf.get_gas_density(&"volatile_vapour") >= 1:
		_trigger_vapour_flash(pos, src_id)
		return true
	var flammable_here := false
	for ent in grid.get_entities_at(pos):
		if MaterialResolver.get_flammability(ent) >= 0.5:
			flammable_here = true
			break
	if flammable_here or grid.cells[pos].get("material", &"") in [&"wood", &"fungal"]:
		spawn_fire(pos, 2, 3, src_id)
		triggered = true
	return triggered


func _cell_blocks_liquid(p: Vector2i) -> bool:
	if not grid.in_bounds(p) or not grid.cells.has(p) or not bool(grid.cells[p].get("walkable", false)):
		return true
	for ent in grid.get_entities_at(p):
		if ent.data == null:
			continue
		if ent.data.entity_type == &"door" and not ent.state.is_open:
			return true
		if ent.data.blocks_liquid:
			return true
	return false


func _cell_blocks_gas(p: Vector2i) -> bool:
	if not grid.in_bounds(p) or not grid.cells.has(p) or not bool(grid.cells[p].get("walkable", false)):
		return true
	for ent in grid.get_entities_at(p):
		if ent.data == null:
			continue
		if ent.data.entity_type == &"door" and not ent.state.is_open:
			return true
		if ent.data.blocks_gas and not ent.data.gas_permeable:
			return true
	return false


func _cardinal_neighbors_ordered(p: Vector2i) -> Array[Vector2i]:
	return [p + Vector2i(0, -1), p + Vector2i(1, 0), p + Vector2i(0, 1), p + Vector2i(-1, 0)]


func advance_world_turn(actors: Array[Actor]) -> bool:
	if grid == null:
		return false

	# 1. Source emission from active entities/devices
	_pass_source_emission()

	# 2. Immutable snapshot for bounded 1-step propagation
	var snap: Dictionary = {}
	for p in active_cells:
		snap[p] = (cell_fields[p] as CellFieldState).clone_snapshot()

	# 3. Liquid flow (deterministic y,x order, cardinal tie-break)
	if enable_liquids:
		_pass_liquid_flow(snap)

	# 4. Gas propagation (bounded Manhattan radius + cap)
	if enable_gases:
		_pass_gas_propagation(snap)

	# 5. Thermal update (step unpowered toward 0)
	if enable_fire_thermal or enable_cold_ice:
		_pass_thermal_update()

	# 6. Data-driven reaction pass sorted by priority descending
	var reaction_logs := _pass_reactions(actors)

	# 7. Field damage & status pass (once per (source, target, effect) per phase)
	var player_died := _pass_field_effects(actors)

	# 8. Lifetime & decay pass
	_pass_decay_and_prune()

	# 9. Spatial sight cache & grouped logs & visual sync
	sync_sight_cache()
	sync_visuals()
	for msg in reaction_logs:
		log_message.emit(msg)
	fields_changed.emit()
	return player_died


func _pass_source_emission() -> void:
	if not get_entities_cb.is_valid():
		return
	var ents: Array = get_entities_cb.call()
	ents.sort_custom(func(a: WorldEntity, b: WorldEntity) -> bool:
		return a.state.entity_id < b.state.entity_id
	)
	for raw_ent in ents:
		var ent := raw_ent as WorldEntity
		if ent == null or not is_instance_valid(ent) or ent.data == null or ent.state == null:
			continue
		if not ent.state.is_active:
			continue
		if ent.state.source_active_turns == 0:
			continue
		var origin := ent.state.origin_cell
		var sid := ent.state.entity_id

		if enable_liquids and ent.data.emits_liquid_id != &"":
			var target_cell := origin
			if ent.blocks_movement():
				# Emit into first open cardinal neighbor if device itself blocks walking
				for nb in _cardinal_neighbors_ordered(origin):
					if not _cell_blocks_liquid(nb):
						target_cell = nb
						break
			spawn_liquid(target_cell, ent.data.emits_liquid_id, 1, sid, ent.data.flow_direction)

		if enable_gases and ent.data.emits_gas_id != &"":
			var gdata := ContentRegistry.get_gas(ent.data.emits_gas_id)
			if gdata != null:
				spawn_gas(origin, ent.data.emits_gas_id, 2, gdata.dissipation_turns, sid)

		if (enable_cold_ice or enable_fire_thermal) and ent.data.emits_thermal_level != 0:
			var rad := clampi(ent.data.max_radius, 1, 2)
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					var d := absi(dx) + absi(dy)
					if d > rad:
						continue
					var tp := origin + Vector2i(dx, dy)
					if not grid.in_bounds(tp) or not grid.cells.has(tp):
						continue
					var lvl := ent.data.emits_thermal_level
					if d >= 2:
						lvl = signi(lvl) * maxi(1, absi(lvl) - 1)
					set_temperature(tp, lvl, 1)

		if enable_liquids and ent.data.absorbs_liquid:
			# Drain removes 1 depth unit from self & cardinally adjacent liquid cells
			var drain_cells := [origin]
			for nb in _cardinal_neighbors_ordered(origin):
				drain_cells.append(nb)
			for dp in drain_cells:
				var cf := get_cell(dp)
				if cf != null and cf.liquid_depth > 0:
					cf.set_liquid(cf.liquid_id, cf.liquid_depth - 1, cf.liquid_source_id)

		if ent.state.source_active_turns > 0:
			ent.state.source_active_turns -= 1


func _pass_liquid_flow(snap: Dictionary) -> void:
	var source_counts: Dictionary = {}
	var pts := snap.keys()
	pts.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y: return a.y < b.y
		return a.x < b.x
	)
	for p in pts:
		var s: Dictionary = snap[p]
		var lid: StringName = s.get("liquid_id", &"")
		var d: int = int(s.get("liquid_depth", 0))
		if lid == &"" or d <= 1:
			continue
		var ldata := ContentRegistry.get_liquid(lid)
		if ldata == null or ldata.flow_mode == &"static":
			continue
		var src_id := String(s.get("liquid_source_id", ""))
		if int(source_counts.get(src_id, 0)) >= ldata.max_cells:
			continue
		for nb in _cardinal_neighbors_ordered(p):
			if _cell_blocks_liquid(nb):
				continue
			var ncf := get_or_create_cell(nb)
			if ncf.liquid_depth == 0:
				ncf.set_liquid(lid, 1, src_id)
				source_counts[src_id] = int(source_counts.get(src_id, 0)) + 1
				if ldata.thermal_target != 0:
					ncf.temperature_level = ldata.thermal_target
					ncf.thermal_source_turns = maxi(ncf.thermal_source_turns, 1)
				break


func _pass_gas_propagation(snap: Dictionary) -> void:
	var source_cells: Dictionary = {}
	for p in snap.keys():
		var gs: Dictionary = snap[p].get("gases", {})
		for gid in gs.keys():
			var sk := "%s:%s" % [String(gid), String(gs[gid].get("source_id", ""))]
			source_cells[sk] = int(source_cells.get(sk, 0)) + 1

	var pts := snap.keys()
	pts.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y: return a.y < b.y
		return a.x < b.x
	)
	for p in pts:
		var gs: Dictionary = snap[p].get("gases", {})
		for gid in gs.keys():
			var gdata := ContentRegistry.get_gas(gid)
			if gdata == null:
				continue
			var dens := int(gs[gid].get("density", 0))
			if dens < 2:
				continue
			var src_id := String(gs[gid].get("source_id", ""))
			var sk := "%s:%s" % [String(gid), src_id]
			if int(source_cells.get(sk, 0)) >= gdata.max_active_cells:
				continue
			for nb in _cardinal_neighbors_ordered(p):
				if _cell_blocks_gas(nb):
					continue
				var ncf := get_or_create_cell(nb)
				if ncf.get_gas_density(gid) < dens - 1:
					ncf.set_gas(gid, dens - 1, gdata.dissipation_turns, src_id)
					source_cells[sk] = int(source_cells.get(sk, 0)) + 1
					if int(source_cells[sk]) >= gdata.max_active_cells:
						break


func _pass_thermal_update() -> void:
	for p in active_cells:
		var cf: CellFieldState = cell_fields[p]
		if cf.thermal_source_turns > 0:
			cf.thermal_source_turns -= 1
			continue
		if cf.fire_intensity > 0:
			cf.temperature_level = 2
			continue
		if cf.liquid_id == &"coolant" and cf.liquid_depth > 0:
			cf.temperature_level = -2
			continue
		if cf.temperature_level > 0:
			cf.temperature_level -= 1
		elif cf.temperature_level < 0:
			cf.temperature_level += 1


func _pass_reactions(actors: Array[Actor]) -> Array[String]:
	var logs: Array[String] = []
	var logged_ids: Dictionary = {}
	var rules := ContentRegistry.get_all_reactions()
	var fire_new_cells := 0
	var fire_data := ContentRegistry.get_fire(&"standard_fire")
	var fire_cap := fire_data.max_new_cells_per_turn if fire_data != null else 2
	var thawed_cells: Dictionary = {}

	# Clear per-turn reaction debug tags
	for p in active_cells:
		(cell_fields[p] as CellFieldState).last_reactions.clear()

	for rule in rules:
		match rule.condition_type:
			&"water_fire":
				if not enable_liquids or not enable_fire_thermal:
					continue
				for p in active_cells:
					var cf: CellFieldState = cell_fields[p]
					if cf.liquid_id == &"water" and cf.liquid_depth >= 1 and cf.fire_intensity > 0:
						cf.fire_intensity = 0
						cf.fire_turns_remaining = 0
						cf.last_reactions.append(String(rule.id))
						_log_once(logs, logged_ids, String(rule.id), rule.log_message)

			&"coolant_fire":
				if not enable_liquids or not enable_fire_thermal:
					continue
				for p in active_cells:
					var cf: CellFieldState = cell_fields[p]
					if cf.liquid_id == &"coolant" and cf.fire_intensity > 0:
						if cf.liquid_depth >= 2:
							cf.fire_intensity = 0
							cf.fire_turns_remaining = 0
						else:
							cf.fire_intensity = maxi(0, cf.fire_intensity - 1)
						cf.last_reactions.append(String(rule.id))
						_log_once(logs, logged_ids, String(rule.id), rule.log_message)

			&"freeze_water":
				if not enable_cold_ice or not enable_liquids:
					continue
				for p in active_cells:
					var cf: CellFieldState = cell_fields[p]
					if cf.liquid_id == &"water" and cf.liquid_depth >= 1 and cf.temperature_level <= -1:
						cf.set_liquid(&"", 0, "")
						cf.fire_intensity = 0
						cf.fire_turns_remaining = 0
						cf.surface_state = &"ice"
						cf.surface_turns_remaining = maxi(3, rule.outcome_value)
						cf.last_reactions.append(String(rule.id))
						_log_once(logs, logged_ids, String(rule.id), rule.log_message)

			&"thaw_ice":
				if not enable_cold_ice or not enable_liquids:
					continue
				for p in active_cells:
					var cf: CellFieldState = cell_fields[p]
					if cf.surface_state == &"ice" and cf.temperature_level >= 2:
						cf.surface_state = &""
						cf.surface_turns_remaining = 0
						cf.set_liquid(&"water", 1, "thaw")
						cf.temperature_level = 1
						cf.thermal_source_turns = 0
						thawed_cells[p] = true
						cf.last_reactions.append(String(rule.id))
						_log_once(logs, logged_ids, String(rule.id), rule.log_message)

			&"heat_water":
				if not enable_fire_thermal or not enable_liquids:
					continue
				for p in active_cells:
					if thawed_cells.has(p):
						continue
					var cf: CellFieldState = cell_fields[p]
					if cf.liquid_id == &"water" and cf.liquid_depth >= 1 and cf.temperature_level >= 2:
						cf.set_liquid(&"water", cf.liquid_depth - 1, cf.liquid_source_id)
						if enable_gases:
							cf.set_gas(&"smoke", 1, 1, "steam")
						cf.last_reactions.append(String(rule.id))
						_log_once(logs, logged_ids, String(rule.id), rule.log_message)

			&"flash_vapour":
				if not enable_gases or not enable_fire_thermal:
					continue
				var flashed_sources: Dictionary = {}
				for p in active_cells.duplicate():
					var cf: CellFieldState = cell_fields.get(p, null)
					if cf == null or cf.get_gas_density(&"volatile_vapour") < 1:
						continue
					var has_igniter := cf.fire_intensity > 0 or cf.electric_charge_turns > 0 or cf.temperature_level >= 2
					if not has_igniter:
						continue
					var src := String(cf.gases[&"volatile_vapour"].get("source_id", "vapour"))
					if flashed_sources.has(src):
						continue
					flashed_sources[src] = true
					_trigger_vapour_flash(p, String(rule.id), actors)
					_log_once(logs, logged_ids, String(rule.id), rule.log_message)

			&"hot_ignite":
				if not enable_fire_thermal:
					continue
				for p in active_cells:
					var cf: CellFieldState = cell_fields[p]
					if cf.temperature_level >= 2 and cf.fire_intensity == 0 and cf.liquid_depth == 0 and cf.surface_state != &"ice":
						for ent in grid.get_entities_at(p):
							if MaterialResolver.get_flammability(ent) >= 0.5:
								spawn_fire(p, 1, 3, "hot_ignite")
								cf.last_reactions.append(String(rule.id))
								_log_once(logs, logged_ids, String(rule.id), rule.log_message)
								break

			&"spread_fire":
				if not enable_fire_thermal:
					continue
				var ignited_now: Array[Vector2i] = []
				for p in active_cells:
					if fire_new_cells >= fire_cap:
						break
					var cf: CellFieldState = cell_fields[p]
					if cf.fire_intensity <= 0:
						continue
					for nb in _cardinal_neighbors_ordered(p):
						if fire_new_cells >= fire_cap:
							break
						if not grid.in_bounds(nb) or not grid.cells.has(nb) or not bool(grid.cells[nb].get("walkable", false)):
							continue
						var ncf := get_cell(nb)
						if ncf != null and (ncf.fire_intensity > 0 or ncf.liquid_depth > 0 or ncf.surface_state == &"ice"):
							continue
						var has_flam := false
						var blocked := false
						for ent in grid.get_entities_at(nb):
							if ent.data.entity_type == &"door" and not ent.state.is_open:
								blocked = true
								break
							if MaterialResolver.get_flammability(ent) >= 0.5:
								has_flam = true
						if not blocked and has_flam:
							ignited_now.append(nb)
							fire_new_cells += 1
				for ip in ignited_now:
					spawn_fire(ip, 1, 3, "fire_spread")
					(cell_fields[ip] as CellFieldState).last_reactions.append(String(rule.id))
					_log_once(logs, logged_ids, String(rule.id), rule.log_message)

			&"conduct_electric":
				if enable_electricity:
					var net_info := _run_bounded_electric_network_detailed()
					var pulsed := int(net_info.get("marked", 0))
					var wet_or_ent := int(net_info.get("extended", 0))
					if pulsed > 0 and wet_or_ent > 0:
						_log_once(logs, logged_ids, String(rule.id), "Live current surges from the floor cable across %d wet/conductive tile(s)." % wet_or_ent)

	# Fire emits bounded smoke (density 1) once per turn
	if enable_fire_thermal and enable_gases:
		for p in active_cells:
			var cf: CellFieldState = cell_fields[p]
			if cf.fire_intensity > 0:
				var g_out := fire_data.emits_gas_id if fire_data != null else &"smoke"
				var g_dens := fire_data.emits_gas_density if fire_data != null else 1
				cf.set_gas(g_out, maxi(cf.get_gas_density(g_out), g_dens), 2, "fire_smoke")

	return logs


func _log_once(logs: Array[String], seen: Dictionary, key: String, msg: String) -> void:
	if msg == "" or seen.has(key):
		return
	seen[key] = true
	logs.append(msg)


func _trigger_vapour_flash(origin: Vector2i, src_id: String, actors: Array[Actor] = []) -> void:
	var cf0 := get_cell(origin)
	if cf0 == null or not cf0.gases.has(&"volatile_vapour"):
		return
	var target_src := String(cf0.gases[&"volatile_vapour"].get("source_id", ""))
	var group: Array[Vector2i] = []
	var queue: Array[Vector2i] = [origin]
	var visited: Dictionary = {origin: true}
	var head := 0
	while head < queue.size() and group.size() < 9:
		var cur := queue[head]
		head += 1
		var ccf := get_cell(cur)
		if ccf == null or not ccf.gases.has(&"volatile_vapour"):
			continue
		if target_src != "" and String(ccf.gases[&"volatile_vapour"].get("source_id", "")) != target_src:
			continue
		group.append(cur)
		for nb in _cardinal_neighbors_ordered(cur):
			if not visited.has(nb):
				visited[nb] = true
				queue.append(nb)

	var vdata := ContentRegistry.get_gas(&"volatile_vapour")
	var dmg := vdata.ignition_damage if vdata != null else 5
	var hit_actors: Dictionary = {}
	var hit_props: Dictionary = {}
	for gp in group:
		var gcf := cell_fields[gp] as CellFieldState
		gcf.gases.erase(&"volatile_vapour")
		gcf.set_gas(&"smoke", 1, 2, "flash")
		gcf.temperature_level = 2
		gcf.last_reactions.append("reaction_fire_ignites_volatile_vapour")
		var occ := grid.get_actor_at(gp)
		if occ != null and not occ.is_dead and not hit_actors.has(occ.entity_id):
			hit_actors[occ.entity_id] = true
			if combat != null:
				combat.apply_damage(occ, dmg, "Volatile Vapour Flash", src_id)
		for ent in grid.get_entities_at(gp):
			if not hit_props.has(ent.state.entity_id) and ent.data.destructible and MaterialResolver.get_flammability(ent) >= 0.4:
				hit_props[ent.state.entity_id] = true
				if combat != null:
					combat.damage_prop(ent, dmg, "Volatile Vapour Flash")


func get_connected_conductive_network(origin_cells: Array[Vector2i], max_dist: int = MAX_ACTIVE_ELEC_DIST, max_cells: int = MAX_ACTIVE_ELEC_CELLS) -> Array[Vector2i]:
	var network: Array[Vector2i] = []
	var dist_map: Dictionary = {}
	var queue: Array[Vector2i] = []
	for op in origin_cells:
		if not dist_map.has(op):
			dist_map[op] = 0
			queue.append(op)
	var head := 0
	while head < queue.size() and network.size() < max_cells:
		var cur := queue[head]
		head += 1
		var d := int(dist_map[cur])
		network.append(cur)
		if d >= max_dist:
			continue
		for nb in _cardinal_neighbors_ordered(cur):
			if dist_map.has(nb) or not grid.in_bounds(nb) or not grid.cells.has(nb):
				continue
			if _is_cell_conductive(nb):
				dist_map[nb] = d + 1
				queue.append(nb)
	return network


func _is_cell_conductive(p: Vector2i) -> bool:
	if grid.get_hazard(p) == &"electrical_floor":
		return true
	var cf := get_cell(p)
	if cf != null:
		if cf.surface_state == &"ice":
			return false
		if cf.liquid_id != &"":
			var ldata := ContentRegistry.get_liquid(cf.liquid_id)
			if ldata != null and ldata.conductivity >= 0.5:
				return true
	for ent in grid.get_entities_at(p):
		if MaterialResolver.get_conductivity(ent) >= 0.5:
			return true
	var actor := grid.get_actor_at(p)
	if actor != null and MaterialResolver.is_actor_conductive(actor):
		return true
	return false


func _run_bounded_electric_network() -> int:
	return int(_run_bounded_electric_network_detailed().get("marked", 0))


func _run_bounded_electric_network_detailed() -> Dictionary:
	var seeds: Array[Vector2i] = []
	for p in grid.cells.keys():
		if grid.get_hazard(p) == &"electrical_floor":
			seeds.append(p)
	for p in active_cells:
		var cf := get_cell(p)
		if cf != null and cf.electric_charge_turns > 0 and not seeds.has(p):
			seeds.append(p)
	if seeds.is_empty():
		return {"marked": 0, "extended": 0}
	seeds.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y: return a.y < b.y
		return a.x < b.x
	)
	var net := get_connected_conductive_network(seeds)
	var marked := 0
	var extended := 0
	var surged_ents: Dictionary = {}
	for np in net:
		var cf := get_or_create_cell(np)
		cf.electric_charge_turns = maxi(cf.electric_charge_turns, 1)
		cf.electric_source_id = "electric_network"
		marked += 1
		if grid.get_hazard(np) != &"electrical_floor":
			extended += 1
		for ent in grid.get_entities_at(np):
			if MaterialResolver.get_conductivity(ent) >= 0.5 and not surged_ents.has(ent.state.entity_id):
				surged_ents[ent.state.entity_id] = true
				ent.state.status_effects["conductive_surge"] = {"duration": 1}
				for cell in ent.get_occupied_cells():
					for nb in _cardinal_neighbors_ordered(cell):
						if grid.in_bounds(nb) and grid.get_actor_at(nb) != null:
							var ncf := get_or_create_cell(nb)
							ncf.electric_charge_turns = maxi(ncf.electric_charge_turns, 1)
							ncf.electric_source_id = "electric_network"
	return {"marked": marked, "extended": extended}


func _pass_field_effects(actors: Array[Actor]) -> bool:
	var applied_guards: Dictionary = {} # "%s|%s|%s" -> true
	for actor in actors:
		if not is_instance_valid(actor) or actor.is_dead:
			continue
		var p := actor.grid_pos
		var cf := get_cell(p)
		var tags := actor.get_all_tags()

		# Liquid -> Wet
		if enable_liquids and cf != null and cf.liquid_id != &"":
			var ldata := ContentRegistry.get_liquid(cf.liquid_id)
			if ldata != null and ldata.wets_actors and not tags.has(&"waterproof"):
				var gk := "liquid|%s|wet" % actor.entity_id
				if not applied_guards.has(gk):
					applied_guards[gk] = true
					actor.apply_status("wet", 2)

		# Severe cold (-2) -> Chilled
		if enable_cold_ice and cf != null and cf.temperature_level <= -2:
			if tags.has(&"cold_sensitive") and not tags.has(&"cold_resistant"):
				var gk := "cold|%s|chilled" % actor.entity_id
				if not applied_guards.has(gk):
					applied_guards[gk] = true
					actor.apply_status("chilled", 1)

		# Gases & Spores -> symmetric channel mitigation + status
		if enable_gases and cf != null:
			for gid in cf.gases.keys():
				var gdata := ContentRegistry.get_gas(gid)
				if gdata == null or gdata.applies_status_id == &"":
					continue
				if int(cf.gases[gid].get("density", 0)) < gdata.status_density_threshold:
					continue
				var gas_mit := EnvironmentExposureService.get_channel_mitigation(actor, &"spores" if String(gid).contains("spore") else &"ventilation")
				if bool(gas_mit.get("immune", false)):
					continue
				var matches_tag := gdata.affected_actor_tags.is_empty()
				for req_t in gdata.affected_actor_tags:
					if tags.has(req_t):
						matches_tag = true
						break
				if matches_tag:
					var gk := "gas_%s|%s|%s" % [String(gid), actor.entity_id, String(gdata.applies_status_id)]
					if not applied_guards.has(gk):
						applied_guards[gk] = true
						var base_d := gdata.status_duration
						if float(gas_mit.get("reduction", 0.0)) >= 0.45:
							base_d = maxi(0, base_d - 2)
						var dur := combat.compute_status_duration(actor, String(gdata.applies_status_id), base_d)
						if dur > 0:
							actor.apply_status(String(gdata.applies_status_id), dur)

		# Surface contamination / coolant pool -> contact exposure (blocked by boots/suit, NOT by respirator!)
		if enable_liquids and cf != null and cf.liquid_id != &"" and cf.liquid_id != &"water":
			var gk_cont := "contam|%s|%s" % [String(cf.liquid_id), actor.entity_id]
			if not applied_guards.has(gk_cont):
				applied_guards[gk_cont] = true
				EnvironmentExposureService.resolve_actor_exposure(actor, &"contamination", 4, combat, "Contaminated Surface (%s)" % String(cf.liquid_id).capitalize(), p)

		# Fire damage once per actor per phase
		if enable_fire_thermal and cf != null and cf.fire_intensity > 0:
			var gk := "fire|%s|burn" % actor.entity_id
			if not applied_guards.has(gk) and not tags.has(&"fire_resistant"):
				applied_guards[gk] = true
				var fdata := ContentRegistry.get_fire(&"standard_fire")
				var dmg_table := fdata.base_damage_by_intensity if fdata != null else [0, 2, 3, 4]
				var base_dmg := int(dmg_table[clampi(cf.fire_intensity, 0, dmg_table.size() - 1)])
				if actor.max_hp >= 40 and base_dmg > 0:
					base_dmg *= 4
				if tags.has(&"heat_resistant"):
					base_dmg = maxi(1, base_dmg - 2)
				if actor.is_player and base_dmg > 0:
					var mit_f := float(ProtectionResolver.get_hazard_mitigation(&"thermal").get("reduction_ratio", 0.0))
					if mit_f > 0.0:
						base_dmg = maxi(1, roundi(float(base_dmg) * (1.0 - mit_f)))
				if base_dmg > 0:
					if combat.event_bus == null:
						log_message.emit("Fire burns %s for %d thermal damage!" % [actor.data.display_name, base_dmg])
					combat.apply_damage(actor, base_dmg, "Fire", "environment", "Fire", &"thermal", p)
					if actor.is_player and actor.is_dead:
						return true

		# Electricity pulse once per actor per phase (shared EnvironmentExposureService mitigation)
		if enable_electricity and cf != null and cf.electric_charge_turns > 0:
			var gk := "elec|%s|shock" % actor.entity_id
			var elec_mit := EnvironmentExposureService.get_channel_mitigation(actor, &"electrical")
			if not applied_guards.has(gk) and not tags.has(&"insulating") and not bool(elec_mit.get("immune", false)):
				applied_guards[gk] = true
				var dmg := 3
				if tags.has(&"conductive") or tags.has(&"wet"):
					dmg += 1
				elif tags.has(&"organic") and not tags.has(&"mechanical"):
					dmg -= 1
				if actor.max_hp >= 40:
					dmg *= 4
				var mit_red := float(elec_mit.get("reduction", 0.0))
				if mit_red != 0.0:
					dmg = maxi(1, roundi(float(dmg) * (1.0 - mit_red)))
				if actor.is_player:
					dmg = maxi(1, dmg + CampaignState.get_electrical_damage_taken_mod())
				else:
					dmg = maxi(1, dmg)
				if combat.event_bus == null:
					log_message.emit("Electrical current shocks %s for %d damage!" % [actor.data.display_name, dmg])
				combat.apply_damage(actor, dmg, "Electrified Surface", "environment", "Electrified Surface", &"electrical", p)
				if not actor.is_dead:
					var cdur := combat.compute_status_duration(actor, "charged", 2)
					if cdur > 0:
						actor.apply_status("charged", cdur)
				if actor.is_player and actor.is_dead:
					return true

	# Fire damages destructible flammable props
	if enable_fire_thermal:
		var hit_props: Dictionary = {}
		for p in active_cells:
			var cf: CellFieldState = cell_fields[p]
			if cf.fire_intensity <= 0:
				continue
			for ent in grid.get_entities_at(p):
				if hit_props.has(ent.state.entity_id):
					continue
				if ent.data.destructible and MaterialResolver.get_flammability(ent) >= 0.4:
					hit_props[ent.state.entity_id] = true
					var r := combat.damage_prop(ent, 2, "Fire")
					if bool(r.get("destroyed", false)):
						cf.surface_state = &"charred"
						cf.surface_turns_remaining = 8

	return false


func _pass_decay_and_prune() -> void:
	for p in active_cells:
		var cf: CellFieldState = cell_fields[p]
		if cf.fire_turns_remaining > 0:
			cf.fire_turns_remaining -= 1
			if cf.fire_turns_remaining <= 0:
				cf.fire_intensity = 0
				cf.fire_source_id = ""
			elif cf.fire_intensity == 3:
				cf.fire_intensity = 2
		for gid in cf.gases.keys().duplicate():
			var g_entry: Dictionary = cf.gases[gid]
			g_entry["turns"] = int(g_entry.get("turns", 0)) - 1
			if int(g_entry["turns"]) <= 0:
				var cur_d := int(g_entry.get("density", 1))
				if cur_d > 1:
					g_entry["density"] = cur_d - 1
					g_entry["turns"] = 1
				else:
					cf.gases.erase(gid)
		if cf.surface_turns_remaining > 0:
			cf.surface_turns_remaining -= 1
			if cf.surface_turns_remaining <= 0:
				cf.surface_state = &""
		if cf.electric_charge_turns > 0:
			cf.electric_charge_turns -= 1
	_prune_inactive_cells()


func sync_sight_cache() -> void:
	if grid == null:
		return
	for p in grid.temp_fields_by_cell.keys().duplicate():
		var cf := get_cell(p)
		if cf == null or cf.get_gas_density(&"smoke") < 2:
			grid.clear_temp_field(p, &"smoke_cloud")
	for p in active_cells:
		var cf := get_cell(p)
		if cf == null:
			continue
		var sdens := cf.get_gas_density(&"smoke")
		if sdens >= 2:
			grid.set_temp_field_blocks_sight(p, &"smoke_cloud", true)
		else:
			grid.clear_temp_field(p, &"smoke_cloud")


func get_ai_hazard_cost(pos: Vector2i, actor_tags: Array[StringName]) -> int:
	var cf := get_cell(pos)
	var cost := 0
	if grid != null and grid.get_hazard(pos) == &"electrical_floor" and not actor_tags.has(&"insulating"):
		cost += 6
	if cf == null:
		return cost
	if cf.fire_intensity > 0 and not actor_tags.has(&"fire_resistant"):
		cost += 8
	if cf.electric_charge_turns > 0 and not actor_tags.has(&"insulating"):
		cost += 6
	if cf.liquid_id == &"water" and cf.liquid_depth >= 1 and cf.electric_charge_turns > 0 and not actor_tags.has(&"insulating"):
		cost += 6
	if cf.get_gas_density(&"spore_cloud") >= 2 and actor_tags.has(&"spore_susceptible"):
		cost += 4
	return cost


func sync_visuals() -> void:
	if not is_instance_valid(field_layer):
		return
	for p in _visual_nodes.keys().duplicate():
		if not cell_fields.has(p) or (cell_fields[p] as CellFieldState).is_empty():
			if is_instance_valid(_visual_nodes[p]):
				_visual_nodes[p].queue_free()
			_visual_nodes.erase(p)

	for p in active_cells:
		var cf: CellFieldState = cell_fields[p]
		if not _visual_nodes.has(p):
			var holder := Node2D.new()
			holder.position = Vector2(p * GridService.TILE_SIZE)
			holder.z_index = 4
			field_layer.add_child(holder)
			_visual_nodes[p] = holder
		var holder: Node2D = _visual_nodes[p]
		for c in holder.get_children():
			c.queue_free()

		# Liquid tint + boundary ripple
		if cf.liquid_depth > 0:
			var ldata := ContentRegistry.get_liquid(cf.liquid_id)
			var col := ldata.color_tint if ldata != null else Color(0.25, 0.58, 0.92, 0.45)
			col.a = clampf(0.24 + 0.12 * float(cf.liquid_depth), 0.22, 0.62)
			if overlay_mode != &"" and overlay_mode != &"liquid":
				col.a *= 0.35
			var r := ColorRect.new()
			r.size = Vector2(16, 16)
			r.color = col
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(r)
			var rim := ReferenceRect.new()
			rim.border_color = Color(col.r + 0.2, col.g + 0.25, minf(1.0, col.b + 0.2), 0.72)
			rim.border_width = 1.0
			rim.editor_only = false
			rim.size = Vector2(16, 16)
			rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(rim)

		# Surface state (Ice / Charred)
		if cf.surface_state == &"ice":
			var r := ColorRect.new()
			r.size = Vector2(16, 16)
			r.color = Color(0.65, 0.92, 1.0, 0.48)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(r)
			var frost := ReferenceRect.new()
			frost.border_color = Color(0.88, 0.98, 1.0, 0.85)
			frost.border_width = 1.0
			frost.editor_only = false
			frost.size = Vector2(14, 14)
			frost.position = Vector2(1, 1)
			frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(frost)
		elif cf.surface_state == &"charred":
			var r := ColorRect.new()
			r.size = Vector2(14, 14)
			r.position = Vector2(1, 1)
			r.color = Color(0.12, 0.10, 0.10, 0.55)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(r)

		# Fire (distinct multi-pixel flame cues without hiding occupancy)
		if cf.fire_intensity > 0:
			var r := ColorRect.new()
			r.size = Vector2(12, 10)
			r.position = Vector2(2, 4)
			r.color = Color(0.96, 0.36, 0.10, 0.70)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(r)
			var core := ColorRect.new()
			core.size = Vector2(6, 6)
			core.position = Vector2(5, 6)
			core.color = Color(1.0, 0.82, 0.26, 0.85)
			core.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(core)

		# Gas overlay (translucent enough to keep actors readable)
		for gid in cf.gases.keys():
			var gdata := ContentRegistry.get_gas(gid)
			var dens := int(cf.gases[gid].get("density", 1))
			if gid == &"smoke" and dens >= 2:
				var sp := Sprite2D.new()
				sp.texture = PixelSprites.get_sprite("smoke_cloud")
				sp.centered = false
				sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				sp.modulate.a = 0.55 if dens == 2 else 0.78
				holder.add_child(sp)
			else:
				var gcol := gdata.color_tint if gdata != null else Color(0.7, 0.7, 0.7, 0.38)
				gcol.a = clampf(0.16 + 0.14 * float(dens), 0.16, 0.52)
				var r := ColorRect.new()
				r.size = Vector2(16, 16)
				r.color = gcol
				r.mouse_filter = Control.MOUSE_FILTER_IGNORE
				holder.add_child(r)
				# Spore/vapour stipple flecks
				for dot_pos in [Vector2(3, 3), Vector2(10, 5), Vector2(5, 11), Vector2(12, 12)]:
					var dot := ColorRect.new()
					dot.size = Vector2(2, 2)
					dot.position = dot_pos
					dot.color = Color(gcol.r, gcol.g, gcol.b, minf(0.92, gcol.a + 0.35))
					dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
					holder.add_child(dot)

		# Electric network pulse arc indicator
		if cf.electric_charge_turns > 0:
			var arc := Line2D.new()
			arc.points = PackedVector2Array([Vector2(1, 8), Vector2(5, 4), Vector2(10, 12), Vector2(15, 8)])
			arc.width = 1.5
			arc.default_color = Color(0.42, 0.96, 1.0, 0.92)
			holder.add_child(arc)


func to_save_dict() -> Dictionary:
	var out := {}
	for p in active_cells:
		var cf: CellFieldState = cell_fields[p]
		out["%d,%d" % [p.x, p.y]] = cf.to_dict()
	return out


func from_save_dict(d: Dictionary) -> void:
	clear_all()
	for k in d.keys():
		var parts := String(k).split(",")
		if parts.size() == 2:
			var p := Vector2i(int(parts[0]), int(parts[1]))
			var cf := CellFieldState.from_dict(d[k])
			if not cf.is_empty():
				cell_fields[p] = cf
				_add_active_cell(p)
	sync_sight_cache()
	sync_visuals()
