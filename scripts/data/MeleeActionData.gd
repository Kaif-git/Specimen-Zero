class_name MeleeActionData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var short_label: String = ""
@export_multiline var description: String = ""
@export var target_pattern: StringName = &"single_adjacent" # single_adjacent, cardinal_sweep, lunge_2
@export var range_min: int = 1
@export var range_max: int = 1
@export var damage_delta: int = 0
@export var damage_type: StringName = &"physical"
@export var required_equipment_tags: Array[StringName] = []
@export var cooldown_turns: int = 0
@export var stagger_turns: int = 0
@export var interrupt_tags: Array[StringName] = []
@export var push_distance: int = 0
@export var push_requirements: StringName = &"eligible"
@export var movement_after_hit: StringName = &"none" # none, step_adjacent
@export var animation_key: StringName = &"quick_strike"
@export var impact_effect_key: StringName = &"slash_spark"
@export var log_event_key: StringName = &"melee_performed"
@export var tutorial_hint_key: String = ""
@export var display_order: int = 0
@export var starts_unlocked: bool = true
