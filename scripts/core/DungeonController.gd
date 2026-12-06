class_name DungeonController
extends Node2D

const GridFOV = preload("res://scripts/fov.gd")

const WORLD_W := 260
const WORLD_H := 84
const TILE_SIZE := 16
const FOV_RADIUS := 9

@onready var floor_layer: TileMapLayer = $WorldGrid/FloorLayer
@onready var decal_layer: TileMapLayer = $WorldGrid/DecalLayer
@onready var wall_layer: TileMapLayer = $WorldGrid/WallLayer
@onready var decor_layer: TileMapLayer = $WorldGrid/DecorLayer
@onready var hazard_layer: Node2D = $WorldGrid/HazardLayer
@onready var telegraph_layer: Node2D = $WorldGrid/TelegraphLayer
@onready var prop_root: Node2D = $WorldGrid/PropRoot
@onready var actor_root: Node2D = $WorldGrid/ActorRoot
@onready var anim_props_root: Node2D = $WorldGrid/AnimatedProps
@onready var target_overlay_layer: Node2D = $WorldGrid/TargetOverlayLayer
@onready var fog_sprite: Sprite2D = $WorldGrid/FogSprite
@onready var camera: Camera2D = $Camera2D

@onready var grid: GridService = $GridService
@onready var turn_manager: TurnManager = $TurnManager
@onready var interaction_resolver: InteractionResolver = $InteractionResolver
@onready var combat_resolver: CombatResolver = $CombatResolver
@onready var effect_resolver: EffectResolver = $EffectResolver
@onready var hazard_system: HazardSystem = $HazardSystem
@onready var enemy_ai: EnemyAI = $EnemyAI
@onready var player_controller: PlayerController = $PlayerController
@onready var hud: DungeonHUD = $DungeonHUD

var player: Actor
var enemies: Array[Actor] = []
var entities: Array[WorldEntity] = []
var active_rooms: Array[RoomData] = []
var extraction_door: WorldEntity

var visible_cells: Dictionary = {}
var explored_cells: Dictionary = {}
var _fog_image: Image
var _fog_texture: ImageTexture
var _entity_seq: int = 0
var _enemy_seq: int = 0
var _inspected_actor: Actor = null
var _inspected_entity: WorldEntity = null
var _fullbright: bool = false
var _has_seen_remains: bool = false
var _last_entered_room_id: String = ""
var _rng := RandomNumberGenerator.new()
var event_bus: PresentationEventBus
var presentation_layer: PresentationLayer
var sfx: SoundEffects
var remains_service: RemainsService
var field_recovery_service: FieldRecoveryService
var cargo_service: CargoService
var capture_service: CaptureService


func _ready() -> void:
	_rng.randomize()
	ContentRegistry.ensure_loaded()
	CampaignState.begin_expedition()

	_fog_image = Image.create(WORLD_W, WORLD_H, false, Image.FORMAT_RGBA8)
	_fog_texture = ImageTexture.create_from_image(_fog_image)
	fog_sprite.texture = _fog_texture
	fog_sprite.centered = false
	fog_sprite.scale = Vector2(TILE_SIZE, TILE_SIZE)
	fog_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_build_mycelium_annex()
	_wire_systems()
	_populate_persistent_room_contents()
	refresh_visibility()
	refresh_telegraphs()
	_center_camera(false)
	hud.refresh_all(player, turn_manager.turn_index, _current_room_name())
	if FeatureFlags.is_combat_first_mode():
		hud.add_log("Entered The Mycelium Annex. [1..6] Arts | [R] Run | [Shift+Dir] Dash | [F] Rest | [B] Body | [C] Controls.")
	else:
		hud.add_log("Entered The Mycelium Annex. [1..6] Weapon Arts | [F] Recover | [B] Body | [H] Medkit | [M] Map.")
	_update_onboarding_prompt()


func _wire_systems() -> void:
	EventLogPresenter.reset_grouping()
	if event_bus == null:
		event_bus = PresentationEventBus.new()
		event_bus.name = "PresentationEventBus"
		add_child(event_bus)
	if sfx == null:
		sfx = SoundEffects.new()
		sfx.name = "SoundEffects"
		add_child(sfx)
	if presentation_layer == null:
		presentation_layer = PresentationLayer.new()
		presentation_layer.name = "PresentationLayer"
		presentation_layer.z_index = 7
		$WorldGrid.add_child(presentation_layer)
	presentation_layer.setup(camera, sfx)

	if remains_service == null:
		remains_service = RemainsService.new()
		remains_service.name = "RemainsService"
		add_child(remains_service)
	remains_service.setup(grid, prop_root, entities, event_bus)

	if field_recovery_service == null:
		field_recovery_service = FieldRecoveryService.new()
		field_recovery_service.name = "FieldRecoveryService"
		add_child(field_recovery_service)
	field_recovery_service.setup(event_bus)

	if cargo_service == null:
		cargo_service = CargoService.new()
		cargo_service.name = "CargoService"
		add_child(cargo_service)
	cargo_service.setup(grid, prop_root, entities)

	if capture_service == null:
		capture_service = CaptureService.new()
		capture_service.name = "CaptureService"
		add_child(capture_service)
	capture_service.setup(grid, prop_root, entities, event_bus)

	effect_resolver.setup(grid, combat_resolver, hazard_system)
	combat_resolver.setup(grid, effect_resolver, _spawn_drops, event_bus, refresh_telegraphs, remains_service, func() -> int: return turn_manager.global_tick if turn_manager != null else 0)
	hazard_system.setup(grid, combat_resolver, hazard_layer, func() -> Array: return entities)
	interaction_resolver.setup(grid, hazard_system, remains_service, field_recovery_service, cargo_service)
	enemy_ai.setup(grid, combat_resolver, hazard_system, func() -> int: return turn_manager.global_tick if turn_manager != null else 0)
	turn_manager.event_bus = event_bus
	turn_manager.cargo_service = cargo_service
	turn_manager.capture_service = capture_service
	turn_manager.setup(
		grid,
		combat_resolver,
		interaction_resolver,
		hazard_system,
		enemy_ai,
		player,
		_get_enemies,
		refresh_visibility,
		refresh_telegraphs,
		func() -> Dictionary: return visible_cells
	)
	player_controller.setup(grid, turn_manager, player)

	# Register room hazards, arena preset liquids & v0.6 Facility Incident
	for room in active_rooms:
		if not room.hazard_cells.is_empty():
			var world_hazards: Array[Vector2i] = []
			for h in room.hazard_cells:
				world_hazards.append(room.grid_origin + h)
			hazard_system.register_electrical_cells(world_hazards)
			for ent in entities:
				if ent.data.entity_type == &"hazard_controller" and grid.get_room_at(ent.state.origin_cell) == room:
					ent.state.linked_hazard_cells = world_hazards.duplicate()
		if not room.preset_liquids.is_empty() and hazard_system.env != null:
			for pl in room.preset_liquids:
				var wp := room.grid_origin + pl
				if grid.is_terrain_and_props_walkable(wp):
					hazard_system.env.spawn_liquid(wp, &"water", 1, "arena_%s" % String(room.id))
	_apply_facility_incident()
	if hazard_system.env != null:
		hazard_system.env.sync_sight_cache()
		hazard_system.env.sync_visuals()

	# Wire signals
	effect_resolver.log_message.connect(hud.add_log)
	combat_resolver.combat_log.connect(hud.add_log)
	event_bus.event_emitted.connect(_on_presentation_event)
	combat_resolver.actor_health_changed.connect(_on_actor_health_changed)
	combat_resolver.actor_defeated.connect(_on_actor_defeated)
	combat_resolver.prop_destroyed.connect(_on_prop_destroyed)
	combat_resolver.boss_defeated.connect(_on_boss_defeated)
	hazard_system.log_message.connect(hud.add_log)
	hazard_system.fields_changed.connect(refresh_visibility)
	interaction_resolver.log_message.connect(hud.add_log)
	interaction_resolver.entity_state_changed.connect(_on_entity_state_changed)
	interaction_resolver.interaction_resolved.connect(_on_interaction_resolved)
	interaction_resolver.readable_opened.connect(hud.show_readable)
	interaction_resolver.vendor_opened.connect(_on_vendor_opened)
	interaction_resolver.remains_inspected_ui.connect(func(rem: RemainsEntity, info: Dictionary) -> void:
		_inspected_entity = rem
		_inspected_actor = null
		rem.set_highlighted(true)
		_show_remains_inspect_card(rem, info)
	)
	enemy_ai.log_message.connect(hud.add_log)
	turn_manager.log_message.connect(hud.add_log)
	turn_manager.turn_completed.connect(_on_turn_completed)
	turn_manager.action_resolved.connect(_on_action_resolved)
	turn_manager.run_ended.connect(_on_run_ended)

	player_controller.mode_changed.connect(_on_targeting_mode_changed)
	player_controller.inspect_requested.connect(_on_inspect_requested)
	player_controller.inspect_closed.connect(func() -> void:
		_inspected_actor = null
		_inspected_entity = null
		for e in entities:
			if is_instance_valid(e):
				e.set_highlighted(false)
		hud.clear_inspect_panel()
	)
	player_controller.interact_menu_requested.connect(hud.show_interact_menu)
	player_controller.inventory_toggle_requested.connect(hud.toggle_inventory)
	player_controller.map_toggle_requested.connect(_on_map_toggle)
	player_controller.body_inspector_requested.connect(func() -> void: hud.toggle_body_inspector(player))
	player_controller.pause_menu_requested.connect(hud.toggle_pause_menu)
	player_controller.controls_reference_requested.connect(hud.toggle_controls_modal)
	player_controller.run_mode_changed.connect(hud.set_run_mode_active)
	player_controller.target_diag_toggle_requested.connect(hud.toggle_target_diagnostics)
	player_controller.cursor_diagnostics_updated.connect(_on_cursor_diagnostics_updated)

	hud.interact_option_chosen.connect(_on_hud_interact_chosen)
	hud.modal_visibility_changed.connect(func(is_open: bool) -> void: player_controller.modal_open = is_open)
	hud.weapon_art_pressed.connect(player_controller.enter_weapon_art)
	hud.recover_stamina_pressed.connect(func() -> void: turn_manager.request_action({"type": "recover_stamina"}))
	hud.run_toggle_pressed.connect(player_controller.toggle_run_mode)
	hud.dash_button_pressed.connect(player_controller.enter_dash_preview)
	hud.inspect_region_chosen.connect(player_controller.set_target_region)
	hud.body_inspector_button_pressed.connect(func() -> void: hud.toggle_body_inspector(player))
	hud.level_up_attribute_chosen.connect(func(attr_id: String) -> void:
		if bool(CampaignState.spend_attribute_point(attr_id).get("ok", false)) and player != null:
			player.sync_from_campaign_state()
			hud.refresh_all(player, turn_manager.turn_index, _current_room_name())
	)
	hud.wait_button_pressed.connect(func() -> void: turn_manager.request_action({"type": "wait"}))
	hud.interact_button_pressed.connect(func() -> void:
		if player_controller.input_router != null:
			player_controller.input_router._trigger_interact()
	)
	hud.medkit_button_pressed.connect(func() -> void: player_controller.use_consumable(&"field_medkit"))
	hud.bandage_button_pressed.connect(func() -> void: player_controller.use_consumable(&"hemostatic_bandage"))
	hud.repair_kit_button_pressed.connect(func() -> void: player_controller.use_consumable(&"armor_repair_kit"))
	hud.smoke_button_pressed.connect(func() -> void: player_controller.use_consumable(&"smoke_canister"))
	hud.suppressant_button_pressed.connect(func() -> void: player_controller.use_consumable(&"spore_suppressant"))
	hud.capture_tool_pressed.connect(player_controller.enter_capture_tool)
	hud.map_button_pressed.connect(_on_map_toggle)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_F8 and OS.is_debug_build():
			if hud != null:
				hud.toggle_ecosystem_debug()
			return
		if kev.keycode == KEY_F9:
			_fullbright = not _fullbright
			refresh_visibility()
			hud.add_log("Inspection light: %s" % ("ON" if _fullbright else "OFF"))
			return
		if kev.keycode == KEY_O and hazard_system.env != null:
			var modes: Array[StringName] = [&"", &"liquid", &"gas", &"thermal", &"electric"]
			var idx := modes.find(hazard_system.env.overlay_mode)
			var next_m: StringName = modes[(idx + 1) % modes.size()]
			hazard_system.env.overlay_mode = next_m
			hazard_system.env.sync_visuals()
			hud.add_log("Field overlay: %s" % ("Normal" if next_m == &"" else String(next_m).capitalize()))
			return
	var world_mouse := GridCoordinateService.screen_to_world_position(get_viewport().get_mouse_position(), get_viewport(), $WorldGrid)
	var screen_mouse := get_viewport().get_mouse_position()
	if event is InputEventMouse:
		var me := event as InputEventMouse
		screen_mouse = me.position
		if event is InputEventMouseButton and hud != null and hud.is_screen_point_over_hud(screen_mouse):
			return
		world_mouse = GridCoordinateService.screen_to_world_position(screen_mouse, get_viewport(), $WorldGrid)
	player_controller.handle_unhandled_input(event, world_mouse, screen_mouse)


