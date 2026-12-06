class_name ProtectionData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon_id: String = ""
@export var equip_slot: StringName = &"body" # head | body (torso) | hands | feet
@export var coverage_regions: Array[StringName] = [] # head | torso | left_arm | right_arm | left_leg | right_leg | skin_barrier
@export var protection_tags: Array[StringName] = [] # airborne_filter | spore_resistance | contact_barrier | fluid_barrier | electrical_insulation | terrain_protection
@export var flat_mitigation: int = 1
@export var region_integrity_protection: float = 0.25
@export var delay_penalty_pct: float = 0.0
@export var credit_price: int = 0
@export var craft_salvage_cost: int = 0
@export var unlock_condition_id: StringName = &""

# v1.3 First-Class Armor Properties
@export var weight_class: StringName = &"medium" # light | medium | heavy | specialized
@export var armor_weight: float = 2.0 # kg / load units contributing to action delay & stamina drain
@export var flexibility_penalty: int = 0 # flat handling/evasion penalty from rigid plating
@export var protection_by_channel: Dictionary = {} # cut | pierce | blunt | heat | electrical | corrosive -> int rating
@export var penetration_resistance: int = 2 # threshold before high-penetration strikes bypass plating
@export var max_durability: int = 40 # degrades on hits; 0 = compromised/broken plating
@export var repair_credit_cost: int = 6
@export var repair_salvage_cost: int = 1


func get_normalized_slot() -> String:
	var s := String(equip_slot)
	return "body" if s == "torso" else s


func get_channel_protection(channel: StringName) -> int:
	var key := String(channel)
	if key == "physical":
		key = "blunt"
	if protection_by_channel.has(key):
		return int(protection_by_channel[key])
	return flat_mitigation


func get_total_protection_rating() -> int:
	if protection_by_channel.is_empty():
		return flat_mitigation * 3
	var total := 0
	for k in ["cut", "pierce", "blunt"]:
		total += int(protection_by_channel.get(k, 0))
	return total
