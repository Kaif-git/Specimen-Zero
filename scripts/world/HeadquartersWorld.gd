class_name HeadquartersWorld
extends Node2D

const TILE_SIZE := 16
const MAP_W := 35
const MAP_H := 21
const MVP_TILESET := preload("res://resources/mvp_tileset.tres")

signal station_interacted(station_idx: int, subtab_idx: int, station_data: Dictionary)
signal area_entered(area_name: String)

var floor_layer: TileMapLayer
var wall_layer: TileMapLayer
var prop_root: Node2D
var player_sprite: Sprite2D
var camera: Camera2D
var highlight_rect: ReferenceRect

var walkable_cells: Dictionary = {} # Vector2i -> String (facility room name)
var stations: Array[Dictionary] = [] # {"id", "facility", "name", "prompt", "sprite_id", "pos", "station", "subtab", "req_project", "node", "label"}
var player_cell: Vector2i = Vector2i(16, 11)
var input_blocked: bool = false
var visited_facilities: Dictionary = {"Central Operations": true}
var _move_cooldown: float = 0.0
var _hud_prompt_lbl: Label
var _hud_room_lbl: Label
var _hud_hint_lbl: Label
var _hud_skip_tut_btn: Button
var _quick_nav_row: HBoxContainer
var _ui_layer: CanvasLayer


func _ready() -> void:
	_build_layers()
	_build_hq_map()
	_build_stations()
	_build_player()
	_build_hq_world_hud()
	_refresh_station_visuals()
	_update_proximity_prompt()
	CampaignState.campaign_changed.connect(_refresh_station_visuals)


func _build_layers() -> void:
	floor_layer = TileMapLayer.new()
	floor_layer.tile_set = MVP_TILESET
	floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(floor_layer)

	wall_layer = TileMapLayer.new()
	wall_layer.tile_set = MVP_TILESET
	wall_layer.z_index = 1
	wall_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(wall_layer)

	prop_root = Node2D.new()
	prop_root.z_index = 2
	add_child(prop_root)

	highlight_rect = ReferenceRect.new()
	highlight_rect.border_color = UIThemeHelper.COL_ACCENT_CYAN
	highlight_rect.border_width = 1.5
	highlight_rect.editor_only = false
	highlight_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	highlight_rect.size = Vector2(TILE_SIZE, TILE_SIZE)
	highlight_rect.visible = false
	highlight_rect.z_index = 4
	add_child(highlight_rect)

	camera = Camera2D.new()
	camera.zoom = Vector2(2.2, 2.2)
	add_child(camera)


func _carve_room(rx: int, ry: int, rw: int, rh: int, area_name: String, floor_tile: Vector2i) -> void:
	for y in range(ry, ry + rh):
		for x in range(rx, rx + rw):
			var p := Vector2i(x, y)
			walkable_cells[p] = area_name
			floor_layer.set_cell(p, 0, floor_tile)


func _build_hq_map() -> void:
	walkable_cells.clear()
	floor_layer.clear()
	wall_layer.clear()

	# 1. Central Operations (hub)
	_carve_room(11, 7, 12, 8, "Central Operations", Vector2i(0, 0))
	# 2. Gym (north)
	_carve_room(12, 1, 10, 5, "Gym", Vector2i(2, 0))
	_carve_room(16, 6, 2, 1, "Central Operations", Vector2i(0, 0)) # North archway
	# 3. Laboratory + Recovery Bay (northwest)
	_carve_room(2, 2, 8, 9, "Laboratory", Vector2i(1, 0))
	_carve_room(10, 8, 1, 2, "Laboratory", Vector2i(0, 0)) # West archway
	# 4. Augmentation Rack (southwest)
	_carve_room(2, 12, 8, 7, "Augmentation Rack", Vector2i(6, 0))
	_carve_room(5, 11, 2, 1, "Augmentation Rack", Vector2i(0, 0)) # Lab <-> Augment door
	_carve_room(10, 13, 1, 1, "Augmentation Rack", Vector2i(0, 0)) # Ops <-> Augment door
	# 5. Library (northeast)
	_carve_room(24, 2, 9, 8, "Library", Vector2i(7, 0))
	_carve_room(23, 8, 1, 2, "Library", Vector2i(0, 0)) # Ops <-> Library door
	# 6. Armory (southeast)
	_carve_room(24, 11, 9, 8, "Armory", Vector2i(3, 0))
	_carve_room(23, 12, 1, 2, "Armory", Vector2i(0, 0)) # Ops <-> Armory door

	# Build surrounding walls
	for y in range(0, MAP_H):
		for x in range(0, MAP_W):
			var p := Vector2i(x, y)
			if walkable_cells.has(p):
				continue
			var touches := false
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					if walkable_cells.has(p + Vector2i(dx, dy)):
						touches = true
						break
				if touches:
					break
			if touches:
				wall_layer.set_cell(p, 0, Vector2i(1, 1))