func _select_expedition_rooms() -> Array[RoomData]:
	if CampaignState.persistent_world_enabled:
		var world := WorldPersistenceService.ensure_initialized()
		var chosen_p: Array[RoomData] = []
		var by_id_p: Dictionary = {}
		for rid in WorldPersistenceService.PERSISTENT_ANNEX_ROOM_ORDER:
			var src := ContentRegistry.get_room(StringName(rid))
			if src == null:
				continue
			var inst := src.duplicate(true) as RoomData
			inst.connectors.clear()
			var hp := ContentRegistry.get_habitat_profile(StringName(rid))
			if hp != null and hp.display_name != "":
				inst.display_name = hp.display_name
			chosen_p.append(inst)
			by_id_p[rid] = inst
		if not chosen_p.is_empty():
			_assign_non_overlapping_room_origins(chosen_p)
			var rooms_state: Dictionary = world.get("rooms", {})
			var seen_pairs: Dictionary = {}
			for rid in by_id_p.keys():
				var r_a: RoomData = by_id_p[rid]
				var r_s: Dictionary = rooms_state.get(rid, {})
				var conns: Array = r_s.get("connected_room_ids", [])
				for cid_v in conns:
					var cid := String(cid_v)
					if not by_id_p.has(cid):
						continue
					var r_b: RoomData = by_id_p[cid]
					var pkey: String = (rid + "|" + cid) if rid < cid else (cid + "|" + rid)
					var lp_a := _pick_perimeter_connector(r_a, r_b)
					var lp_b := _pick_perimeter_connector(r_b, r_a)
					r_a.connectors.append({
						"local_pos": lp_a,
						"dir": Vector2i(signi((r_b.grid_origin.x + r_b.room_size.x / 2) - (r_a.grid_origin.x + r_a.room_size.x / 2)), signi((r_b.grid_origin.y + r_b.room_size.y / 2) - (r_a.grid_origin.y + r_a.room_size.y / 2))),
						"target_room": r_b.id,
						"target_role": String(r_b.role),
						"has_door": not seen_pairs.has(pkey),
						"branch": "",
						"target_local": lp_b,
					})
					seen_pairs[pkey] = true
			var p_seed := int(world.get("world_seed", CampaignState.expedition_index * 1009 + 7))
			RoomGeometryGenerator.apply_geometry_to_rooms(chosen_p, p_seed)
			return chosen_p

	var manifest := CampaignState.run_manifest
	if manifest.is_empty():
		manifest = RunGenerationService.generate_manifest(CampaignState.campaign_id, CampaignState.expedition_index, CampaignState.recent_manifest_signatures, CampaignState.fixed_debug_seed)
		CampaignState.run_manifest = manifest

	var chosen: Array[RoomData] = []
	var seq: Array = manifest.get("room_sequence", [])
	var assignments: Dictionary = manifest.get("room_assignments", {})
	var room_by_role: Dictionary = {}

	for role_v in seq:
		var rstr := String(role_v)
		var rec: Dictionary = assignments.get(rstr, {})
		var tpl_id := String(rec.get("template_id", ""))
		var src_room := ContentRegistry.get_room(StringName(tpl_id)) if tpl_id != "" else null
		if src_room == null:
			var vars := ContentRegistry.get_rooms_by_role(StringName(rstr))
			if vars.is_empty():
				continue
			src_room = vars[0]
		# Never mutate shared RoomData resource: instantiate clean runtime copy
		var inst := src_room.duplicate(true) as RoomData
		inst.is_optional_room = bool(rec.get("is_optional", src_room.is_optional_room))
		inst.connectors.clear()
		chosen.append(inst)
		room_by_role[rstr] = inst

	_assign_non_overlapping_room_origins(chosen)

	# Assign dynamic connectors from manifest topology edges so all 3 topologies link cleanly
	var edges: Array = manifest.get("edges", [])
	for ed in edges:
		var fr := String(ed.get("from_role", ""))
		var tr := String(ed.get("to_role", ""))
		var r_a: RoomData = room_by_role.get(fr, null)
		var r_b: RoomData = room_by_role.get(tr, null)
		if r_a == null or r_b == null:
			continue
		var lp_a := _pick_perimeter_connector(r_a, r_b)
		var lp_b := _pick_perimeter_connector(r_b, r_a)
		r_a.connectors.append({
			"local_pos": lp_a,
			"dir": Vector2i(signi((r_b.grid_origin.x + r_b.room_size.x / 2) - (r_a.grid_origin.x + r_a.room_size.x / 2)), signi((r_b.grid_origin.y + r_b.room_size.y / 2) - (r_a.grid_origin.y + r_a.room_size.y / 2))),
			"target_room": r_b.id,
			"target_role": tr,
			"has_door": bool(ed.get("has_door", true)),
			"branch": String(ed.get("branch", "")),
			"target_local": lp_b,
		})
		r_b.connectors.append({
			"local_pos": lp_b,
			"dir": Vector2i(signi((r_a.grid_origin.x + r_a.room_size.x / 2) - (r_b.grid_origin.x + r_b.room_size.x / 2)), signi((r_a.grid_origin.y + r_a.room_size.y / 2) - (r_b.grid_origin.y + r_b.room_size.y / 2))),
			"target_room": r_a.id,
			"target_role": fr,
			"has_door": false,
			"branch": String(ed.get("branch", "")),
		})

	var EcoRng_seed := int(CampaignState.run_manifest.get("run_seed", CampaignState.expedition_index * 1009 + 7))
	RoomGeometryGenerator.apply_geometry_to_rooms(chosen, EcoRng_seed)
	return chosen


