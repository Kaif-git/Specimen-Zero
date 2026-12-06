class_name PlayerInputRouter
extends Node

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

var state: PlayerInputState = PlayerInputState.new()
var grid: GridService
var turn_manager: TurnManager
var player: Actor
var action_controller: CombatActionController

var _key_repeat_cooldown: float = 0.0
var _held_dir: Vector2i = Vector2i.ZERO
var _sticky_target: Actor = null


func setup(p_grid: GridService, p_turn: TurnManager, p_player: Actor, p_action_ctrl: CombatActionController) -> void:
	grid = p_grid
	turn_manager = p_turn
	player = p_player
	action_controller = p_action_ctrl
	state.run_mode_enabled = false
	state.reset_to_world(player.grid_pos if player != null else Vector2i.ZERO)
	ShortcutRegistry.ensure_input_map()


func set_modal_open(is_open: bool) -> void:
	if is_open:
		if state.is_targeting():
			cancel_action()
		state.run_mode_enabled = false
		run_mode_changed.emit(false)
		state.return_mode = PlayerInputState.Mode.WORLD
		state.mode = PlayerInputState.Mode.PAUSED
		state.input_context_owner = "modal"
		_held_dir = Vector2i.ZERO
	else:
		if state.mode == PlayerInputState.Mode.PAUSED:
			state.reset_to_world(player.grid_pos if player != null else Vector2i.ZERO)
	_emit_state()


func on_inspect_panel_closed() -> void:
	if state.mode == PlayerInputState.Mode.INSPECT:
		state.mode = PlayerInputState.Mode.WORLD
		state.hovered_target_id = ""
		_emit_state()


func on_run_ended() -> void:
	state.run_mode_enabled = false
	state.reset_to_world()
	state.mode = PlayerInputState.Mode.PAUSED
	state.input_context_owner = "run_ended"
	_held_dir = Vector2i.ZERO
	_emit_state()


func toggle_run_mode() -> void:
	if state.mode == PlayerInputState.Mode.PAUSED or state.mode == PlayerInputState.Mode.HQ_PANEL:
		return
	if state.is_targeting():
		cancel_action()
	state.run_mode_enabled = not state.run_mode_enabled
	run_mode_changed.emit(state.run_mode_enabled)
	if turn_manager != null:
		turn_manager.log_message.emit("Run mode %s." % ("ON (up to 3 cells/move)" if state.run_mode_enabled else "OFF"))
	_emit_state()


func _disable_run_mode_if_active() -> void:
	if state.run_mode_enabled:
		state.run_mode_enabled = false
		run_mode_changed.emit(false)


func enter_dash_preview(initial_dir: Vector2i = Vector2i.ZERO) -> void:
	_release_gui_focus()
	if turn_manager == null or not turn_manager.can_accept_player_input() or player == null:
		return
	_disable_run_mode_if_active()
	var d_cfg := MovementResolver.get_dash_config()
	if player.stamina != null and not player.stamina.can_pay(d_cfg.stamina_cost):
		turn_manager.log_message.emit("Need %d stamina to Dash (have %d)." % [d_cfg.stamina_cost, player.stamina.current_stamina])
		return
	if state.mode == PlayerInputState.Mode.DASH_PREVIEW and initial_dir == Vector2i.ZERO:
		cancel_action()
		return
	var dir := initial_dir if initial_dir != Vector2i.ZERO else (player.facing if player.facing != Vector2i.ZERO else Vector2i(0, 1))
	state.mode = PlayerInputState.Mode.DASH_PREVIEW
	state.selected_action_kind = &"dash"
	state.selected_action_id = &"dash_default"
	state.target_kind = &"direction"
	state.preview_dir = dir
	state.selected_target_cell = player.grid_pos + dir * d_cfg.max_cells
	state.hovered_cell = state.selected_target_cell
	if action_controller != null:
		action_controller.action_selected.emit(&"dash", &"dash_default")
	_emit_state()


func process_held_movement(delta: float) -> void:
	if state.mode != PlayerInputState.Mode.WORLD or turn_manager == null or not turn_manager.can_accept_player_input():
		_held_dir = Vector2i.ZERO
		return
	if Input.is_key_pressed(KEY_SHIFT):
		return
	var dir := _get_held_move_dir()
	if dir == Vector2i.ZERO:
		_held_dir = Vector2i.ZERO
		_key_repeat_cooldown = 0.0
		return
	if dir == _held_dir:
		_key_repeat_cooldown -= delta
		if _key_repeat_cooldown <= 0.0:
			_key_repeat_cooldown = 0.20 if state.run_mode_enabled else 0.16
			_submit_world_move(dir)


