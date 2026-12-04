class_name WorldEntity
extends Node2D

const TILE_SIZE := 16

var data: WorldEntityData
var state: WorldEntityState
var sprite: Sprite2D
var highlight_rect: ReferenceRect


func setup(p_data: WorldEntityData, p_state: WorldEntityState) -> void:
	data = p_data
	state = p_state
	if data != null and data.destructible and state.current_hp <= 0:
		state.current_hp = maxi(1, data.max_hp)
	_rebuild_grid_cells()

	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	add_child(sprite)

	highlight_rect = ReferenceRect.new()
	highlight_rect.border_color = Color(0.95, 0.85, 0.42, 0.9)
	highlight_rect.border_width = 1.0
	highlight_rect.editor_only = false
	highlight_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	highlight_rect.size = Vector2(data.footprint.x * TILE_SIZE, data.footprint.y * TILE_SIZE)
	highlight_rect.visible = false
	add_child(highlight_rect)

	sync_visual_position()
	update_visual()


func _rebuild_grid_cells() -> void:
	state.grid_cells.clear()
	for dy in range(data.footprint.y):
		for dx in range(data.footprint.x):
			state.grid_cells.append(state.origin_cell + Vector2i(dx, dy))


func get_occupied_cells() -> Array[Vector2i]:
	return state.grid_cells