func _assign_non_overlapping_room_origins(chosen: Array[RoomData]) -> void:
	var band_order := {
		# Spine band (y=26)
		&"entry": [1, 0], &"decon": [1, 1], &"transit": [1, 2], &"incubation": [1, 3],
		&"research": [1, 4], &"generator": [1, 5], &"shop": [1, 6], &"checkpoint": [1, 7],
		&"containment": [1, 8], &"central": [1, 9],
		# Top bio/discovery band (y=3)
		&"greenhouse": [0, 0], &"observation_theatre": [0, 1],
		&"abandoned_infirmary": [0, 2], &"vault": [0, 3], &"quarantine_annex": [0, 4],
		# Bottom mech/utility band (y=50)
		&"storage": [2, 0], &"maintenance": [2, 1], &"armory": [2, 2], &"flooded_utility": [2, 3], &"salvage_cache": [2, 4],
	}
	var bands: Array[Array] = [[], [], []]
	for r in chosen:
		var info: Array = band_order.get(r.role, [0, 99])
		bands[int(info[0])].append({"room": r, "order": int(info[1])})
	for b in bands:
		b.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return int(a["order"]) < int(c["order"]))

	var spine_x := 2
	for item in bands[1]:
		var rm: RoomData = item["room"]
		rm.grid_origin = Vector2i(spine_x, 26)
		spine_x += rm.room_size.x + 4

	var top_x := 46
	for item in bands[0]:
		var rm: RoomData = item["room"]
		rm.grid_origin = Vector2i(top_x, 3)
		top_x += rm.room_size.x + 5

	var bot_x := 46
	for item in bands[2]:
		var rm: RoomData = item["room"]
		rm.grid_origin = Vector2i(bot_x, 50)
		bot_x += rm.room_size.x + 5


func _pick_perimeter_connector(room: RoomData, other: RoomData) -> Vector2i:
	var c_a := room.grid_origin + room.room_size / 2
	var c_b := other.grid_origin + other.room_size / 2
	var dx := c_b.x - c_a.x
	var dy := c_b.y - c_a.y
	var rw := room.room_size.x
	var rh := room.room_size.y
	var candidates: Array[Vector2i] = []
	if absi(dx) >= absi(dy):
		var edge_x := rw - 1 if dx >= 0 else 0
		var in_x := rw - 2 if dx >= 0 else 1
		var mid_y := clampi(rh / 2, 1, rh - 2)
		for ofs in [0, -1, 1, -2, 2, -3, 3]:
			var y := clampi(mid_y + ofs, 1, rh - 2)
			if ContentRegistry.is_local_cell_playable(room, Vector2i(in_x, y)):
				candidates.append(Vector2i(edge_x, y))
	else:
		var edge_y := rh - 1 if dy >= 0 else 0
		var in_y := rh - 2 if dy >= 0 else 1
		var mid_x := clampi(rw / 2, 1, rw - 2)
		for ofs in [0, -1, 1, -2, 2, -3, 3]:
			var x := clampi(mid_x + ofs, 1, rw - 2)
			if ContentRegistry.is_local_cell_playable(room, Vector2i(x, in_y)):
				candidates.append(Vector2i(x, edge_y))
	if candidates.is_empty():
		return Vector2i(rw - 1 if dx >= 0 else 0, clampi(rh / 2, 1, rh - 2))
	return candidates[0]


func _build_mycelium_annex() -> void:
	grid.clear_all(WORLD_W, WORLD_H)
	floor_layer.clear()
	decal_layer.clear()
	wall_layer.clear()
	decor_layer.clear()
	for c in prop_root.get_children():
		c.queue_free()
	for c in actor_root.get_children():
		c.queue_free()
	for c in anim_props_root.get_children():
		c.queue_free()
	enemies.clear()
	entities.clear()
	_entity_seq = 0
	_enemy_seq = 0

	active_rooms = _select_expedition_rooms()
	var floor_map: Dictionary = {}  # Vector2i -> {"room_id": StringName, "floor_theme": StringName, "wall_style": StringName}
	var connector_doors: Array[Vector2i] = []
	var rooms_by_role: Dictionary = {}

	var active_roles: Dictionary = {}
	for r in active_rooms:
		active_roles[r.role] = true

	# 1. Carve each room's playable footprint (respecting void_rects and interior_wall_cells)
	for room in active_rooms:
		grid.register_room(room)
		rooms_by_role[room.role] = room
		var ox := room.grid_origin.x
		var oy := room.grid_origin.y
		var rw := room.room_size.x
		var rh := room.room_size.y

		for ly in range(1, rh - 1):
			for lx in range(1, rw - 1):
				var lp := Vector2i(lx, ly)
				if not ContentRegistry.is_local_cell_playable(room, lp):
					continue
				var wp := room.grid_origin + lp
				floor_map[wp] = {"room_id": room.id, "floor_theme": room.floor_theme, "wall_style": room.wall_style}
				var mat := &"organic" if room.floor_theme == &"moss" else &"stone"
				grid.set_cell(wp, true, false, false, mat, room.id)

		for idoor in room.interior_doors:
			var dp := room.grid_origin + idoor
			floor_map[dp] = {"room_id": room.id, "floor_theme": room.floor_theme, "wall_style": room.wall_style}
			grid.set_cell(dp, true, false, false, &"stone", room.id)
			connector_doors.append(dp)

		for conn in room.connectors:
			var target_rm := StringName(conn.get("target_room", &""))
			if target_rm == &"annex_salvage_cache" and not active_roles.has(&"salvage_cache"):
				continue
			if target_rm == &"annex_vault" and not active_roles.has(&"vault"):
				continue
			var cp: Vector2i = room.grid_origin + (conn["local_pos"] as Vector2i)
			floor_map[cp] = {"room_id": room.id, "floor_theme": room.floor_theme, "wall_style": room.wall_style}
			grid.set_cell(cp, true, false, false, &"stone", room.id)
			if bool(conn.get("has_door", false)):
				connector_doors.append(cp)

	# 2. Carve corridors from connectors / dynamic manifest topology edges
	if CampaignState.persistent_world_enabled and not active_rooms.is_empty() and WorldPersistenceService.PERSISTENT_ANNEX_ROOM_ORDER.has(String(active_rooms[0].id)):
		var r_map: Dictionary = {}
		for rm in active_rooms:
			r_map[String(rm.id)] = rm
		for rm in active_rooms:
			for conn in rm.connectors:
				var tid := String(conn.get("target_room", ""))
				if r_map.has(tid) and String(rm.id) < tid:
					var rb_p: RoomData = r_map[tid]
					var pa_p := rm.grid_origin + _pick_perimeter_connector(rm, rb_p)
					var pb_p := rb_p.grid_origin + _pick_perimeter_connector(rb_p, rm)
					_carve_corridor(pa_p, pb_p, rm.floor_theme, rm.wall_style, floor_map)
	else:
		var edges: Array = CampaignState.run_manifest.get("edges", [])
		for ed in edges:
			var ra: RoomData = rooms_by_role.get(StringName(ed.get("from_role", "")), null)
			var rb: RoomData = rooms_by_role.get(StringName(ed.get("to_role", "")), null)
			if ra == null or rb == null:
				continue
			var pa_local: Vector2i = _pick_perimeter_connector(ra, rb)
			var pb_local: Vector2i = _pick_perimeter_connector(rb, ra)
			var pa := ra.grid_origin + pa_local
			var pb := rb.grid_origin + pb_local
			_carve_corridor(pa, pb, ra.floor_theme, ra.wall_style, floor_map)

	# 3. Paint diverse room floors & clean 1-tile walls from MVP TileSet
	for wp in floor_map.keys():
		var info: Dictionary = floor_map[wp]
		floor_layer.set_cell(wp, 0, _pick_floor_tile(info["floor_theme"], wp))

	for y in range(1, WORLD_H - 1):
		for x in range(1, WORLD_W - 1):
			var wp := Vector2i(x, y)
			if floor_map.has(wp):
				continue
			var adj_style: StringName = &"lab_gray"
			var touches_floor := false
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					var nb := wp + Vector2i(dx, dy)
					if floor_map.has(nb):
						touches_floor = true
						adj_style = floor_map[nb]["wall_style"]
			if not touches_floor:
				continue
			grid.set_cell(wp, false, true, true, &"stone", &"")
			wall_layer.set_cell(wp, 0, _pick_wall_tile(adj_style, wp))

	# 4. Room decals
	for room in active_rooms:
		_decorate_room(room, floor_map)

	# 5. Doors
	var spawned_doors: Dictionary = {}
	for dp in connector_doors:
		if not spawned_doors.has(dp):
			spawned_doors[dp] = true
			_spawn_entity(&"door", dp, {})

	# 6. Interactables, Manifest Optional Loot & Manifest Encounters
	var enc_assigns: Dictionary = CampaignState.run_manifest.get("encounter_assignments", {})
	var loot_assigns: Dictionary = CampaignState.run_manifest.get("loot_assignments", {})
	for room in active_rooms:
		var rstr := String(room.role)
		var injected_loot := false
		for isp in room.interactable_spawns:
			var wp := room.grid_origin + (isp["local_pos"] as Vector2i)
			if isp.get("def_id") == &"extraction_door":
				floor_map[wp] = {"room_id": room.id, "floor_theme": room.floor_theme, "wall_style": room.wall_style}
				grid.set_cell(wp, true, false, false, &"stone", room.id)
				floor_layer.set_cell(wp, 0, _pick_floor_tile(room.floor_theme, wp))
				wall_layer.erase_cell(wp)
			var meta_copy := (isp as Dictionary).duplicate(true)
			if not injected_loot and loot_assigns.has(rstr) and meta_copy.has("loot"):
				meta_copy["loot"] = (loot_assigns[rstr] as Array).duplicate(true)
				injected_loot = true
			var ent := _spawn_entity(meta_copy["def_id"], wp, meta_copy)
			if ent.data.id == &"extraction_door":
				extraction_door = ent

		var use_persistent_room := CampaignState.persistent_world_enabled and WorldPersistenceService.PERSISTENT_ANNEX_ROOM_ORDER.has(String(room.id))
		if not use_persistent_room:
			# Fixed boss/special spawns
			for esp in room.enemy_spawns:
				var wp := room.grid_origin + (esp["local_pos"] as Vector2i)
				_spawn_enemy(esp["actor_id"], wp)

			# Encounter Director assignments from RunGenerationService manifest
			if not room.is_safe_room and enc_assigns.has(rstr) and not room.spawn_markers.is_empty():
				var erec: Dictionary = enc_assigns[rstr]
				var e_list: Array = erec.get("enemies", [])
				var count := mini(e_list.size(), room.spawn_markers.size())
				for i in range(count):
					var wp := room.grid_origin + room.spawn_markers[i]
					if grid.is_walkable(wp):
						_spawn_enemy(StringName(e_list[i]), wp)

	# 7. Spawn player in Entry Vestibule
	var entry_room: RoomData = rooms_by_role[&"entry"]
	var player_start := entry_room.grid_origin + Vector2i(2, 5)
	player = Actor.new()
	player.setup("player", ContentRegistry.get_actor(&"player"), player_start, true, 0, CampaignState.get_max_hp())
	player.sync_from_campaign_state()
	player.z_index = 2
	actor_root.add_child(player)
	grid.register_actor(player)
	CampaignState.record_room_visited(String(entry_room.id))