func _get_held_move_dir() -> Vector2i:
	if Input.is_action_pressed("move_up"):
		return Vector2i(0, -1)
	if Input.is_action_pressed("move_down"):
		return Vector2i(0, 1)
	if Input.is_action_pressed("move_left"):
		return Vector2i(-1, 0)
	if Input.is_action_pressed("move_right"):
		return Vector2i(1, 0)
	return Vector2i.ZERO


func handle_input(event: InputEvent, world_mouse_pos: Vector2, screen_mouse_pos: Vector2 = Vector2.ZERO) -> void:
	if turn_manager == null or turn_manager.state == TurnManager.State.RUN_ENDED:
		return

	if event is InputEventMouseMotion:
		_handle_mouse_motion(world_mouse_pos, screen_mouse_pos)
		return

	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key_event(event as InputEventKey)
		return

	if event is InputEventMouseButton and event.pressed:
		_handle_mouse_button(event as InputEventMouseButton, world_mouse_pos, screen_mouse_pos)


func _handle_mouse_motion(world_mouse_pos: Vector2, screen_mouse_pos: Vector2 = Vector2.ZERO) -> void:
	var cell := GridCoordinateService.world_to_grid(world_mouse_pos)
	state.hovered_screen_pos = screen_mouse_pos
	state.hovered_world_pos = world_mouse_pos
	var actor := grid.get_actor_at(cell) if grid != null else null
	state.hovered_target_id = actor.entity_id if (actor != null and not actor.is_dead) else ""

	var eval_info: Dictionary = {}
	if state.is_targeting() and action_controller != null:
		if state.mode == PlayerInputState.Mode.DASH_PREVIEW and player != null:
			var d_dir := TargetingResolver._cardinal_dir_from_delta(cell - player.grid_pos)
			if d_dir != Vector2i.ZERO:
				state.preview_dir = d_dir
				state.selected_target_cell = player.grid_pos + d_dir * MovementResolver.get_dash_config().max_cells
		else:
			# Sticky target: once an enemy is held, moving the pointer toward the
			# right-hand cards (or across empty ground) keeps that enemy selected.
			var want_cell := cell
			if actor == null and state.mode == PlayerInputState.Mode.TARGETING_ACTOR \
					and _sticky_target != null and is_instance_valid(_sticky_target) and not _sticky_target.is_dead:
				want_cell = _sticky_target.grid_pos
			if want_cell != state.selected_target_cell or cell != state.hovered_cell:
				state.selected_target_cell = want_cell
			if actor != null and not actor.is_dead:
				_sticky_target = actor
		state.hovered_cell = cell
		eval_info = action_controller.evaluate_target(state, state.selected_target_cell)
		action_controller.target_preview_changed.emit(eval_info)
		input_mode_changed.emit(state, eval_info)
	else:
		state.hovered_cell = cell

	cursor_diagnostics_updated.emit({
		"screen_pos": screen_mouse_pos,
		"world_pos": world_mouse_pos,
		"cell": cell,
		"cell_center": GridCoordinateService.grid_to_world_center(cell),
		"actor_id": state.hovered_target_id,
		"valid": bool(eval_info.get("valid", false)) if not eval_info.is_empty() else true,
		"reason": String(eval_info.get("reason", "")) if not eval_info.is_empty() else "world_hover",
	})


