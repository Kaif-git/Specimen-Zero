class_name CraftingRecipeData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var output_kind: StringName = &"module" # weapon, module, consumable, ammo
@export var output_id: StringName = &""
@export var output_quantity: int = 1
@export var inputs: Dictionary = {} # item_id -> qty
@export var credit_cost: int = 0
@export var required_blueprint_id: StringName = &""
@export var required_project_id: StringName = &""
@export var requires_crafted_item: StringName = &""
@export var required_equipment_id: StringName = &"standard_mixing_station"
@export var max_owned: int = 0 # 0 = repeatable (consumables), 1 = unique gear/modules
@export var source_hint: String = ""