func _carve_corridor(pa: Vector2i, pb: Vector2i, ftheme: StringName, wstyle: StringName, floor_map: Dictionary) -> void:
	var cur := pa
	while cur.x != pb.x:
		cur.x += signi(pb.x - cur.x)
		_paint_corridor_cell(cur, ftheme, wstyle, floor_map)
	while cur.y != pb.y:
		cur.y += signi(pb.y - cur.y)
		_paint_corridor_cell(cur, ftheme, wstyle, floor_map)


func _paint_corridor_cell(wp: Vector2i, ftheme: StringName, wstyle: StringName, floor_map: Dictionary) -> void:
	if not floor_map.has(wp):
		floor_map[wp] = {"room_id": &"", "floor_theme": ftheme, "wall_style": wstyle}
		grid.set_cell(wp, true, false, false, &"stone", &"")


func _spawn_entity(def_id: StringName, pos: Vector2i, meta: Dictionary) -> WorldEntity:
	_entity_seq += 1
	var data := ContentRegistry.get_entity(def_id)
	var st := WorldEntityState.new()
	st.entity_id = "%s_%03d" % [String(def_id), _entity_seq]
	st.definition_id = def_id
	st.origin_cell = pos
	st.spawn_order = _entity_seq
	if def_id == &"relay_console":
		st.is_active = false
	if meta.has("loot"):
		var raw_loot: Array = meta["loot"]
		for item in raw_loot:
			st.contained_items.append(item.duplicate())
	if meta.has("note_id"):
		st.custom_meta["note_id"] = String(meta["note_id"])

	var ent := WorldEntity.new()
	ent.setup(data, st)
	prop_root.add_child(ent)
	grid.register_entity(ent)
	entities.append(ent)
	return ent


func _spawn_enemy(actor_id: StringName, pos: Vector2i) -> Actor:
	_enemy_seq += 1
	var data := ContentRegistry.get_actor(actor_id)
	var en := Actor.new()
	var ind_seed := CreatureGenerator.make_individual_seed(int(CampaignState.run_manifest.get("seed", 1337)), "", _enemy_seq, String(actor_id))
	en.setup("%s_%03d" % [String(actor_id), _enemy_seq], data, pos, false, _enemy_seq, -1, ind_seed)
	if turn_manager != null:
		en.next_ready_tick = turn_manager.global_tick
	actor_root.add_child(en)
	grid.register_actor(en)
	enemies.append(en)
	return en


func _populate_persistent_room_contents() -> void:
	if not CampaignState.persistent_world_enabled:
		return
	var world := WorldPersistenceService.ensure_initialized()
	var used_cells: Dictionary = {}
	if player != null:
		used_cells[player.grid_pos] = true
	for room in active_rooms:
		var rid := String(room.id)
		if not WorldPersistenceService.PERSISTENT_ANNEX_ROOM_ORDER.has(rid):
			continue
		var inds := WorldPersistenceService.get_living_individuals_in_room(world, rid)
		for idx in range(inds.size()):
			var ind: Dictionary = inds[idx]
			var wp := _pick_persistent_cell_in_room(room, ind.get("grid_pos", [-1, -1]), used_cells, true)
			if wp != Vector2i(-1, -1):
				used_cells[wp] = true
				_spawn_persistent_individual(ind, wp, rid)
		if remains_service != null:
			var corpses := WorldPersistenceService.get_corpses_in_room(world, rid, false)
			for cp in corpses:
				var cpos := _pick_persistent_cell_in_room(room, cp.get("grid_pos", [-1, -1]), used_cells, false)
				if cpos != Vector2i(-1, -1):
					used_cells[cpos] = true
					remains_service.spawn_persisted_corpse(cp, cpos)
	WorldPersistenceService.set_room_active("annex_entry", true)
	_last_entered_room_id = "annex_entry"


func _pick_persistent_cell_in_room(room: RoomData, saved_arr: Variant, used_cells: Dictionary, require_actor_free: bool) -> Vector2i:
	if saved_arr is Array and (saved_arr as Array).size() >= 2:
		var sx := int((saved_arr as Array)[0])
		var sy := int((saved_arr as Array)[1])
		if sx >= 0 and sy >= 0:
			var sp := Vector2i(sx, sy)
			if grid.get_room_at(sp) == room and grid.is_terrain_and_props_walkable(sp) and not used_cells.has(sp):
				if not require_actor_free or grid.get_actor_at(sp) == null:
					return sp
	for m in room.spawn_markers:
		var mp := room.grid_origin + m
		if grid.is_terrain_and_props_walkable(mp) and not used_cells.has(mp) and (not require_actor_free or grid.get_actor_at(mp) == null):
			return mp
	for ly in range(2, room.room_size.y - 2):
		for lx in range(2, room.room_size.x - 2):
			var wp := room.grid_origin + Vector2i(lx, ly)
			if grid.is_terrain_and_props_walkable(wp) and not used_cells.has(wp) and (not require_actor_free or grid.get_actor_at(wp) == null):
				return wp
	return Vector2i(-1, -1)


func _spawn_persistent_individual(ind: Dictionary, pos: Vector2i, room_id: String) -> Actor:
	var sp_id := String(ind.get("species_id", "spore_crawler"))
	var data := ContentRegistry.get_actor(StringName(sp_id))
	if data == null:
		data = ContentRegistry.get_actor(&"spore_crawler")
	var en := _spawn_enemy(data.id, pos)
	en.individual_id = String(ind.get("individual_id", ""))
	en.assigned_room_id = room_id
	WorldPersistenceService.apply_individual_to_actor(en, ind)
	if bool(ind.get("observed_by_player", false)) and en.anatomy_state != null and en.anatomy_state.discovery_tier == "uninspected":
		en.anatomy_state.discovery_tier = "observed"
	WorldPersistenceService.sync_actor_to_individual(en, room_id)
	return en


func sync_persistent_world_state() -> void:
	if not CampaignState.persistent_world_enabled:
		return
	for en in enemies:
		if is_instance_valid(en) and not en.is_dead and en.individual_id != "":
			var rm := grid.get_room_at(en.grid_pos)
			var rid := String(rm.id) if rm != null else en.assigned_room_id
			WorldPersistenceService.sync_actor_to_individual(en, rid)


func _spawn_drops(pos: Vector2i, drops: Array[Dictionary]) -> void:
	for d in drops:
		var drop_cell := grid.nearest_free_cell(pos)
		_spawn_entity(&"pickup", drop_cell, {"loot": [d.duplicate()]})
	refresh_visibility()


func _get_enemies() -> Array[Actor]:
	var alive: Array[Actor] = []
	for e in enemies:
		if is_instance_valid(e) and not e.is_dead:
			alive.append(e)
	return alive