func get_cells_at_origin(test_origin: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in range(data.footprint.y):
		for dx in range(data.footprint.x):
			out.append(test_origin + Vector2i(dx, dy))
	return out


func sync_visual_position() -> void:
	position = Vector2(state.origin_cell * TILE_SIZE)


func set_highlighted(on: bool) -> void:
	if is_instance_valid(highlight_rect):
		highlight_rect.visible = on


func blocks_movement() -> bool:
	if data.entity_type == &"pickup":
		return false
	if data.entity_type == &"door":
		return not state.is_open
	return data.blocks_movement


func blocks_sight() -> bool:
	if data.entity_type == &"door":
		return not state.is_open
	if data.transparent:
		return false
	return data.blocks_sight


func blocks_projectiles() -> bool:
	if data.entity_type == &"door":
		return not state.is_open
	if data.transparent:
		return false
	return data.blocks_projectiles


func is_pushable() -> bool:
	return data.pushable or state.is_pushable_runtime


func has_tag(tag: StringName) -> bool:
	return MaterialResolver.get_entity_tags(self).has(tag)


func get_display_name() -> String:
	if data.entity_type == &"pickup" and not state.contained_items.is_empty():
		var item_id := String(state.contained_items[0].get("item_id", ""))
		var item := ContentRegistry.get_item(StringName(item_id))
		if item != null:
			var qty := int(state.contained_items[0].get("qty", 1))
			return "%s (%d)" % [item.display_name, qty] if qty > 1 else item.display_name
		var w := ContentRegistry.get_weapon(StringName(item_id))
		if w != null:
			return w.display_name
		var m := ContentRegistry.get_medical_item(StringName(item_id))
		if m != null:
			return m.display_name
	return data.display_name


func get_state_summary() -> String:
	var summary := ""
	match data.entity_type:
		&"door":
			summary = "Open" if state.is_open else "Closed"
		&"container":
			if not state.is_searched:
				summary = "Sealed / Unsearched"
			else:
				summary = "Searched (Pushable)" if is_pushable() else "Searched (Empty)"
		&"hazard_controller":
			summary = "Active (ON)" if state.is_active else "Disabled (OFF)"
		&"device":
			if data.emits_liquid_id != &"":
				summary = "Leaking (%s)" % String(data.emits_liquid_id).capitalize() if state.is_active else "Valve Closed"
			elif data.emits_gas_id != &"":
				summary = "Venting (%s)" % String(data.emits_gas_id).replace("_", " ").capitalize() if state.is_active else "Vent Closed"
			elif data.absorbs_liquid:
				summary = "Draining (Active)" if state.is_active else "Drain Shut"
			elif data.emits_thermal_level != 0:
				summary = "Active Cooling" if state.is_active else "Powered OFF"
			else:
				summary = "Active" if state.is_active else "Disabled"
		&"exit":
			summary = "Unlocked" if state.is_open else "Locked (Defeat Rooted Custodian)"
		&"terminal":
			summary = "Online (Readable)"
		&"vendor":
			summary = "Online (Field Requisition)"
		&"pickup":
			summary = "Uncollected"
		_:
			summary = "Pushable" if is_pushable() else "Intact"
	if state.is_charred:
		summary += " [Charred]"
	if data.destructible:
		summary += " [Destructible HP %d/%d]" % [state.current_hp, data.max_hp]
	return summary


func get_available_interactions() -> Array[Dictionary]:
	# Derive interactions strictly from interaction_ids + capabilities + runtime state (WP7)
	var out: Array[Dictionary] = []
	for verb in data.interaction_ids:
		match verb:
			&"open":
				if not state.is_open:
					out.append({"verb": &"open", "label": "Open", "turn_cost": 1})
			&"close":
				if state.is_open:
					out.append({"verb": &"close", "label": "Close", "turn_cost": 1})
			&"search":
				if not state.is_searched:
					out.append({"verb": &"search", "label": "Search", "turn_cost": 1})
			&"read":
				out.append({"verb": &"read", "label": "Read", "turn_cost": 0})
			&"disable":
				if state.is_active:
					out.append({"verb": &"disable", "label": "Disable / Close", "turn_cost": 1})
				elif data.entity_type == &"device":
					out.append({"verb": &"enable", "label": "Enable / Open", "turn_cost": 1})
			&"enable":
				if not state.is_active:
					out.append({"verb": &"enable", "label": "Activate", "turn_cost": 1})
			&"collect":
				if not state.is_collected:
					out.append({"verb": &"collect", "label": "Collect", "turn_cost": 1})
			&"purchase":
				if state.is_active:
					out.append({"verb": &"purchase", "label": "Open Requisition Shop", "turn_cost": 0})
			&"use":
				if data.entity_type == &"exit":
					if state.is_open:
						out.append({"verb": &"use", "label": "Extract to Headquarters", "turn_cost": 1})
				else:
					out.append({"verb": &"use", "label": "Use", "turn_cost": 1})

	# Capability-driven push: ANY entity with pushable=true or runtime pushable exposes Push
	if is_pushable():
		out.append({"verb": &"push", "label": "Push", "turn_cost": 1})

	return out


func update_visual() -> void:
	if not is_instance_valid(sprite):
		return
	var sid := data.sprite_id
	if data.entity_type == &"door":
		sid = "door_open" if state.is_open else "door_closed"
	elif data.entity_type == &"hazard_controller" or data.id == &"relay_console":
		sid = "control_panel_on" if state.is_active else "control_panel_off"
	elif data.entity_type == &"exit":
		sid = "extraction_open" if state.is_open else "extraction_locked"
	elif data.entity_type == &"container" and state.is_searched:
		if is_pushable():
			sid = "crate_pushable"
		elif data.sprite_id in ["crate_supply", "crate_salvage"]:
			sid = "crate_searched"
	elif data.entity_type == &"pickup" and not state.contained_items.is_empty():
		var iid := String(state.contained_items[0].get("item_id", ""))
		if iid == "archive_tablet":
			sid = "pickup_tablet"
		elif iid == "mechanical_salvage":
			sid = "pickup_salvage"
		elif iid == "field_medkit":
			sid = "pickup_medkit"
		elif iid in ["light_round", "shotgun_shell"]:
			sid = "pickup_ammo"
		else:
			sid = "pickup_sample"

	sprite.texture = data.sprite if data.sprite != null else AssetRegistry.resolve_texture(sid)
