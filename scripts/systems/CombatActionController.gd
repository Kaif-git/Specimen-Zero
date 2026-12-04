class_name CombatActionController
extends Node

signal action_selected(action_kind: StringName, action_id: StringName)
signal action_cancelled(previous_action_id: StringName)
signal target_preview_changed(preview_info: Dictionary)
signal action_rejected(reason: String)

var grid: GridService
var turn_manager: TurnManager
var player: Actor
var visible_cells_ref: Dictionary = {}


func setup(p_grid: GridService, p_turn: TurnManager, p_player: Actor) -> void:
	grid = p_grid
	turn_manager = p_turn
	player = p_player


func set_visible_cells(vis: Dictionary) -> void:
	visible_cells_ref = vis


func evaluate_target(state: PlayerInputState, cell: Vector2i) -> Dictionary:
	return TargetingResolver.evaluate_target(grid, player, turn_manager, state, cell, visible_cells_ref)


func get_mode_range(state: PlayerInputState) -> int:
	return TargetingResolver.get_mode_range(state)


func get_valid_target_cells(state: PlayerInputState) -> Array[Vector2i]:
	return TargetingResolver.get_valid_target_cells(grid, player, turn_manager, state, visible_cells_ref)


func find_nearest_valid_hostile(max_range: int, check_los: bool) -> Vector2i:
	if player == null or grid == null:
		return Vector2i(-999, -999)
	var best_cell := Vector2i(-999, -999)
	var best_dist := 9999
	for pos in visible_cells_ref.keys():
		var actor := grid.get_actor_at(pos)
		if actor == null or actor.is_player or actor.is_dead:
			continue
		var d := GridService.chebyshev(player.grid_pos, pos)
		if d > 0 and d <= max_range and (not check_los or grid.has_attack_geometry_clearance(player.grid_pos, pos)):
			if d < best_dist:
				best_dist = d
				best_cell = pos
	return best_cell


func execute_targeted_action(state: PlayerInputState, cell: Vector2i) -> Dictionary:
	var preview := evaluate_target(state, cell)
	if not bool(preview.get("valid", false)):
		var reason := String(preview.get("reason", "Invalid target."))
		action_rejected.emit(reason)
		return {"executed": false, "valid": false, "reason": reason, "preview": preview}

	var res := {}
	match state.selected_action_kind:
		&"weapon_art":
			res = turn_manager.request_action({
				"type": "weapon_art",
				"art_id": state.selected_action_id,
				"target_pos": cell,
				"target_region": state.selected_target_region,
			})
		&"consumable":
			res = turn_manager.request_action({"type": "use_consumable", "item_id": state.selected_action_id, "target_pos": cell})
		&"capture":
			res = turn_manager.request_action({"type": "capture_stasis", "target_pos": cell})
		&"dash":
			var dash_dir := TargetingResolver._cardinal_dir_from_delta(cell - player.grid_pos)
			res = turn_manager.request_action({"type": "dash", "dir": dash_dir})
		_:
			res = {"valid": false, "reason": "No action selected."}

	if not bool(res.get("valid", false)):
		var err_msg := String(res.get("reason", "Invalid action."))
		action_rejected.emit(err_msg)
		return {"executed": false, "valid": false, "reason": err_msg, "preview": preview}

	return {"executed": true, "valid": true, "result": res}