func validate_dungeon_graph() -> Dictionary:
	# Open all doors temporarily in query check via terrain walkability
	var rooms_dict := {}
	for r in active_rooms:
		rooms_dict[r.role] = r
	var entry_r: RoomData = rooms_dict.get(&"entry")
	var shop_r: RoomData = rooms_dict.get(&"shop")
	var central_r: RoomData = rooms_dict.get(&"central")
	var ok_boss := false
	var ok_shop := false

	# Save & open doors temporarily to test connectivity
	var prev_door_states: Array[bool] = []
	var doors: Array[WorldEntity] = []
	for e in entities:
		if e.data.entity_type == &"door":
			doors.append(e)
			prev_door_states.append(e.state.is_open)
			e.state.is_open = true

	if entry_r != null and central_r != null:
		var p_boss := grid.find_path(player.grid_pos, central_r.grid_origin + Vector2i(3, 6), true)
		ok_boss = not p_boss.is_empty()
	if entry_r != null and shop_r != null:
		var p_shop := grid.find_path(player.grid_pos, shop_r.grid_origin + Vector2i(5, 5), true)
		ok_shop = not p_shop.is_empty()

	for i in range(doors.size()):
		doors[i].state.is_open = prev_door_states[i]

	var issues: Array[String] = []
	var room_count := active_rooms.size()
	if room_count < 12 or room_count > 14:
		issues.append("Room count %d outside 12..14" % room_count)
	var reg_enemies := 0
	for e in _get_enemies():
		if not e.data.is_boss:
			reg_enemies += 1
	if reg_enemies < 16 or reg_enemies > 22:
		issues.append("Regular enemy count %d outside 16..22" % reg_enemies)

	for req_r in [&"incubation", &"greenhouse", &"maintenance", &"armory", &"research", &"central"]:
		if not rooms_dict.has(req_r):
			issues.append("Missing required branch/hub room: %s" % String(req_r))

	var paths := [
		[&"entry", &"decon", &"storage", &"incubation", &"greenhouse", &"research", &"generator", &"shop", &"transit", &"checkpoint", &"containment", &"central"],
		[&"entry", &"decon", &"storage", &"maintenance", &"armory", &"research", &"generator", &"shop", &"checkpoint", &"vault", &"containment", &"central"],
	]
	if String(CampaignState.run_manifest.get("topology_id", "")) == "topology_research_loop":
		paths = [
			[&"entry", &"decon", &"storage", &"research", &"generator", &"shop", &"checkpoint", &"containment", &"central"],
			[&"research", &"greenhouse", &"incubation", &"storage"],
			[&"research", &"armory", &"maintenance", &"storage"],
		]
	elif String(CampaignState.run_manifest.get("topology_id", "")) == "topology_service_spine":
		paths = [
			[&"entry", &"decon", &"storage", &"maintenance", &"research", &"generator", &"shop", &"checkpoint", &"containment", &"central"],
		]
	var max_consec := 0
	for p in paths:
		var last_g: StringName = &""
		var streak := 0
		for role in p:
			if not rooms_dict.has(role):
				continue
			var g: StringName = (rooms_dict[role] as RoomData).geometry_family
			if g == last_g:
				streak += 1
			else:
				last_g = g
				streak = 1
			max_consec = maxi(max_consec, streak)
	if max_consec > 2:
		issues.append("Consecutive identical geometry_family streak %d > 2" % max_consec)

	return {
		"valid": issues.is_empty() and ok_boss and ok_shop,
		"boss_reachable": ok_boss,
		"shop_reachable": ok_shop,
		"room_count": room_count,
		"enemy_count": _get_enemies().size(),
		"regular_enemy_count": reg_enemies,
		"max_consecutive_geom": max_consec,
		"issues": issues,
	}


func refresh_visibility() -> void:
	if player == null:
		return
	visible_cells = GridFOV.compute_fov(player.grid_pos, FOV_RADIUS, WORLD_W, WORLD_H, func(p: Vector2i) -> bool:
		return grid.blocks_sight(p)
	)
	for p in visible_cells.keys():
		explored_cells[p] = true

	GridFOV.update_fog_image(_fog_image, WORLD_W, WORLD_H, player.grid_pos, FOV_RADIUS, visible_cells, explored_cells, _fullbright)
	_fog_texture.update(_fog_image)
	player_controller.set_visible_cells(visible_cells)

	for en in enemies:
		if is_instance_valid(en) and not en.is_dead:
			en.visible = _fullbright or visible_cells.has(en.grid_pos)
	for ent in entities:
		if is_instance_valid(ent):
			var any_explored := false
			var any_visible := false
			for c in ent.get_occupied_cells():
				if visible_cells.has(c):
					any_visible = true
				if explored_cells.has(c):
					any_explored = true
			ent.visible = _fullbright or any_explored
			ent.modulate = Color.WHITE if (_fullbright or any_visible) else Color(0.48, 0.50, 0.56)


func refresh_telegraphs() -> void:
	var g_tick := turn_manager.global_tick if turn_manager != null else 0
	TelegraphPresenter.rebuild_telegraphs(telegraph_layer, enemies, player, g_tick, visible_cells, TILE_SIZE)


func _on_cursor_diagnostics_updated(diag: Dictionary) -> void:
	if hud == null or not hud.is_target_diagnostics_visible():
		return
	var d := diag.duplicate()
	d["camera_zoom"] = camera.zoom if camera != null else Vector2.ONE
	d["camera_offset"] = camera.offset if camera != null else Vector2.ZERO
	d["camera_pos"] = camera.position if camera != null else Vector2.ZERO
	d["viewport_size"] = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2.ZERO
	hud.update_target_diagnostics(d)


func _on_targeting_mode_changed(mode: PlayerController.Mode, target_info: Dictionary) -> void:
	for c in target_overlay_layer.get_children():
		c.queue_free()
	if mode == PlayerController.Mode.NORMAL:
		hud.set_selected_action(&"", &"")
		hud.hide_targeting_info()
		return
	if player_controller != null and player_controller.get_input_state() != null:
		var st_sel := player_controller.get_input_state()
		hud.set_selected_action(st_sel.selected_action_kind, st_sel.selected_action_id)

	var max_range := int(target_info.get("range", 4))
	var use_cheb := (player_controller != null and player_controller.get_input_state() != null and player_controller.get_input_state().selected_action_kind == &"weapon_art")
	for pos in visible_cells.keys():
		var d := GridService.chebyshev(player.grid_pos, pos) if use_cheb else GridService.manhattan(player.grid_pos, pos)
		if d > 0 and d <= max_range:
			var rect := ColorRect.new()
			rect.size = Vector2(TILE_SIZE, TILE_SIZE)
			rect.position = GridCoordinateService.grid_to_world_origin(pos)
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var is_los := grid.has_attack_geometry_clearance(player.grid_pos, pos) if use_cheb else grid.has_line_of_sight(player.grid_pos, pos, true)
			rect.color = Color(0.18, 0.72, 0.84, 0.14) if is_los else Color(0.65, 0.20, 0.20, 0.08)
			target_overlay_layer.add_child(rect)

	# Highlight all valid candidate targets clearly (single TargetingResolver source of truth)
	if player_controller != null and player_controller.action_controller != null and player_controller.get_input_state() != null:
		var st := player_controller.get_input_state()
		for vpos in player_controller.action_controller.get_valid_target_cells(st):
			var vrect := ReferenceRect.new()
			vrect.border_color = Color(0.28, 0.92, 0.78, 0.85)
			vrect.border_width = 1.0
			vrect.editor_only = false
			vrect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vrect.size = Vector2(TILE_SIZE, TILE_SIZE)
			vrect.position = GridCoordinateService.grid_to_world_origin(vpos)
			target_overlay_layer.add_child(vrect)

	var valid := bool(target_info.get("valid", false))
	var preview_cells: Array = target_info.get("preview_cells", [target_info.get("cell", player.grid_pos)])
	for pc in preview_cells:
		var pcell: Vector2i = pc
		if mode == PlayerController.Mode.TARGET_DASH:
			var drect := ColorRect.new()
			drect.size = Vector2(TILE_SIZE, TILE_SIZE)
			drect.position = GridCoordinateService.grid_to_world_origin(pcell)
			drect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			drect.color = Color(0.26, 0.88, 0.96, 0.30) if valid else Color(0.92, 0.28, 0.28, 0.28)
			target_overlay_layer.add_child(drect)
		var reticle := Sprite2D.new()
		reticle.texture = PixelSprites.get_sprite("target_valid" if valid else "target_invalid")
		reticle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		reticle.centered = false
		reticle.position = GridCoordinateService.grid_to_world_origin(pcell)
		target_overlay_layer.add_child(reticle)

	var rich_info := target_info.duplicate()
	var g_tick := turn_manager.global_tick if turn_manager != null else 0
	if player_controller != null and player_controller.get_input_state() != null:
		var st_f := player_controller.get_input_state()
		if st_f.selected_action_kind == &"weapon_art":
			var art := ContentRegistry.get_weapon_art(st_f.selected_action_id)
			if art != null:
				var fc := CombatForecastService.forecast_weapon_art(grid, player, enemies, art, st_f.selected_target_cell, st_f.selected_target_region, g_tick, visible_cells)
				rich_info["forecast"] = fc
				rich_info["precision_capable"] = art.precision_capable
				rich_info["selected_region"] = st_f.selected_target_region
				rich_info["precision_zones"] = []
				var targ_act := grid.get_actor_at(st_f.selected_target_cell) if grid != null else null
				if targ_act != null and not targ_act.is_player and not targ_act.is_dead:
					if st_f.selected_target_region != "" and targ_act.anatomy_state != null and not targ_act.anatomy_state.region_states.has(st_f.selected_target_region):
						st_f.selected_target_region = ""
						rich_info["selected_region"] = ""
					var rec_z := AnatomicalHitResolver.get_recommended_zone_for_intent(player, targ_act, art)
					rich_info["recommended_zone"] = rec_z
					var zlist: Array[Dictionary] = [{"id": "", "name": "Auto", "targetable": true}]
					for rinfo in InspectionService.get_selectable_regions(targ_act):
						var rid := String(rinfo["id"])
						var teval := AnatomicalHitResolver.evaluate_zone_targetability(player, targ_act, rid, art)
						zlist.append({
							"id": rid,
							"name": String(rinfo["name"]),
							"state": String(rinfo["state"]),
							"integrity": int(rinfo.get("integrity", 0)),
							"max_integrity": int(rinfo.get("max_integrity", 1)),
							"targetable": bool(teval.get("targetable", false)),
							"reason": String(teval.get("reason", "")),
							"pdiff": int(teval.get("precision_difficulty", 0)) + (0 if art.precision_capable else -5),
							"recommended": (String(rec_z.get("zone_id", "")) == rid),
							"rec_reason": String(rec_z.get("reason", "")) if String(rec_z.get("zone_id", "")) == rid else "",
						})
					rich_info["precision_zones"] = zlist
					if st_f.selected_target_region != "":
						TelegraphPresenter.add_precision_zone_marker(target_overlay_layer, targ_act, st_f.selected_target_region, TILE_SIZE, false)
					elif not rec_z.is_empty():
						TelegraphPresenter.add_precision_zone_marker(target_overlay_layer, targ_act, String(rec_z.get("zone_id", "")), TILE_SIZE, true)
		elif st_f.selected_action_kind == &"dash":
			rich_info["dash_forecast"] = CombatForecastService.forecast_dash(grid, player, enemies, st_f.preview_dir, g_tick, visible_cells)

	hud.show_targeting_info(rich_info)


