class_name AttributeComponent
extends RefCounted

var strength: int = 5
var speed: int = 5
var stamina_attr: int = 5
var curves: AttributeCurveData


func setup(p_str: int, p_spd: int, p_stm: int, p_curves: AttributeCurveData = null) -> void:
	strength = p_str
	speed = p_spd
	stamina_attr = p_stm
	curves = p_curves if p_curves != null else ContentRegistry.get_attribute_curves()


func get_max_hp() -> int:
	return curves.get_max_hp(stamina_attr) if curves != null else (100 + maxi(0, stamina_attr - 5) * 4)


func get_max_stamina() -> int:
	return curves.get_max_stamina(stamina_attr) if curves != null else (100 + maxi(0, stamina_attr - 5) * 8)


func get_stamina_recovery(base_amt: int = 20) -> int:
	var bonus := curves.get_stamina_recovery_bonus(stamina_attr) if curves != null else maxi(0, (stamina_attr - 5) / 2) * 2
	return base_amt + bonus


func get_action_delay_factor() -> float:
	if curves != null:
		return curves.get_action_delay_factor(speed)
	return clampf(1.0 - float(speed - 5) * 0.04, 0.65, 1.35)


func get_handling_score() -> int:
	return curves.get_handling_score(strength) if curves != null else strength


func get_displacement_force() -> int:
	return curves.get_displacement_force(strength) if curves != null else maxi(0, strength / 2)


func get_heavy_impact_bonus() -> int:
	return curves.get_heavy_impact_bonus(strength) if curves != null else maxi(0, (strength - 4) / 2)
