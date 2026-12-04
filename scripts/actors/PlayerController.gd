class_name PlayerController
extends Node

enum Mode {
	NORMAL,
	TARGET_WEAPON_ART,
	TARGET_CONSUMABLE,
	TARGET_CAPTURE,
	TARGET_DASH,
}

signal mode_changed(mode: Mode, target_info: Dictionary)
signal input_mode_changed(state: PlayerInputState, target_info: Dictionary)
signal inspect_requested(target_cell: Vector2i)
signal inspect_closed
signal interact_menu_requested(options: Array[Dictionary])
signal inventory_toggle_requested
signal map_toggle_requested
signal body_inspector_requested
signal pause_menu_requested
signal controls_reference_requested
signal run_mode_changed(enabled: bool)
signal target_diag_toggle_requested
signal cursor_diagnostics_updated(diag: Dictionary)

var mode: Mode = Mode.NORMAL
var active_weapon_art_id: StringName = &""
var active_consumable_id: StringName = &""
var selected_target_cell: Vector2i = Vector2i(-999, -999)
var selected_target_region: String = ""
var modal_open: bool = false:
	set(value):
		modal_open = value
		if input_router != null:
			input_router.set_modal_open(value)

var grid: GridService
var turn_manager: TurnManager
var player: Actor
var visible_cells_ref: Dictionary = {}

var input_router: PlayerInputRouter
var action_controller: CombatActionController


func setup(p_grid: GridService, p_turn: TurnManager, p_player: Actor) -> void:
	grid = p_grid
	turn_manager = p_turn
	player = p_player
	mode = Mode.NORMAL
	modal_open = false

	if action_controller == null:
		action_controller = CombatActionController.new()
		action_controller.name = "CombatActionController"
		add_child(action_controller)
	action_controller.setup(grid, turn_manager, player)

	if input_router == null:
		input_router = PlayerInputRouter.new()
		input_router.name = "PlayerInputRouter"
		add_child(input_router)
		input_router.input_mode_changed.connect(_on_router_mode_changed)
		input_router.inspect_requested.connect(func(c: Vector2i) -> void: inspect_requested.emit(c))
		input_router.inspect_closed.connect(func() -> void: inspect_closed.emit())
		input_router.interact_menu_requested.connect(func(opts: Array[Dictionary]) -> void: interact_menu_requested.emit(opts))
		input_router.inventory_toggle_requested.connect(func() -> void: inventory_toggle_requested.emit())
		input_router.map_toggle_requested.connect(func() -> void: map_toggle_requested.emit())
		input_router.body_inspector_requested.connect(func() -> void: body_inspector_requested.emit())
		input_router.pause_menu_requested.connect(func() -> void: pause_menu_requested.emit())
		input_router.controls_reference_requested.connect(func() -> void: controls_reference_requested.emit())
		input_router.run_mode_changed.connect(func(en: bool) -> void: run_mode_changed.emit(en))
		input_router.target_diag_toggle_requested.connect(func() -> void: target_diag_toggle_requested.emit())
		input_router.cursor_diagnostics_updated.connect(func(d: Dictionary) -> void: cursor_diagnostics_updated.emit(d))
	input_router.setup(grid, turn_manager, player, action_controller)


func set_visible_cells(vis: Dictionary) -> void:
	visible_cells_ref = vis
	if action_controller != null:
		action_controller.set_visible_cells(vis)


func get_input_state() -> PlayerInputState:
	return input_router.state if input_router != null else null


func _process(delta: float) -> void:
	if modal_open or input_router == null:
		return
	input_router.process_held_movement(delta)


func handle_unhandled_input(event: InputEvent, world_mouse_pos: Vector2, screen_mouse_pos: Vector2 = Vector2.ZERO) -> void:
	if input_router != null:
		input_router.handle_input(event, world_mouse_pos, screen_mouse_pos)


func toggle_run_mode() -> void:
	if input_router != null:
		input_router.toggle_run_mode()


func enter_dash_preview(dir: Vector2i = Vector2i.ZERO) -> void:
	if input_router != null:
		input_router.enter_dash_preview(dir)


func enter_weapon_art(art_id: StringName, target_region: String = "") -> void:
	if input_router != null:
		input_router.select_weapon_art(art_id, target_region)


func enter_weapon_art_slot(slot_idx: int) -> void:
	if input_router != null:
		input_router.select_weapon_art_slot(slot_idx)


func set_target_region(region_id: String) -> void:
	if input_router != null:
		input_router.set_target_region(region_id)


func enter_capture_tool(tool_id: StringName = &"field_stasis_net") -> void:
	if input_router != null:
		input_router.select_capture_tool(tool_id)


func use_consumable(item_id: StringName) -> void:
	if input_router != null:
		input_router.select_consumable(item_id)


func exit_targeting() -> void:
	if input_router != null:
		input_router.cancel_action()


func notify_inspect_closed() -> void:
	if input_router != null:
		input_router.on_inspect_panel_closed()


func notify_run_ended() -> void:
	if input_router != null:
		input_router.on_run_ended()


func evaluate_target(cell: Vector2i) -> Dictionary:
	if action_controller == null or input_router == null:
		return {}
	return action_controller.evaluate_target(input_router.state, cell)


func _on_router_mode_changed(state: PlayerInputState, target_info: Dictionary) -> void:
	active_weapon_art_id = state.selected_action_id if state.selected_action_kind == &"weapon_art" else &""
	active_consumable_id = state.selected_action_id if state.selected_action_kind == &"consumable" else &""
	selected_target_cell = state.selected_target_cell
	selected_target_region = state.selected_target_region

	if not state.is_targeting():
		mode = Mode.NORMAL
	else:
		match state.selected_action_kind:
			&"weapon_art":
				mode = Mode.TARGET_WEAPON_ART
			&"consumable":
				mode = Mode.TARGET_CONSUMABLE
			&"capture":
				mode = Mode.TARGET_CAPTURE
			&"dash":
				mode = Mode.TARGET_DASH
			_:
				mode = Mode.NORMAL

	mode_changed.emit(mode, target_info)
	input_mode_changed.emit(state, target_info)
