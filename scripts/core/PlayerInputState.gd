class_name PlayerInputState
extends RefCounted

enum Mode {
	WORLD,
	ACTION_SELECTED,
	TARGETING_ACTOR,
	TARGETING_CELL,
	DIRECTION_PREVIEW,
	DASH_PREVIEW,
	INSPECT,
	HQ_PANEL,
	PAUSED,
}

var mode: Mode = Mode.WORLD
var selected_action_id: StringName = &""
var selected_action_kind: StringName = &"" # &"", &"weapon_art", &"consumable", &"capture", &"dash"
var target_kind: StringName = &""          # &"", &"actor", &"cell", &"direction"
var hovered_target_id: String = ""
var hovered_cell: Vector2i = Vector2i(-999, -999)
var hovered_screen_pos: Vector2 = Vector2.ZERO
var hovered_world_pos: Vector2 = Vector2.ZERO
var selected_target_cell: Vector2i = Vector2i(-999, -999)
var selected_target_region: String = ""
var run_mode_enabled: bool = false
var preview_dir: Vector2i = Vector2i.ZERO
var return_mode: Mode = Mode.WORLD
var input_context_owner: String = "world"
var last_world_position: Vector2i = Vector2i.ZERO


func is_targeting() -> bool:
	return mode in [
		Mode.ACTION_SELECTED,
		Mode.TARGETING_ACTOR,
		Mode.TARGETING_CELL,
		Mode.DIRECTION_PREVIEW,
		Mode.DASH_PREVIEW,
	]


func reset_to_world(world_pos: Vector2i = Vector2i.ZERO) -> void:
	mode = Mode.WORLD
	selected_action_id = &""
	selected_action_kind = &""
	target_kind = &""
	hovered_target_id = ""
	hovered_cell = Vector2i(-999, -999)
	selected_target_cell = Vector2i(-999, -999)
	selected_target_region = ""
	preview_dir = Vector2i.ZERO
	return_mode = Mode.WORLD
	input_context_owner = "world"
	if world_pos != Vector2i.ZERO:
		last_world_position = world_pos


func clear_selection() -> void:
	selected_action_id = &""
	selected_action_kind = &""
	target_kind = &""
	hovered_target_id = ""
	selected_target_cell = Vector2i(-999, -999)
	selected_target_region = ""
	preview_dir = Vector2i.ZERO
