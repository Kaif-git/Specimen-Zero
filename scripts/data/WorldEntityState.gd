class_name WorldEntityState
extends RefCounted

var entity_id: String = ""
var definition_id: StringName = &""
var origin_cell: Vector2i = Vector2i.ZERO
var grid_cells: Array[Vector2i] = []
var is_open: bool = false
var is_searched: bool = false
var is_active: bool = true
var is_collected: bool = false
var is_pushable_runtime: bool = false
var is_burning: bool = false
var fire_turns: int = 0
var is_charred: bool = false
var source_active_turns: int = -1
var current_hp: int = 0
var contained_items: Array[Dictionary] = []
var status_effects: Dictionary = {}
var spawn_order: int = 0
var linked_hazard_cells: Array[Vector2i] = []
var custom_meta: Dictionary = {}