func _build_stations() -> void:
	for c in prop_root.get_children():
		c.queue_free()
	stations = [
		# Central Operations
		{"id": "expedition_board", "facility": "Central Operations", "name": "Expedition Board", "prompt": "Prepare & Descend", "sprite_id": "hq_expedition_board", "pos": Vector2i(16, 8), "station": Headquarters.Station.PREPARE_EXPEDITION, "subtab": 0, "req_project": ""},
		{"id": "exit_gate", "facility": "Central Operations", "name": "Annex Descent Gate", "prompt": "Launch Expedition", "sprite_id": "hq_exit_gate", "pos": Vector2i(16, 14), "station": Headquarters.Station.PREPARE_EXPEDITION, "subtab": 0, "req_project": ""},
		{"id": "project_board", "facility": "Central Operations", "name": "Project Board", "prompt": "Fund HQ Projects", "sprite_id": "hq_project_board", "pos": Vector2i(13, 8), "station": Headquarters.Station.PROJECT_BOARD, "subtab": 0, "req_project": ""},
		{"id": "archive_terminal", "facility": "Central Operations", "name": "Operations & Archive Terminal", "prompt": "View Profile & Archive", "sprite_id": "terminal", "pos": Vector2i(20, 8), "station": Headquarters.Station.HUB, "subtab": 0, "req_project": ""},
		# Laboratory & Recovery Bay
		{"id": "lab_analyzer", "facility": "Laboratory", "name": "Specimen Analyzer", "prompt": "Survey & Characterize", "sprite_id": "hq_lab_analyzer", "pos": Vector2i(3, 3), "station": Headquarters.Station.LABORATORY, "subtab": Headquarters.LabTab.ANALYSIS, "req_project": ""},
		{"id": "lab_mixing", "facility": "Laboratory", "name": "Synthesis & Experiment Bench", "prompt": "Run Experiments & Craft", "sprite_id": "hq_lab_mixing", "pos": Vector2i(6, 3), "station": Headquarters.Station.LABORATORY, "subtab": Headquarters.LabTab.BENCH, "req_project": ""},
		{"id": "lab_recovery", "facility": "Laboratory", "name": "Recovery & Containment Bay", "prompt": "Process Field Cargo & Captives", "sprite_id": "hq_lab_recovery", "pos": Vector2i(3, 7), "station": Headquarters.Station.LABORATORY, "subtab": Headquarters.LabTab.RECOVERY_BAY, "req_project": ""},
		{"id": "lab_catalogue", "facility": "Laboratory", "name": "Specimen Catalogue", "prompt": "Browse Catalogue & Notebook", "sprite_id": "cabinet_specimen", "pos": Vector2i(8, 5), "station": Headquarters.Station.LABORATORY, "subtab": Headquarters.LabTab.CATALOGUE, "req_project": ""},
		# Augmentation Rack
		{"id": "augment_rack", "facility": "Augmentation Rack", "name": "Augmentation Fitting Rig", "prompt": "Equip Modules & Mutations", "sprite_id": "hq_augment_rack", "pos": Vector2i(4, 15), "station": Headquarters.Station.AUGMENT_RACK, "subtab": 0, "req_project": ""},
		# Medical & Conditioning Bay (replaces former Gym)
		{"id": "medical_bay", "facility": "Medical Bay", "name": "Medical & Conditioning Bay", "prompt": "Treat Anatomy & Attributes", "sprite_id": "hq_gym_apparatus", "pos": Vector2i(16, 2), "station": Headquarters.Station.MEDICAL, "subtab": 0, "req_project": ""},
		# Library
		{"id": "library_shelf", "facility": "Library", "name": "Library Shelves", "prompt": "Read Notes & Research Logs", "sprite_id": "hq_library_shelf", "pos": Vector2i(26, 3), "station": Headquarters.Station.LIBRARY, "subtab": 0, "req_project": ""},
		{"id": "library_tablet", "facility": "Library", "name": "Archive Tablet Study Stand", "prompt": "Study Archive Tablet", "sprite_id": "hq_library_tablet", "pos": Vector2i(30, 5), "station": Headquarters.Station.LIBRARY, "subtab": 0, "req_project": ""},
		# Armory
		{"id": "armory_rack", "facility": "Armory", "name": "Armory Weapons & Gear Rack", "prompt": "Weapons, Shields & Protection", "sprite_id": "hq_armory_rack", "pos": Vector2i(26, 15), "station": Headquarters.Station.ARMORY, "subtab": Headquarters.ArmoryTab.STOCK, "req_project": ""},
		{"id": "armory_sparring", "facility": "Armory", "name": "Armory Sparring Rack", "prompt": "Weapon Mastery Drills", "sprite_id": "hq_armory_press", "pos": Vector2i(30, 15), "station": Headquarters.Station.ARMORY, "subtab": Headquarters.ArmoryTab.SPARRING, "req_project": "armory_sparring_rack"},
	]

	for st in stations:
		var holder := Node2D.new()
		holder.position = Vector2((st["pos"] as Vector2i) * TILE_SIZE)
		var spr := Sprite2D.new()
		spr.texture = AssetRegistry.resolve_texture(String(st["sprite_id"]))
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = false
		holder.add_child(spr)
		prop_root.add_child(holder)
		st["node"] = holder
		st["sprite"] = spr


