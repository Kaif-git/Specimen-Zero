class_name WorldEntityData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var entity_type: StringName = &"prop"
@export var material_id: StringName = &""
@export var material_tags: Array[StringName] = []
@export var property_tags: Array[StringName] = []
@export var footprint: Vector2i = Vector2i.ONE
@export var blocks_movement: bool = false
@export var blocks_sight: bool = false
@export var blocks_projectiles: bool = false
@export var blocks_liquid: bool = false
@export var blocks_gas: bool = false
@export var gas_permeable: bool = true
@export var pushable: bool = false
@export var makes_pushable_on_empty: bool = false
@export var conductive: bool = false
@export var transparent: bool = false
@export var destructible: bool = false
@export var max_hp: int = 0
@export var emits_liquid_id: StringName = &""
@export var emits_gas_id: StringName = &""
@export var emits_thermal_level: int = 0
@export var emits_electric_power: bool = false
@export var absorbs_liquid: bool = false
@export var flow_direction: Vector2i = Vector2i.ZERO
@export var max_radius: int = 2
@export var on_destroy_liquid_id: StringName = &""
@export var on_destroy_gas_id: StringName = &""
@export var on_destroy_fire: bool = false
@export var interaction_ids: Array[StringName] = []
@export var sprite_id: String = ""
@export var sprite: Texture2D
@export var readable_title: String = ""
@export_multiline var readable_text: String = ""
@export var knowledge_note_id: String = ""
