class_name WeaponData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon_id: String = ""
@export var weapon_kind: StringName = &"melee"
@export var weapon_family: StringName = &"sword"
@export var hand_requirement: int = 1
@export var offhand_compatible: bool = true
@export var item_slot: StringName = &"primary" # primary | offhand_shield
@export var mass_class: StringName = &"medium" # light | medium | heavy
@export var handling_requirement: int = 4
@export var base_reach: int = 1
@export var min_reach: int = 1
@export var damage: int = 14
@export var damage_channel: StringName = &"cut" # cut | pierce | blunt
@export var damage_type: StringName = &"physical"
@export var range: int = 1
@export var available_art_ids: Array[StringName] = []
@export var starter_art_ids: Array[StringName] = []
@export var posture_damage: int = 15
@export var shield_coverage_arc: StringName = &"front"
@export var credit_price: int = 0
@export var unlock_condition_id: StringName = &""
@export var granted_tags: Array[StringName] = []
