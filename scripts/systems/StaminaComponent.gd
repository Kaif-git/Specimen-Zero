class_name StaminaComponent
extends RefCounted

signal stamina_changed(current: int, max_val: int)

var current_stamina: int = 100
var max_stamina: int = 100


func setup(p_max: int, p_current: int = -1) -> void:
	max_stamina = maxi(1, p_max)
	current_stamina = clampi(p_current if p_current >= 0 else max_stamina, 0, max_stamina)


func can_pay(cost: int) -> bool:
	return current_stamina >= maxi(0, cost)


func spend(cost: int) -> bool:
	var c := maxi(0, cost)
	if current_stamina < c:
		return false
	current_stamina -= c
	stamina_changed.emit(current_stamina, max_stamina)
	return true


func recover(amount: int) -> int:
	var amt := maxi(0, amount)
	if amt <= 0:
		return 0
	var prev := current_stamina
	current_stamina = mini(max_stamina, current_stamina + amt)
	var gained := current_stamina - prev
	if gained > 0:
		stamina_changed.emit(current_stamina, max_stamina)
	return gained


func is_winded() -> bool:
	return float(current_stamina) <= float(max_stamina) * 0.2


func to_dict() -> Dictionary:
	return {"current": current_stamina, "max": max_stamina}


func from_dict(d: Dictionary) -> void:
	max_stamina = maxi(1, int(d.get("max", 100)))
	current_stamina = clampi(int(d.get("current", max_stamina)), 0, max_stamina)