func _refresh_station_visuals() -> void:
	for st in stations:
		var spr: Sprite2D = st.get("sprite", null)
		if not is_instance_valid(spr):
			continue
		var req := String(st.get("req_project", ""))
		if req != "" and not CampaignState.has_hq_project(req):
			spr.modulate = Color(0.45, 0.48, 0.54, 0.72) # Covered / inactive until unlocked
		else:
			spr.modulate = Color.WHITE
	if is_instance_valid(_quick_nav_row):
		_rebuild_quick_nav()


func _build_player() -> void:
	player_sprite = Sprite2D.new()
	player_sprite.texture = AssetRegistry.resolve_texture("player")
	player_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player_sprite.centered = false
	player_sprite.z_index = 5
	add_child(player_sprite)
	_sync_player_visual(false)


func _sync_player_visual(smooth: bool = true) -> void:
	var target := Vector2(player_cell * TILE_SIZE)
	var cam_target := target + Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5)
	if not smooth or bool(CampaignState.settings.get("reduced_animation", false)):
		player_sprite.position = target
		camera.position = cam_target
	else:
		var tw := create_tween()
		tw.tween_property(player_sprite, "position", target, 0.08)
		var ctw := create_tween()
		ctw.tween_property(camera, "position", cam_target, 0.10)