func _handle_mouse_button(mb: InputEventMouseButton, world_mouse_pos: Vector2, screen_mouse_pos: Vector2 = Vector2.ZERO) -> void:
	if state.mode == PlayerInputState.Mode.PAUSED or state.mode == PlayerInputState.Mode.HQ_PANEL:
		return
	_release_gui_focus()
	# Always re-resolve cell from the click coordinate (never trust stale hovered_cell)
	var cell := GridCoordinateService.world_to_grid(world_mouse_pos)
	state.hovered_screen_pos = screen_mouse_pos
	state.hovered_world_pos = world_mouse_pos
	state.hovered_cell = cell

	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if state.is_targeting():
			cancel_action()
		elif state.mode == PlayerInputState.Mode.INSPECT:
			state.mode = PlayerInputState.Mode.WORLD
			inspect_closed.emit()
			_emit_state()
		else:
			_enter_inspect_at(cell)
		return

	if mb.button_index == MOUSE_BUTTON_LEFT:
		if state.is_targeting():
			if not turn_manager.can_accept_player_input() or action_controller == null:
				return
			var target_cell := cell
			if state.mode == PlayerInputState.Mode.DASH_PREVIEW and player != null:
				var d_dir := TargetingResolver._cardinal_dir_from_delta(cell - player.grid_pos)
				if d_dir == Vector2i.ZERO:
					turn_manager.log_message.emit("Choose a cardinal direction to Dash.")
					return
				state.preview_dir = d_dir
				target_cell = player.grid_pos + d_dir * MovementResolver.get_dash_config().max_cells
			state.selected_target_cell = target_cell

			# Assert overlay/resolver consistency in debug builds
			var valid_cells := action_controller.get_valid_target_cells(state)
			var eval_click := action_controller.evaluate_target(state, target_cell)
			if valid_cells.has(target_cell) and not bool(eval_click.get("valid", false)):
				push_error("Targeting mismatch at %s: overlay valid but resolver rejected (%s)" % [target_cell, eval_click.get("reason", "")])

			var res := action_controller.execute_targeted_action(state, target_cell)
			if bool(res.get("executed", false)):
				state.reset_to_world(player.grid_pos if player != null else Vector2i.ZERO)
				_emit_state()
			else:
				var reason := String(res.get("reason", "Invalid target."))
				if turn_manager != null:
					turn_manager.log_message.emit(reason)
				_emit_state()
		else:
			_enter_inspect_at(cell)