func _on_inspect_requested(cell: Vector2i) -> void:
	for e in entities:
		if is_instance_valid(e):
			e.set_highlighted(false)

	if not _fullbright and not visible_cells.has(cell):
		hud.clear_inspect_panel()
		return

	var actor := grid.get_actor_at(cell)
	if actor != null and not actor.is_dead:
		CampaignState.complete_tutorial_step("tut_inspect")
		if not actor.is_player:
			var sp_id := String(actor.data.id)
			var known_tier := String(CampaignState.discovered_enemy_anatomy.get(sp_id, "uninspected"))
			var cur_tier := actor.anatomy_state.discovery_tier if actor.anatomy_state != null else "uninspected"
			var next_tier := "characterized" if (cur_tier == "observed" or known_tier in ["observed", "characterized", "studied"]) else "observed"
			InspectionService.advance_inspection(actor, next_tier)
			CampaignState.record_enemy_anatomy_discovery(sp_id, next_tier)
		_inspected_actor = actor
		_inspected_entity = null
		hud.show_inspect_actor(actor)
		var cap_actions: Array[Dictionary] = []
		if not actor.is_player and actor.data.capture_eligible:
			if actor.has_status("disabled") and GridService.manhattan(player.grid_pos, actor.grid_pos) <= 1:
				var cap_target := actor
				cap_actions.append({"label": "Contain (1t)", "callback": func() -> void:
					turn_manager.request_action({"type": "contain_target", "target_actor": cap_target})
				})
			elif int(CampaignState.run_capture_tools.get("field_stasis_net", 0)) > 0:
				cap_actions.append({"label": "Stasis Net", "callback": func() -> void:
					player_controller.enter_capture_tool(&"field_stasis_net")
				})
		hud.set_inspect_actions(cap_actions)
		_update_onboarding_prompt()
		return

	var ents := grid.get_entities_at(cell)
	if not ents.is_empty():
		CampaignState.complete_tutorial_step("tut_inspect")
		var ent := ents[0]
		_inspected_entity = ent
		_inspected_actor = null
		ent.set_highlighted(true)
		if ent is RemainsEntity:
			var info := remains_service.inspect_remains(ent as RemainsEntity)
			_show_remains_inspect_card(ent as RemainsEntity, info)
		else:
			hud.set_inspect_actions([])
			hud.show_inspect_entity(ent)
			if ent.data != null and ent.data.entity_type == &"door":
				var adjacent_rm := _find_adjacent_room_for_door(ent.state.origin_cell)
				if adjacent_rm != null:
					var assess_d := ZoneThreatService.assess_zone_for_player(adjacent_rm, player, CampaignState.run_rooms_visited)
					var miss_s := "Missing: " + "; ".join(assess_d["missing"]) if not (assess_d["missing"] as Array).is_empty() else "Prep covered"
					hud._inspect_desc.text += "\n\n[color=#e8bc52][b]BEYOND DOOR: %s (%s Threat · %s)[/b][/color]\nEnv: %s | %s" % [
						String(assess_d["zone_name"]), String(assess_d["threat_class"]), String(assess_d["confidence"]),
						(", ".join(assess_d["hazards"]) if not (assess_d["hazards"] as Array).is_empty() else "Nominal"), miss_s
					]
		_update_onboarding_prompt()
		return

	var haz := grid.get_hazard(cell)
	if haz != &"":
		var hdata := ContentRegistry.get_hazard(haz)
		if hdata != null:
			var eval_h := EnvironmentExposureService.evaluate_tile_threat_for_player(grid, hazard_system.env if hazard_system != null else null, cell, player)
			var hdesc := hdata.description
			for th in (eval_h.get("threats", []) as Array):
				hdesc += "\n%s [%s]: %s" % [String(th["label"]), String(th["severity"]), String(th["missing_note"])]
			hud.show_inspect_cell(hdata.display_name, hdesc, ["hazard", String(hdata.damage_type)])
			return

	if hazard_system.env != null:
		var cf := hazard_system.env.get_cell(cell)
		if cf != null and not cf.is_empty():
			var ftags: Array[String] = []
			var fdesc: Array[String] = []
			if cf.liquid_depth > 0:
				ftags.append("%s (d%d)" % [String(cf.liquid_id).capitalize(), cf.liquid_depth])
				var ldata := ContentRegistry.get_liquid(cf.liquid_id)
				if ldata != null: fdesc.append(ldata.description)
			for gid in cf.gases.keys():
				var gdens := int(cf.gases[gid].get("density", 1))
				ftags.append("%s (d%d)" % [String(gid).replace("_", " ").capitalize(), gdens])
				var gdata := ContentRegistry.get_gas(gid)
				if gdata != null: fdesc.append(gdata.description)
			if cf.fire_intensity > 0:
				ftags.append("Fire (i%d, %dt)" % [cf.fire_intensity, cf.fire_turns_remaining])
			if cf.temperature_level != 0:
				ftags.append("Temp %+d" % cf.temperature_level)
			if cf.surface_state != &"":
				ftags.append("%s (%dt)" % [String(cf.surface_state).capitalize(), cf.surface_turns_remaining])
			if cf.electric_charge_turns > 0:
				ftags.append("Electrified")
			var eval_c := EnvironmentExposureService.evaluate_tile_threat_for_player(grid, hazard_system.env, cell, player)
			for th_c in (eval_c.get("threats", []) as Array):
				fdesc.append("%s [%s]: %s" % [String(th_c["label"]), String(th_c["severity"]), String(th_c["missing_note"])])
			hud.show_inspect_cell("Active Cell Field", "\n".join(fdesc) if not fdesc.is_empty() else "Environmental field state.", ftags)
			return

	hud.clear_inspect_panel()


func _on_presentation_event(ev: PresentationEvent) -> void:
	if presentation_layer != null:
		presentation_layer.handle_event(ev)
	var line := EventLogPresenter.format_event(ev)
	if line != "":
		hud.add_log(line)
	if ev.event_type == &"body_region_hit":
		if ev.target_id == "player":
			hud.show_player_hit_feedback(ev)
		elif ev.source_id == "player":
			hud.show_enemy_hit_feedback(ev, _get_actor_by_id(ev.target_id))
	elif ev.event_type in [&"armour_deflected", &"attack_missed_or_blocked"]:
		hud.show_defence_feedback(ev)
	match ev.event_type:
		&"remains_created":
			_has_seen_remains = true
			_update_onboarding_prompt()
		&"remains_inspected":
			CampaignState.complete_tutorial_step("tut_inspect")
			_update_onboarding_prompt()
		&"sample_recovered", &"specimen_captured":
			CampaignState.complete_tutorial_step("tut_remains_recover")
			_update_onboarding_prompt()
		&"melee_performed", &"weapon_art_performed", &"projectile_fired":
			if ev.source_id == "player":
				CampaignState.complete_tutorial_step("tut_melee_target")
				_update_onboarding_prompt()


func _get_actor_by_id(actor_id: String) -> Actor:
	if player != null and player.entity_id == actor_id:
		return player
	for e in enemies:
		if is_instance_valid(e) and e.entity_id == actor_id:
			return e
	return null


func _update_onboarding_prompt() -> void:
	if hud == null:
		return
	if FeatureFlags.is_combat_first_mode():
		hud.set_onboarding_prompt("")
		return
	var enemy_nearby := false
	var in_entry := true
	if player != null and grid != null:
		var rm_cur := grid.get_room_at(player.grid_pos)
		in_entry = (rm_cur == null or rm_cur.role == &"entry")
		for e in _get_enemies():
			if is_instance_valid(e) and not e.is_dead and visible_cells.has(e.grid_pos):
				if CampaignState.is_tutorial_step_done("tut_move") or GridService.manhattan(player.grid_pos, e.grid_pos) <= 3:
					enemy_nearby = true
					break
	var tut := CampaignTutorial.get_dungeon_prompt(_has_seen_remains, enemy_nearby, in_entry)
	hud.set_onboarding_prompt(String(tut.get("text", "")) if bool(tut.get("active", false)) else "")