func _build_hq_world_hud() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 6
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIThemeHelper.build_theme()
	_ui_layer.add_child(root)

	# Bottom-Center Interaction Prompt & Quick Travel (after area discovery)
	var bot := PanelContainer.new()
	bot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bot.offset_left = -290
	bot.offset_right = 290
	bot.offset_top = -82
	bot.offset_bottom = -10
	root.add_child(bot)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	bot.add_child(vbox)

	var top_line := HBoxContainer.new()
	vbox.add_child(top_line)
	_hud_room_lbl = Label.new()
	_hud_room_lbl.text = "HEADQUARTERS — Central Operations"
	_hud_room_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_room_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	top_line.add_child(_hud_room_lbl)

	_hud_prompt_lbl = Label.new()
	_hud_prompt_lbl.text = "WASD: Walk | [E]: Interact"
	_hud_prompt_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	top_line.add_child(_hud_prompt_lbl)

	_hud_skip_tut_btn = Button.new()
	_hud_skip_tut_btn.text = "Skip Guide"
	_hud_skip_tut_btn.focus_mode = Control.FOCUS_NONE
	_hud_skip_tut_btn.visible = false
	_hud_skip_tut_btn.pressed.connect(func() -> void:
		CampaignTutorial.skip_all()
		_update_proximity_prompt()
	)
	top_line.add_child(_hud_skip_tut_btn)

	_hud_hint_lbl = Label.new()
	_hud_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_hint_lbl.add_theme_font_size_override("font_size", 10)
	_hud_hint_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
	vbox.add_child(_hud_hint_lbl)

	_quick_nav_row = HBoxContainer.new()
	_quick_nav_row.add_theme_constant_override("separation", 4)
	vbox.add_child(_quick_nav_row)
	_rebuild_quick_nav()


func _rebuild_quick_nav() -> void:
	if not is_instance_valid(_quick_nav_row):
		return
	for c in _quick_nav_row.get_children():
		c.queue_free()
	var area_anchors := {
		"Central Operations": Vector2i(16, 11),
		"Laboratory": Vector2i(6, 5),
		"Gym": Vector2i(16, 3),
		"Library": Vector2i(28, 6),
		"Armory": Vector2i(28, 15),
		"Augmentation Rack": Vector2i(6, 15),
	}
	for aname in ["Central Operations", "Laboratory", "Gym", "Library", "Armory", "Augmentation Rack"]:
		if not visited_facilities.has(aname):
			continue
		var b := Button.new()
		b.text = aname.replace("Central Operations", "Ops").replace("Augmentation Rack", "Augment")
		b.focus_mode = Control.FOCUS_NONE
		var dest: Vector2i = area_anchors[aname]
		var cap_name: String = aname
		b.pressed.connect(func() -> void:
			if not input_blocked:
				_move_to_cell(dest)
				_hud_room_lbl.text = "HEADQUARTERS — %s" % cap_name
		)
		_quick_nav_row.add_child(b)


func _process(delta: float) -> void:
	if input_blocked:
		return
	if _move_cooldown > 0.0:
		_move_cooldown -= delta
		return
	var dir := Vector2i.ZERO
	if Input.is_action_pressed("move_up"): dir = Vector2i(0, -1)
	elif Input.is_action_pressed("move_down"): dir = Vector2i(0, 1)
	elif Input.is_action_pressed("move_left"): dir = Vector2i(-1, 0)
	elif Input.is_action_pressed("move_right"): dir = Vector2i(1, 0)
	if dir != Vector2i.ZERO:
		_try_step(dir)
		_move_cooldown = 0.12


func _unhandled_input(event: InputEvent) -> void:
	if input_blocked:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.is_action_pressed("interact"):
			var near := _get_nearest_station()
			if not near.is_empty():
				_activate_station(near)
			return
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := Vector2i(floori(get_global_mouse_position().x / float(TILE_SIZE)), floori(get_global_mouse_position().y / float(TILE_SIZE)))
		for st in stations:
			if st["pos"] == cell and GridService.manhattan(player_cell, cell) <= 2:
				_activate_station(st)
				return


func _try_step(dir: Vector2i) -> void:
	var nxt := player_cell + dir
	if not walkable_cells.has(nxt):
		return
	for st in stations:
		if st["pos"] == nxt:
			return
	_move_to_cell(nxt)