func _handle_key_event(kev: InputEventKey) -> void:
	# 0. Debug diagnostics toggle (F3)
	if kev.keycode == KEY_F3 or kev.is_action_pressed("target_diag"):
		if FeatureFlags.show_debug_combat_panel():
			target_diag_toggle_requested.emit()
		return

	# 1. Escape cancels targeting/inspect first, otherwise toggles pause/modal
	if kev.is_action_pressed("cancel"):
		if state.is_targeting():
			cancel_action()
			return
		if state.mode == PlayerInputState.Mode.INSPECT:
			state.mode = PlayerInputState.Mode.WORLD
			inspect_closed.emit()
			_emit_state()
			return
		pause_menu_requested.emit()
		return

	# 2. Modal open state
	if state.mode == PlayerInputState.Mode.PAUSED:
		if not FeatureFlags.is_combat_first_mode() and kev.is_action_pressed("open_inventory"):
			inventory_toggle_requested.emit()
		elif kev.is_action_pressed("open_map"):
			map_toggle_requested.emit()
		elif kev.keycode == KEY_C:
			controls_reference_requested.emit()
		return

	if kev.keycode == KEY_C:
		controls_reference_requested.emit()
		return

	if not FeatureFlags.is_combat_first_mode() and kev.is_action_pressed("open_inventory"):
		if state.is_targeting():
			cancel_action()
		inventory_toggle_requested.emit()
		return

	if kev.is_action_pressed("open_map"):
		if state.is_targeting():
			cancel_action()
		map_toggle_requested.emit()
		return

	# 3. Run Toggle [R]
	if kev.keycode == KEY_R or kev.is_action_pressed("toggle_run"):
		toggle_run_mode()
		return

	# 4. Dash Mode [X] or [Shift + Direction]
	if kev.keycode == KEY_X or kev.is_action_pressed("dash_mode"):
		enter_dash_preview()
		return

	var move_dir := _read_aim_dir_from_key(kev) if state.is_targeting() else _read_move_dir_from_key(kev)
	if move_dir != Vector2i.ZERO:
		_release_gui_focus()
		if kev.shift_pressed and state.mode == PlayerInputState.Mode.WORLD:
			enter_dash_preview(move_dir)
			return
		if state.mode == PlayerInputState.Mode.DASH_PREVIEW:
			if state.preview_dir == move_dir and turn_manager.can_accept_player_input():
				var d_res := action_controller.execute_targeted_action(state, player.grid_pos + move_dir * MovementResolver.get_dash_config().max_cells)
				if bool(d_res.get("executed", false)):
					state.reset_to_world(player.grid_pos if player != null else Vector2i.ZERO)
				_emit_state()
			else:
				state.preview_dir = move_dir
				state.selected_target_cell = player.grid_pos + move_dir * MovementResolver.get_dash_config().max_cells
				state.hovered_cell = state.selected_target_cell
				_emit_state()
			return
		if state.mode == PlayerInputState.Mode.DIRECTION_PREVIEW:
			state.preview_dir = move_dir
			state.selected_target_cell = player.grid_pos + move_dir
			state.hovered_cell = state.selected_target_cell
			_emit_state()
			return
		if state.is_targeting() and _is_arrow_key(kev):
			_nudge_target_cursor(move_dir)
			return

		# Non-captured WASD cancels targeting/inspect AND moves immediately in WORLD
		if state.is_targeting():
			cancel_action()
		elif state.mode == PlayerInputState.Mode.INSPECT:
			state.mode = PlayerInputState.Mode.WORLD
			inspect_closed.emit()
			_emit_state()
		if turn_manager.can_accept_player_input():
			_held_dir = move_dir
			_key_repeat_cooldown = 0.28
			_submit_world_move(move_dir)
		return

	# 5. Inspect [I] and Cycle Target [Tab]
	if kev.keycode == KEY_I or kev.is_action_pressed("inspect_toggle"):
		if state.mode == PlayerInputState.Mode.INSPECT:
			state.mode = PlayerInputState.Mode.WORLD
			inspect_closed.emit()
			_emit_state()
		else:
			_disable_run_mode_if_active()
			var c := state.hovered_cell if (grid != null and grid.in_bounds(state.hovered_cell)) else player.grid_pos
			_enter_inspect_at(c)
		return

	if kev.is_action_pressed("inspect"):
		if state.is_targeting():
			_cycle_valid_target()
		else:
			_disable_run_mode_if_active()
			_enter_inspect_at(player.grid_pos)
		return

	if kev.keycode == KEY_Z and state.is_targeting() and state.selected_action_kind == &"weapon_art":
		_cycle_target_body_zone()
		return

	# 6. Confirm selected target with Enter or Space while targeting
	if state.is_targeting():
		if kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER or kev.is_action_pressed("wait_turn"):
			if turn_manager.can_accept_player_input() and state.selected_target_cell != Vector2i(-999, -999):
				var res := action_controller.execute_targeted_action(state, state.selected_target_cell)
				if bool(res.get("executed", false)):
					state.reset_to_world(player.grid_pos if player != null else Vector2i.ZERO)
					_emit_state()
				else:
					turn_manager.log_message.emit(String(res.get("reason", "Invalid target.")))
					_emit_state()
			return

	# 7. World action hotkeys
	if not turn_manager.can_accept_player_input():
		return

	if kev.is_action_pressed("wait_turn"):
		if state.is_targeting():
			cancel_action()
		turn_manager.request_action({"type": "wait"})
		return

	if kev.is_action_pressed("interact"):
		if state.is_targeting():
			cancel_action()
		_trigger_interact()
		return

	if kev.keycode == KEY_F or kev.is_action_pressed("recover_stamina"):
		if state.is_targeting():
			cancel_action()
		turn_manager.request_action({"type": "recover_stamina"})
		return

	if kev.is_action_pressed("ability_1") or kev.keycode == KEY_1:
		select_weapon_art_slot(0)
		return
	if kev.is_action_pressed("ability_2") or kev.keycode == KEY_2:
		select_weapon_art_slot(1)
		return
	if kev.is_action_pressed("ability_3") or kev.keycode == KEY_3:
		select_weapon_art_slot(2)
		return
	if kev.keycode == KEY_4:
		select_weapon_art_slot(3)
		return
	if kev.keycode == KEY_5:
		select_weapon_art_slot(4)
		return
	if kev.keycode == KEY_6:
		select_weapon_art_slot(5)
		return
	if kev.keycode == KEY_7:
		select_weapon_art_slot(6)
		return
	if kev.keycode == KEY_8:
		select_weapon_art_slot(7)
		return
	if kev.keycode == KEY_9:
		select_weapon_art_slot(8)
		return

	if kev.keycode == KEY_B or kev.is_action_pressed("body_inspector"):
		if state.is_targeting():
			cancel_action()
		_disable_run_mode_if_active()
		body_inspector_requested.emit()
		return

	if kev.is_action_pressed("use_medkit"):
		if state.is_targeting():
			cancel_action()
		select_consumable(&"field_medkit")
		return

	if kev.is_action_pressed("use_smoke"):
		select_consumable(&"smoke_canister")
		return

	if kev.keycode == KEY_J:
		if state.is_targeting():
			cancel_action()
		select_consumable(&"spore_suppressant")
		return

	if kev.keycode == KEY_K:
		if state.is_targeting():
			cancel_action()
		select_consumable(&"hemostatic_bandage")
		return

	if kev.keycode == KEY_T:
		if state.is_targeting():
			cancel_action()
		select_consumable(&"armor_repair_kit")
		return