func _show_remains_inspect_card(rem: RemainsEntity, info: Dictionary) -> void:
	if rem == null or not is_instance_valid(rem):
		return
	hud.show_inspect_entity(rem)
	var obs := String(info.get("observation", ""))
	var meta: Dictionary = info.get("metadata", rem.remains_metadata)
	var extra_lines: Array[String] = []
	var preserved: Array = meta.get("preserved_organs", [])
	var damaged_regs: Array = meta.get("damaged_regions", [])
	var trait_names: Array = meta.get("trait_names", [])
	if not damaged_regs.is_empty():
		extra_lines.append("Damaged regions: %s" % ", ".join(damaged_regs))
	if not preserved.is_empty():
		extra_lines.append("Preserved organs: %s" % ", ".join(preserved.slice(0, 3)))
	if not trait_names.is_empty():
		extra_lines.append("Individual traits: %s" % ", ".join(trait_names))
	var world_r := WorldPersistenceService.get_world_state()
	var req_key := rem.corpse_id if rem.corpse_id != "" else rem.remains_id
	var active_req := RobotRetrievalService.get_active_request_for_remains(world_r, req_key)
	if not active_req.is_empty():
		extra_lines.append("[color=#74d8e8][b]Recovery Tag (%s):[/b] %s — %s[/color]" % [
			String(active_req.get("request_id", "")),
			String(active_req.get("status", "queued")).to_upper(),
			String(active_req.get("last_status_reason", "Queued"))
		])
	if obs != "" or not extra_lines.is_empty():
		hud._inspect_desc.text = (obs + "\n" + "\n".join(extra_lines)).strip_edges()
	var is_adj := GridService.manhattan(player.grid_pos, rem.state.origin_cell) <= 1
	var btns: Array[Dictionary] = []
	if is_adj:
		var opts: Array = info.get("options", [])
		for opt: RecoveryOptionData in opts:
			var cap_rem := rem
			var cap_opt_id := opt.id
			btns.append({
				"label": opt.display_name,
				"callback": func() -> void:
					turn_manager.request_action({"type": "interact", "entity": cap_rem, "verb": &"recover_sample", "option_id": String(cap_opt_id)})
			})
	if rem.integrity_state != &"unrecoverable" and not rem.whole_recovered:
		var cap_rem_tag := rem
		if active_req.is_empty():
			btns.append({
				"label": "Tag for Recovery",
				"callback": func() -> void:
					var w_ref := WorldPersistenceService.get_world_state()
					var tres := RobotRetrievalService.tag_remains_for_recovery(cap_rem_tag, w_ref)
					hud.add_log("[Retrieval] %s: %s" % [cap_rem_tag.get_display_name(), String(tres.get("reason", ""))])
					_show_remains_inspect_card(cap_rem_tag, remains_service.inspect_remains(cap_rem_tag))
			})
		else:
			var cap_req_id := String(active_req.get("request_id", ""))
			btns.append({
				"label": "Cancel Recovery Tag",
				"callback": func() -> void:
					var w_ref := WorldPersistenceService.get_world_state()
					RobotRetrievalService.cancel_request(w_ref, cap_req_id)
					hud.add_log("[Retrieval] Cancelled %s." % cap_req_id)
					_show_remains_inspect_card(cap_rem_tag, remains_service.inspect_remains(cap_rem_tag))
			})
	var snap := DefeatSnapshotService.get_snapshot_for_species_fallback(rem.species_name)
	if not snap.is_empty():
		var cap_snap := snap
		btns.append({
			"label": "Defeat Anatomy",
			"callback": func() -> void: hud.show_defeat_snapshot_inspector(cap_snap)
		})
	hud.set_inspect_actions(btns)


func _on_hud_interact_chosen(option: Dictionary) -> void:
	if String(option.get("type", "")) == "contain_target":
		turn_manager.request_action({"type": "contain_target", "target_actor": option["target_actor"]})
		return
	var req := {
		"type": "interact",
		"entity": option["entity"],
		"verb": option["verb"],
	}
	if option.has("option_id"):
		req["option_id"] = option["option_id"]
	turn_manager.request_action(req)


func _on_vendor_opened(_vendor: WorldEntity) -> void:
	hud.show_field_shop()


func _on_map_toggle() -> void:
	hud.toggle_map(active_rooms, _current_room_id())


func _on_entity_state_changed(_entity_id: String, _state: WorldEntityState) -> void:
	refresh_visibility()
	if is_instance_valid(_inspected_entity):
		if _inspected_entity is RemainsEntity:
			_show_remains_inspect_card(_inspected_entity as RemainsEntity, remains_service.inspect_remains(_inspected_entity as RemainsEntity))
		else:
			hud.show_inspect_entity(_inspected_entity)
	hud.refresh_all(player, turn_manager.turn_index, _current_room_name())


func _on_prop_destroyed(_entity_id: String, _pos: Vector2i) -> void:
	if is_instance_valid(_inspected_entity) and _inspected_entity.state.entity_id == _entity_id:
		_inspected_entity = null
		hud.clear_inspect_panel()
	refresh_visibility()
	refresh_telegraphs()
	hud.refresh_all(player, turn_manager.turn_index, _current_room_name())


func _on_actor_health_changed(actor_id: String, _old_hp: int, _new_hp: int) -> void:
	if is_instance_valid(_inspected_actor) and _inspected_actor.entity_id == actor_id:
		hud.show_inspect_actor(_inspected_actor)
	hud.refresh_all(player, turn_manager.turn_index, _current_room_name())


func _on_actor_defeated(actor_id: String, _killer_id: String, _drops: Array[Dictionary]) -> void:
	if _killer_id == "player":
		var exp_xp := 20
		for en in enemies:
			if is_instance_valid(en) and en.entity_id == actor_id and en.data != null:
				exp_xp = 65 if en.data.is_boss else (24 if en.max_hp >= 75 else 15)
				break
		if bool(CampaignState.award_xp(exp_xp).get("leveled_up", false)):
			hud.add_log("Experience gained (+%d XP). Level Up! Press [B] to allocate an Attribute Point." % exp_xp)
	if is_instance_valid(_inspected_actor) and _inspected_actor.entity_id == actor_id:
		_inspected_actor = null
		hud.clear_inspect_panel()


func _on_boss_defeated(_boss_id: String) -> void:
	if is_instance_valid(extraction_door):
		extraction_door.state.is_open = true
		extraction_door.update_visual()
	CampaignState.award_xp(40)
	hud.add_log("The Rooted Custodian collapses! South Extraction Lift is now UNLOCKED.")
	SceneRouter.show_toast("Boss Defeated! Collect Archive Tablet and use Extraction Lift.")


var _notified_incident_rooms: Dictionary = {}


func _apply_facility_incident() -> void:
	_notified_incident_rooms.clear()
	var inc_id := String(CampaignState.run_manifest.get("incident_id", "incident_routine_operations"))
	if inc_id == "" or inc_id == "incident_routine_operations":
		return
	var affected: Array = CampaignState.run_manifest.get("incident_affected_roles", [])
	for role_v in affected:
		var rrole := StringName(role_v)
		var target_room: RoomData = null
		for r in active_rooms:
			if r.role == rrole:
				target_room = r
				break
		if target_room == null:
			continue
		match inc_id:
			"incident_spore_bloom":
				if hazard_system.env != null:
					for ent in entities:
						if ent.data.id == &"spore_vent" and grid.get_room_at(ent.state.origin_cell) == target_room:
							hazard_system.env.spawn_gas_burst(ent.state.origin_cell, &"spore_cloud", 1, 2, ent.state.entity_id)
							break
			"incident_power_fluctuation":
				var extra_haz: Array[Vector2i] = []
				var mid := target_room.grid_origin + Vector2i(target_room.room_size.x / 2, target_room.room_size.y / 2)
				for off: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
					var wp: Vector2i = mid + off
					if grid.is_terrain_and_props_walkable(wp) and wp != player.grid_pos:
						extra_haz.append(wp)
				if not extra_haz.is_empty():
					hazard_system.register_electrical_cells(extra_haz)
			"incident_coolant_leak":
				if hazard_system.env != null:
					var seed_pos := target_room.grid_origin + Vector2i(3, 3)
					for ent in entities:
						if ent.data.id == &"coolant_pipe" and grid.get_room_at(ent.state.origin_cell) == target_room:
							seed_pos = ent.state.origin_cell
							break
					for off: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
						var wp: Vector2i = seed_pos + off
						if grid.is_terrain_and_props_walkable(wp) and wp != player.grid_pos:
							hazard_system.env.spawn_liquid(wp, &"coolant", 2, "incident_coolant")
			"incident_volatile_vapour":
				if hazard_system.env != null:
					var seed_pos := target_room.grid_origin + Vector2i(target_room.room_size.x / 2, target_room.room_size.y / 2)
					for off: Vector2i in [Vector2i(0, 0), Vector2i(1, 0)]:
						var wp: Vector2i = seed_pos + off
						if grid.is_terrain_and_props_walkable(wp) and wp != player.grid_pos:
							hazard_system.env.spawn_gas_burst(wp, &"volatile_vapour", 1, 2, "incident_vapour")
			"incident_security_lockdown":
				for ent in entities:
					if ent.data.entity_type == &"door" and grid.get_room_at(ent.state.origin_cell) == target_room:
						ent.state.is_open = false
						ent.update_visual()