func _move_to_cell(dest: Vector2i) -> void:
	player_cell = dest
	_sync_player_visual(true)
	var area := String(walkable_cells.get(player_cell, "Central Operations"))
	if not visited_facilities.has(area):
		visited_facilities[area] = true
		_rebuild_quick_nav()
		area_entered.emit(area)
	if is_instance_valid(_hud_room_lbl):
		_hud_room_lbl.text = "HEADQUARTERS — %s" % area
	_update_proximity_prompt()


func _get_nearest_station() -> Dictionary:
	var best: Dictionary = {}
	var best_d := 999
	for st in stations:
		var d := GridService.manhattan(player_cell, st["pos"] as Vector2i)
		if d <= 1 and d < best_d:
			best_d = d
			best = st
	return best


func set_world_hud_visible(vis: bool) -> void:
	if is_instance_valid(_ui_layer):
		_ui_layer.visible = vis


func _update_proximity_prompt() -> void:
	var tut := CampaignTutorial.get_hq_prompt(-1, -1)
	if is_instance_valid(_hud_skip_tut_btn):
		_hud_skip_tut_btn.visible = bool(tut.get("active", false))
	var st := _get_nearest_station()
	if st.is_empty():
		highlight_rect.visible = false
		if is_instance_valid(_hud_prompt_lbl):
			_hud_prompt_lbl.text = "WASD: Walk | [E]: Interact"
		if is_instance_valid(_hud_hint_lbl):
			if bool(tut.get("active", false)):
				_hud_hint_lbl.text = "%s: %s" % [String(tut.get("title", "STARTER GUIDE")), String(tut.get("hint", ""))]
				_hud_hint_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
			elif not CampaignState.hq_pending_recovery.is_empty():
				_hud_hint_lbl.text = "Recovery Bay (West Lab): %d field cargo item(s) ready for processing." % CampaignState.hq_pending_recovery.size()
				_hud_hint_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
			else:
				_hud_hint_lbl.text = "Walk to Lab (W), Gym (N), Library (NE), Armory (SE), Augment (SW), or Exit Gate (S)."
				_hud_hint_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
	else:
		highlight_rect.position = Vector2((st["pos"] as Vector2i) * TILE_SIZE)
		highlight_rect.visible = true
		var req := String(st.get("req_project", ""))
		if req != "" and not CampaignState.has_hq_project(req):
			_hud_prompt_lbl.text = "%s (Locked — Requires Project)" % String(st["name"])
		else:
			_hud_prompt_lbl.text = "[E] %s — %s" % [String(st["name"]), String(st["prompt"])]


func _activate_station(st: Dictionary) -> void:
	var req := String(st.get("req_project", ""))
	if req != "" and not CampaignState.has_hq_project(req):
		SceneRouter.show_toast("%s requires unlocking its Project at the Project Board." % String(st["name"]))
		return
	var st_enum := int(st["station"])
	if st_enum == Headquarters.Station.PREPARE_EXPEDITION:
		CampaignState.complete_tutorial_step("hq_arrival")
	elif st_enum == Headquarters.Station.ARMORY:
		CampaignState.complete_tutorial_step("tut_hq_armory")
	elif st_enum == Headquarters.Station.MEDICAL:
		CampaignState.complete_tutorial_step("tut_hq_medical")
	elif st_enum == Headquarters.Station.LABORATORY:
		CampaignState.complete_tutorial_step("tut_hq_lab")
		if CampaignState.expeditions_completed > 0 and CampaignState.get_total_samples() == 0:
			CampaignState.complete_tutorial_step("tut_hq_survey_analyze")
	elif st_enum in [Headquarters.Station.PROJECT_BOARD, Headquarters.Station.AUGMENT_RACK, Headquarters.Station.LIBRARY]:
		if CampaignState.expeditions_completed > 0 and CampaignState.is_tutorial_step_done("tut_hq_invention"):
			CampaignState.complete_tutorial_step("tut_hq_unlocks")
	_update_proximity_prompt()
	station_interacted.emit(st_enum, int(st["subtab"]), st)