func _is_arrow_key(kev: InputEventKey) -> bool:
	return kev.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT] or kev.physical_keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]


func _nudge_target_cursor(dir: Vector2i) -> void:
	if player == null or grid == null:
		return
	var cur := state.selected_target_cell
	if cur == Vector2i(-999, -999):
		cur = player.grid_pos
	var nxt := cur + dir
	if not grid.in_bounds(nxt):
		return
	state.selected_target_cell = nxt
	state.hovered_cell = nxt
	var actor := grid.get_actor_at(nxt)
	state.hovered_target_id = actor.entity_id if (actor != null and not actor.is_dead) else ""
	_emit_state()


func _read_aim_dir_from_key(kev: InputEventKey) -> Vector2i:
	if kev.keycode == KEY_KP_7: return Vector2i(-1, -1)
	if kev.keycode == KEY_KP_9: return Vector2i(1, -1)
	if kev.keycode == KEY_KP_1: return Vector2i(-1, 1)
	if kev.keycode == KEY_KP_3: return Vector2i(1, 1)
	return _read_move_dir_from_key(kev)


func _read_move_dir_from_key(kev: InputEventKey) -> Vector2i:
	if kev.is_action_pressed("move_up"):
		return Vector2i(0, -1)
	if kev.is_action_pressed("move_down"):
		return Vector2i(0, 1)
	if kev.is_action_pressed("move_left"):
		return Vector2i(-1, 0)
	if kev.is_action_pressed("move_right"):
		return Vector2i(1, 0)
	return Vector2i.ZERO


func _submit_world_move(dir: Vector2i) -> void:
	if turn_manager == null or not turn_manager.can_accept_player_input():
		return
	var req_type := "run_move" if state.run_mode_enabled else "move"
	var res := turn_manager.request_action({"type": req_type, "dir": dir})
	if bool(res.get("valid", false)) and player != null:
		state.last_world_position = player.grid_pos


func _enter_inspect_at(cell: Vector2i) -> void:
	_disable_run_mode_if_active()
	_sticky_target = null
	state.mode = PlayerInputState.Mode.INSPECT
	state.hovered_cell = cell
	inspect_requested.emit(cell)
	_emit_state()


func select_weapon_art_slot(slot_idx: int) -> void:
	_release_gui_focus()
	if turn_manager == null or not turn_manager.can_accept_player_input() or player == null:
		return
	var arts := WeaponArtResolver.get_combat_bar_weapon_arts(player, false)
	if slot_idx < 0 or slot_idx >= arts.size():
		turn_manager.log_message.emit("No weapon art bound to slot %d." % (slot_idx + 1))
		return
	select_weapon_art(arts[slot_idx].id)


