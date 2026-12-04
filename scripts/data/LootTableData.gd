class_name LootTableData
extends Resource

@export var id: StringName = &""
@export var room_role: StringName = &""
@export var guaranteed_entries: Array[Dictionary] = [] # {"item_id": String, "qty": int}
@export var weighted_entries: Array[Dictionary] = []   # {"item_id": String, "qty_min": int, "qty_max": int, "weight": int}
@export var bonus_roll_count: int = 1
@export var safe_research_backup: bool = false
