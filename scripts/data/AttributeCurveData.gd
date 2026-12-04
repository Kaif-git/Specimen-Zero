class_name AttributeCurveData
extends Resource

@export var id: StringName = &"default_attributes"
@export var base_max_hp: int = 100
@export var base_max_stamina: int = 100
@export var base_action_delay: int = 100
@export var base_stamina_recovery: int = 20

@export var starting_strength: int = 5
@export var starting_speed: int = 5
@export var starting_stamina_attr: int = 5

@export var stamina_per_point: int = 8
@export var stamina_recovery_per_2_points: int = 2
@export var speed_delay_reduction_per_point: float = 0.04
@export var speed_delay_min_factor: float = 0.65
@export var strength_impact_step: int = 2
@export var displacement_force_per_2_strength: int = 1
@export var xp_base_per_level: int = 40
@export var xp_level_growth: int = 25


func get_max_hp(stamina_attr: int) -> int:
	return base_max_hp + maxi(0, stamina_attr - starting_stamina_attr) * 4


func get_max_stamina(stamina_attr: int) -> int:
	return base_max_stamina + maxi(0, stamina_attr - starting_stamina_attr) * stamina_per_point


func get_stamina_recovery_bonus(stamina_attr: int) -> int:
	return maxi(0, (stamina_attr - starting_stamina_attr) / 2) * stamina_recovery_per_2_points


func get_action_delay_factor(speed_attr: int) -> float:
	var delta := speed_attr - starting_speed
	return clampf(1.0 - float(delta) * speed_delay_reduction_per_point, speed_delay_min_factor, 1.35)


func get_handling_score(strength_attr: int) -> int:
	return strength_attr


func get_displacement_force(strength_attr: int) -> int:
	return maxi(0, strength_attr / 2) * displacement_force_per_2_strength


func get_heavy_impact_bonus(strength_attr: int) -> int:
	return maxi(0, (strength_attr - starting_strength + 1) / strength_impact_step)


func get_xp_for_next_level(current_level: int) -> int:
	return xp_base_per_level + maxi(0, current_level - 1) * xp_level_growth