func select_weapon_art(art_id: StringName, target_region: String = "") -> void:
	_release_gui_focus()
	if turn_manager == null or not turn_manager.can_accept_player_input() or player == null:
		return
	var art := ContentRegistry.get_weapon_art(art_id)
	if art == null:
		return
	var cost := WeaponArtResolver.get_effective_stamina_cost(player, art)
	if player.stamina != null and not player.stamina.can_pay(cost):
		turn_manager.log_message.emit("Need %d stamina (have %d) for %s. Press [F] to Recover." % [
			cost, player.stamina.current_stamina, art.display_name
		])
		return
	if state.is_targeting() and state.selected_action_kind == &"weapon_art" and state.selected_action_id == art.id and target_region.is_empty():
		cancel_action()
		return

	_disable_run_mode_if_active()
	state.selected_action_kind = &"weapon_art"
	state.selected_action_id = art.id
	state.selected_target_region = target_region
	if art.targeting_shape in [&"self_guard", &"self_lane"]:
		state.mode = PlayerInputState.Mode.DIRECTION_PREVIEW
		state.target_kind = &"direction"
		var dir := player.facing if player.facing != Vector2i.ZERO else Vector2i(0, 1)
		state.preview_dir = dir
		var dir_cell := player.grid_pos + dir
		state.selected_target_cell = dir_cell if (grid != null and grid.in_bounds(dir_cell)) else player.grid_pos + Vector2i(0, 1)
	elif art.targeting_shape == &"arc":
		state.mode = PlayerInputState.Mode.TARGETING_CELL
		state.target_kind = &"cell"
		var nearest := action_controller.find_nearest_valid_hostile(art.max_range, true)
		state.selected_target_cell = nearest if nearest != Vector2i(-999, -999) else (player.grid_pos + (player.facing if player.facing != Vector2i.ZERO else Vector2i(0, 1)))
	else:
		state.mode = PlayerInputState.Mode.TARGETING_ACTOR
		state.target_kind = &"actor"
		var nearest := action_controller.find_nearest_valid_hostile(art.max_range, true)
		state.selected_target_cell = nearest if nearest != Vector2i(-999, -999) else (player.grid_pos + (player.facing if player.facing != Vector2i.ZERO else Vector2i(0, 1)))
	state.hovered_cell = state.selected_target_cell
	action_controller.action_selected.emit(&"weapon_art", art.id)
	_emit_state()


func set_target_region(region_id: String) -> void:
	if state.selected_action_kind != &"weapon_art":
		return
	if region_id != "" and grid != null:
		var actor := grid.get_actor_at(state.selected_target_cell)
		if actor != null and not actor.is_dead:
			var chk := AnatomicalHitResolver.evaluate_zone_targetability(player, actor, region_id, ContentRegistry.get_weapon_art(state.selected_action_id))
			if not bool(chk.get("targetable", false)):
				if turn_manager != null:
					turn_manager.log_message.emit(String(chk.get("reason", "Zone unavailable.")))
				state.selected_target_region = ""
				_emit_state()
				return
	state.selected_target_region = region_id
	_emit_state()


func _cycle_target_body_zone() -> void:
	if grid == null or state.selected_action_kind != &"weapon_art":
		return
	var art := ContentRegistry.get_weapon_art(state.selected_action_id)
	if art == null:
		return
	var actor := grid.get_actor_at(state.selected_target_cell)
	if actor == null or actor.is_player or actor.is_dead or actor.anatomy_state == null:
		return
	var rec := AnatomicalHitResolver.get_recommended_zone_for_intent(player, actor, art)
	var rec_id := String(rec.get("zone_id", ""))
	var choices: Array[String] = [""] # "" = Auto
	if rec_id != "":
		choices.append(rec_id)
	for rinfo in InspectionService.get_selectable_regions(actor):
		var rid := String(rinfo["id"])
		if rid == rec_id:
			continue
		var chk := AnatomicalHitResolver.evaluate_zone_targetability(player, actor, rid, art)
		if bool(chk.get("targetable", false)):
			choices.append(rid)
	var cur_idx := choices.find(state.selected_target_region)
	state.selected_target_region = choices[(cur_idx + 1) % choices.size()]
	_emit_state()


func select_consumable(item_id: StringName) -> void:
	_release_gui_focus()
	if turn_manager == null or not turn_manager.can_accept_player_input():
		return
	var qty := int(CampaignState.run_consumables.get(String(item_id), 0))
	if qty <= 0:
		turn_manager.log_message.emit("No %s remaining." % String(item_id).replace("_", " ").capitalize())
		return
	var med := ContentRegistry.get_medical_item(item_id)
	if med == null:
		return
	if med.target_mode == &"self":
		if state.is_targeting():
			cancel_action()
		turn_manager.request_action({"type": "use_consumable", "item_id": item_id})
		return
	if state.is_targeting() and state.selected_action_kind == &"consumable" and state.selected_action_id == item_id:
		cancel_action()
		return
	_disable_run_mode_if_active()
	state.mode = PlayerInputState.Mode.TARGETING_CELL
	state.selected_action_kind = &"consumable"
	state.selected_action_id = item_id
	state.target_kind = &"cell"
	state.selected_target_cell = player.grid_pos
	state.hovered_cell = player.grid_pos
	action_controller.action_selected.emit(&"consumable", item_id)
	_emit_state()


