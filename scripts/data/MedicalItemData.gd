class_name MedicalItemData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon_id: String = ""
@export var stack_limit: int = 3
@export var target_mode: StringName = &"self"
@export var range: int = 0
@export var hq_price: int = 18
@export var field_price: int = 12
@export var effects: Array[EffectData] = []
