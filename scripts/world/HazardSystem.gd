class_name HazardSystem
extends Node

signal hazard_disabled(cells: Array[Vector2i])
signal fields_changed
signal log_message(msg: String)

var grid: GridService
var combat: CombatResolver
var hazard_layer: Node2D
var env: EnvironmentSystem
var _hazard_sprites: Dictionary = {}       # Vector2i -> Sprite2D (permanent hazards)
var _temp_fields: Array[Dictionary] = []   # {"field_id": StringName, "cells": Array[Vector2i], "duration": int, "just_applied": bool, "sprites": Array[Sprite2D]}


func setup(p_grid: GridService, p_combat: CombatResolver, p_hazard_layer: Node2D, p_get_entities_cb: Callable = Callable()) -> void:
	grid = p_grid
	combat = p_combat
	hazard_layer = p_hazard_layer
	if env == null:
		env = EnvironmentSystem.new()
		add_child(env)
		env.log_message.connect(func(m: String) -> void: log_message.emit(m))
		env.fields_changed.connect(func() -> void: fields_changed.emit())
	env.setup(grid, combat, hazard_layer, p_get_entities_cb)
	clear_visuals()


func clear_visuals() -> void:
	_hazard_sprites.clear()
	_temp_fields.clear()
	if env != null:
		env.clear_all()
	if is_instance_valid(hazard_layer):
		for c in hazard_layer.get_children():
			c.queue_free()


func register_electrical_cells(cells: Array[Vector2i]) -> void:
	register_hazard_cells(&"electrical_floor", cells)


func register_hazard_cells(hazard_id: StringName, cells: Array[Vector2i]) -> void:
	var hdata := ContentRegistry.get_hazard(hazard_id)
	var sid := hdata.sprite_id if hdata != null and hdata.sprite_id != "" else "hazard_electric"
	for pos in cells:
		grid.set_hazard(pos, hazard_id)
		if not _hazard_sprites.has(pos) and is_instance_valid(hazard_layer):
			var spr := Sprite2D.new()
			spr.texture = PixelSprites.get_sprite(sid)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.centered = false
			spr.position = Vector2(pos * GridService.TILE_SIZE)
			hazard_layer.add_child(spr)
			_hazard_sprites[pos] = spr


func disable_cells(cells: Array[Vector2i]) -> void:
	for pos in cells:
		grid.clear_hazard(pos)
		if _hazard_sprites.has(pos):
			var spr: Node = _hazard_sprites[pos]
			if is_instance_valid(spr):
				spr.queue_free()
			_hazard_sprites.erase(pos)
	hazard_disabled.emit(cells)


func register_temporary_field(field_id: StringName, cells: Array[Vector2i], duration: int) -> void:
	if env != null and (field_id == &"smoke_cloud" or field_id == &"smoke"):
		for pos in cells:
			env.spawn_gas(pos, &"smoke", 2, duration, "canister")
		env.sync_visuals()
		fields_changed.emit()
		return
	var hdata := ContentRegistry.get_hazard(field_id)
	var blocks_sight := hdata.blocks_sight if hdata != null else false
	var sid := hdata.sprite_id if hdata != null and hdata.sprite_id != "" else String(field_id)
	var sprites: Array[Sprite2D] = []
	for pos in cells:
		if blocks_sight:
			grid.set_temp_field_blocks_sight(pos, field_id, true)
		if is_instance_valid(hazard_layer):
			var spr := Sprite2D.new()
			spr.texture = PixelSprites.get_sprite(sid)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.centered = false
			spr.z_index = 6
			spr.position = Vector2(pos * GridService.TILE_SIZE)
			hazard_layer.add_child(spr)
			sprites.append(spr)
	_temp_fields.append({
		"field_id": field_id,
		"cells": cells.duplicate(),
		"duration": duration,
		"just_applied": true,
		"sprites": sprites,
	})
	fields_changed.emit()