func select_capture_tool(tool_id: StringName = &"field_stasis_net") -> void:
	_release_gui_focus()
	if turn_manager == null or not turn_manager.can_accept_player_input():
		return
	var charges := int(CampaignState.run_capture_tools.get(String(tool_id), 0))
	if charges <= 0:
		turn_manager.log_message.emit("No %s charges remaining." % String(tool_id).replace("_", " ").capitalize())
		return
	if state.is_targeting() and state.selected_action_kind == &"capture":
		cancel_action()
		return
	_disable_run_mode_if_active()
	state.mode = PlayerInputState.Mode.TARGETING_ACTOR
	state.selected_action_kind = &"capture"
	state.selected_action_id = tool_id
	state.target_kind = &"actor"
	var nearest := action_controller.find_nearest_valid_hostile(3, true)
	state.selected_target_cell = nearest if nearest != Vector2i(-999, -999) else player.grid_pos
	state.hovered_cell = state.selected_target_cell
	action_controller.action_selected.emit(&"capture", tool_id)
	_emit_state()


func cancel_action() -> void:
	if not state.is_targeting():
		return
	var prev_id := state.selected_action_id
	_sticky_target = null
	state.reset_to_world(player.grid_pos if player != null else Vector2i.ZERO)
	if action_controller != null:
		action_controller.action_cancelled.emit(prev_id)
	_emit_state()


func _cycle_valid_target() -> void:
	if action_controller == null:
		return
	var candidates := action_controller.get_valid_target_cells(state)
	if candidates.is_empty():
		return
	var idx := candidates.find(state.selected_target_cell)
	state.selected_target_cell = candidates[(idx + 1) % candidates.size()]
	state.hovered_cell = state.selected_target_cell
	_emit_state()


func _trigger_interact() -> void:
	if grid == null or player == null or turn_manager == null:
		return
	var adjacent := grid.get_adjacent_interactables(player.grid_pos)
	var options: Array[Dictionary] = []
	for nb in grid.get_cardinal_neighbors(player.grid_pos):
		var adj_act := grid.get_actor_at(nb)
		if adj_act != null and not adj_act.is_player and not adj_act.is_dead and adj_act.has_status("disabled") and adj_act.data.capture_eligible:
			options.append({
				"type": "contain_target",
				"target_actor": adj_act,
				"label": "%s — Contain in Capsule (1 turn)" % adj_act.data.display_name,
				"turn_cost": 1,
			})

	for ent in adjacent:
		for act in ent.get_available_interactions():
			var opt_dict := {
				"entity": ent,
				"verb": act["verb"],
				"label": "%s — %s (%d turn)" % [ent.get_display_name(), act["label"], int(act["turn_cost"])] if int(act["turn_cost"]) > 0 else "%s — %s (0 turns)" % [ent.get_display_name(), act["label"]],
				"turn_cost": int(act["turn_cost"]),
			}
			if act.has("option_id"):
				opt_dict["option_id"] = act["option_id"]
			options.append(opt_dict)

	if options.is_empty():
		turn_manager.log_message.emit("Nothing nearby to interact with.")
		return

	if options.size() == 1:
		var chosen := options[0]
		if String(chosen.get("type", "")) == "contain_target":
			turn_manager.request_action({"type": "contain_target", "target_actor": chosen["target_actor"]})
		else:
			var req := {"type": "interact", "entity": chosen["entity"], "verb": chosen["verb"]}
			if chosen.has("option_id"):
				req["option_id"] = chosen["option_id"]
			turn_manager.request_action(req)
	elif options.size() > 1:
		interact_menu_requested.emit(options)


func _emit_state() -> void:
	var preview: Dictionary = {}
	if state.is_targeting() and action_controller != null:
		preview = action_controller.evaluate_target(state, state.selected_target_cell)
		action_controller.target_preview_changed.emit(preview)
	input_mode_changed.emit(state, preview)


func _release_gui_focus() -> void:
	var vp := get_viewport()
	if vp != null:
		var owner := vp.gui_get_focus_owner()
		if owner != null:
			owner.release_focus()