func _on_interaction_resolved(target: WorldEntity, verb: StringName) -> void:
	if target == null or not is_instance_valid(target):
		return
	CampaignState.complete_tutorial_step("tut_move")
	CampaignState.complete_tutorial_step("tut_inspect")
	var rm := grid.get_room_at(target.state.origin_cell)
	var rrole := String(rm.role) if rm != null else ""
	CampaignState.record_interaction_for_order(target.state.entity_id, String(target.data.id), String(verb), rrole)
	if verb == &"disable" and target.data.id == &"spore_vent":
		CampaignState.record_highlight("Shut down a hazardous Spore Vent")
	_update_onboarding_prompt()


func _on_turn_completed(t_idx: int) -> void:
	_center_camera(true)
	if t_idx >= 1:
		CampaignState.complete_tutorial_step("tut_move")
	if player != null:
		var rm := grid.get_room_at(player.grid_pos)
		if rm != null:
			var rstr_id := String(rm.id)
			if CampaignState.persistent_world_enabled and WorldPersistenceService.PERSISTENT_ANNEX_ROOM_ORDER.has(rstr_id) and rstr_id != _last_entered_room_id:
				if _last_entered_room_id != "":
					WorldPersistenceService.set_room_active(_last_entered_room_id, false)
				_last_entered_room_id = rstr_id
				WorldPersistenceService.set_room_active(rstr_id, true)
				var assess_r := ZoneThreatService.assess_zone_for_player(rm, player, CampaignState.run_rooms_visited)
				hud.add_log(ZoneThreatService.format_assessment_log(assess_r))
				var cues := WorldPersistenceService.mark_room_visited(rstr_id)
				for cq in cues:
					hud.add_log("[Ecosystem] %s: %s" % [rm.display_name, cq])
			var rrole := String(rm.role)
			if rm.is_optional_room and not CampaignState.run_optional_rooms_entered.has(rrole):
				CampaignState.run_optional_rooms_entered.append(rrole)
				CampaignState.record_highlight("Entered optional room: %s" % rm.display_name)
			if CampaignState.run_selected_branch == "":
				if rm.role in [&"incubation", &"greenhouse"]:
					CampaignState.run_selected_branch = "Biological Route"
					hud.add_log("Branch committed: Biological Route (fungal specimens & spore hazards).")
				elif rm.role in [&"maintenance", &"armory"]:
					CampaignState.run_selected_branch = "Mechanical Route"
					hud.add_log("Branch committed: Mechanical Route (salvage & security hardware).")
			var affected: Array = CampaignState.run_manifest.get("incident_affected_roles", [])
			if affected.has(rrole) and not _notified_incident_rooms.has(rrole):
				_notified_incident_rooms[rrole] = true
				var inc := ContentRegistry.get_incident(StringName(String(CampaignState.run_manifest.get("incident_id", ""))))
				if inc != null and inc.room_event_notice != "":
					hud.add_log(inc.room_event_notice)
	if is_instance_valid(_inspected_actor) and not _inspected_actor.is_dead:
		hud.show_inspect_actor(_inspected_actor)
	sync_persistent_world_state()
	refresh_telegraphs()
	hud.refresh_all(player, t_idx, _current_room_name())
	_update_onboarding_prompt()


func _on_action_resolved(result: Dictionary) -> void:
	_center_camera(true)
	if player != null and player.stamina != null:
		CampaignState.run_player_stamina = player.stamina.current_stamina
	var atype := String(result.get("action_type", ""))
	if atype in ["weapon_art", "bump_attack", "melee_action"]:
		CampaignState.complete_tutorial_step("tut_melee_target")
	elif atype == "interact":
		var v := String(result.get("verb", ""))
		if v in ["recover_sample", "carry_cargo"]:
			CampaignState.complete_tutorial_step("tut_remains_recover")
	if player_controller != null and bool(result.get("valid", false)) and int(result.get("turn_cost", 0)) > 0:
		player_controller.exit_targeting()
	hud.refresh_all(player, turn_manager.turn_index, _current_room_name())
	_update_onboarding_prompt()


func _on_run_ended(outcome: String) -> void:
	if player_controller != null:
		player_controller.notify_run_ended()
	sync_persistent_world_state()
	if CampaignState.persistent_world_enabled:
		var w := WorldPersistenceService.get_world_state()
		w["active_room_ids"] = []
	if player != null and player.anatomy_state != null:
		CampaignState.player_anatomy_dict = player.anatomy_state.to_dict()
	var summary := CampaignState.complete_expedition(outcome == "extracted", outcome == "died")
	SceneRouter.show_expedition_summary(summary)


func _center_camera(smooth: bool) -> void:
	if player == null or camera == null:
		return
	var target := Vector2(player.grid_pos * TILE_SIZE) + Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5)
	var reduced := bool(CampaignState.settings.get("reduced_animation", false))
	if not smooth or reduced:
		camera.position = target
		return
	var tw := create_tween()
	tw.tween_property(camera, "position", target, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _current_room_name() -> String:
	if player == null:
		return "The Mycelium Annex"
	var room := grid.get_room_at(player.grid_pos)
	return room.display_name if room != null else "Connecting Corridor"


func _current_room_id() -> String:
	if player == null:
		return ""
	var room := grid.get_room_at(player.grid_pos)
	return String(room.id) if room != null else ""


func _find_adjacent_room_for_door(door_cell: Vector2i) -> RoomData:
	var cur_rm := grid.get_room_at(player.grid_pos) if player != null else null
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nrm := grid.get_room_at(door_cell + d)
		if nrm != null and nrm != cur_rm:
			return nrm
	return cur_rm


func _pick_floor_tile(floor_theme: StringName, wp: Vector2i) -> Vector2i:
	var h := absi(wp.x * 17 + wp.y * 31) % 7
	match floor_theme:
		&"slate":
			return Vector2i(1, 0) if h == 0 else Vector2i(0, 0)
		&"industrial":
			return Vector2i(3, 0) if (wp.x + wp.y) % 2 == 0 else Vector2i(2, 0)
		&"moss":
			return Vector2i(4, 0) if h < 3 else Vector2i(5, 0)
		&"purple":
			return Vector2i(6, 0)
		&"arcane":
			return Vector2i(7, 0) if (wp.x + wp.y) % 2 == 0 else Vector2i(6, 0)
		_:
			return Vector2i(0, 0)


func _pick_wall_tile(wall_style: StringName, wp: Vector2i) -> Vector2i:
	match wall_style:
		&"lab_gray":
			return Vector2i(0, 1)
		&"lab_cyan":
			return Vector2i(1, 1)
		&"rust":
			return Vector2i(2, 1)
		&"ochre":
			return Vector2i(3, 1)
		&"vent_ochre":
			return Vector2i(7, 1) if (wp.x % 4 == 0) else Vector2i(3, 1)
		&"moss_green":
			return Vector2i(4, 1)
		&"purple_brick":
			return Vector2i(5, 1)
		&"purple_stone":
			return Vector2i(6, 1)
		&"central_mix":
			return Vector2i(1, 1) if (wp.x + wp.y) % 2 == 0 else Vector2i(5, 1)
		_:
			return Vector2i(0, 1)


func _decorate_room(room: RoomData, floor_map: Dictionary) -> void:
	var ox := room.grid_origin.x
	var oy := room.grid_origin.y
	match room.role:
		&"entry":
			for x in range(ox + 2, ox + 5):
				if floor_map.has(Vector2i(x, oy + 5)):
					decal_layer.set_cell(Vector2i(x, oy + 5), 0, Vector2i(4, 2))
		&"storage":
			for dy in range(2):
				for dx in range(2):
					var p := Vector2i(ox + 2 + dx, oy + 2 + dy)
					if floor_map.has(p):
						decal_layer.set_cell(p, 0, Vector2i(0, 2))
		&"incubation", &"greenhouse":
			for off in [Vector2i(2, 2), Vector2i(8, 7), Vector2i(12, 3)]:
				var p: Vector2i = room.grid_origin + (off as Vector2i)
				if floor_map.has(p):
					decal_layer.set_cell(p, 0, Vector2i(5, 2))
		&"generator":
			for x in range(ox + 3, ox + 9):
				var p := Vector2i(x, oy + 2)
				if floor_map.has(p):
					decal_layer.set_cell(p, 0, Vector2i(1, 2))
			if floor_map.has(Vector2i(ox + 6, oy + 6)):
				decal_layer.set_cell(Vector2i(ox + 6, oy + 6), 0, Vector2i(6, 2))
		&"shop":
			for x in range(ox + 4, ox + 8):
				if floor_map.has(Vector2i(x, oy + 4)):
					decal_layer.set_cell(Vector2i(x, oy + 4), 0, Vector2i(4, 2))
			decor_layer.set_cell(Vector2i(ox + 2, oy + 1), 0, Vector2i(2, 3))
			decor_layer.set_cell(Vector2i(ox + 9, oy + 1), 0, Vector2i(2, 3))
		&"central":
			decor_layer.set_cell(Vector2i(ox + 7, oy + 1), 0, Vector2i(2, 3))
			decor_layer.set_cell(Vector2i(ox + 11, oy + 1), 0, Vector2i(2, 3))
			for x in range(ox + 7, ox + 12):
				if floor_map.has(Vector2i(x, oy + 7)):
					decal_layer.set_cell(Vector2i(x, oy + 7), 0, Vector2i(7, 2))