func tick_temporary_fields() -> void:
	var changed := false
	for i in range(_temp_fields.size() - 1, -1, -1):
		var f: Dictionary = _temp_fields[i]
		if bool(f.get("just_applied", false)):
			f["just_applied"] = false
			continue
		f["duration"] = int(f.get("duration", 0)) - 1
		if int(f["duration"]) <= 0:
			var fid: StringName = f["field_id"]
			for pos in f["cells"]:
				grid.clear_temp_field(pos, fid)
			for spr in f["sprites"]:
				if is_instance_valid(spr):
					spr.queue_free()
			_temp_fields.remove_at(i)
			changed = true
	if changed:
		fields_changed.emit()


func resolve_environment_phase(actors: Array[Actor]) -> bool:
	# Generic v0.4 environment simulation (sources, liquids, gases, fire/thermal, cold/ice, electric BFS)
	var player_died_env := false
	if env != null:
		player_died_env = env.advance_world_turn(actors)
		if player_died_env:
			return true

	# Permanent floor hazards vs actor tags (non-electric or backup check if enable_electricity is false)
	for actor in actors:
		if not is_instance_valid(actor) or actor.is_dead:
			continue
		var hid := grid.get_hazard(actor.grid_pos)
		if hid == &"":
			continue
		if hid == &"electrical_floor" and env != null and env.enable_electricity:
			# Already resolved with network deduplication inside EnvironmentSystem
			continue
		var hdata := ContentRegistry.get_hazard(hid)
		if hdata == null or hdata.damage <= 0:
			continue
		if not _is_affected_by_hazard(actor.get_all_tags(), hdata):
			continue
		var dmg := compute_hazard_damage(actor.get_all_tags(), hdata)
		if actor.max_hp >= 40:
			dmg *= 4
		if actor.is_player:
			if hdata.damage_type == &"electrical":
				dmg = maxi(1, dmg + CampaignState.get_electrical_damage_taken_mod())
			var mit := float(ProtectionResolver.get_hazard_mitigation(hdata.damage_type).get("reduction_ratio", 0.0))
			if mit > 0.0:
				dmg = maxi(1, roundi(float(dmg) * (1.0 - mit)))
		if dmg > 0:
			log_message.emit("%s hits %s for %d %s damage!" % [hdata.display_name, actor.data.display_name, dmg, String(hdata.damage_type)])
			combat.apply_damage(actor, dmg, hdata.display_name, "environment", hdata.display_name, hdata.damage_type)
			if actor.is_player and actor.is_dead:
				return true

	# Damage destructible conductive props resting on active electrical cells
	var checked_entities: Dictionary = {}
	for pos in _hazard_sprites.keys():
		var hid := grid.get_hazard(pos)
		var hdata := ContentRegistry.get_hazard(hid)
		if hdata == null or hdata.damage <= 0:
			continue
		for ent in grid.get_entities_at(pos):
			if checked_entities.has(ent.state.entity_id):
				continue
			checked_entities[ent.state.entity_id] = true
			if ent.has_tag(&"conductive") and is_instance_valid(ent) and ent.data.destructible and ent.state.current_hp > 0:
				combat.damage_prop(ent, 1, "%s surge" % hdata.display_name)
	return false


func get_ai_hazard_cost(pos: Vector2i, actor_tags: Array[StringName]) -> int:
	if env != null:
		return env.get_ai_hazard_cost(pos, actor_tags)
	return 6 if grid != null and grid.get_hazard(pos) != &"" else 0


func _is_affected_by_hazard(tags: Array[StringName], hdata: HazardData) -> bool:
	for ex in hdata.excluded_tags:
		if tags.has(ex):
			return false
	if hdata.affected_tags.is_empty():
		return true
	for req in hdata.affected_tags:
		if tags.has(req):
			return true
	return false


func compute_hazard_damage(tags: Array[StringName], hdata: HazardData) -> int:
	var dmg := hdata.damage
	for tag_key in hdata.bonus_damage_if_tagged.keys():
		if tags.has(StringName(tag_key)):
			dmg += int(hdata.bonus_damage_if_tagged[tag_key])
	if hdata.organic_only_reduction > 0:
		if tags.has(&"organic") and not tags.has(&"mechanical") and not tags.has(&"conductive"):
			dmg -= hdata.organic_only_reduction
	return maxi(1, dmg)
