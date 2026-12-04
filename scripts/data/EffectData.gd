class_name EffectData
extends Resource

@export var effect_type: StringName = &"damage"
@export var amount: int = 0
@export var damage_type: StringName = &"physical"
@export var status_id: StringName = &""
@export var duration_turns: int = 0
@export var requires_status: StringName = &""
@export var consume_required_status: bool = false
@export var bonus_amount: int = 0
@export var field_id: StringName = &""
@export var area_radius: int = 1
