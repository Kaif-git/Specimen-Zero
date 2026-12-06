class_name BodyConditionResolver
extends RefCounted

const CONDITION_DESCRIPTIONS := {
	"arm_impaired": "Arm Impaired: Weapon arts cost +3 Stamina and -25% melee force (recoverable at HQ).",
	"leg_impaired": "Leg Impaired: Movement actions take +25% ticks (recoverable at HQ).",
	"sensory_impaired": "Sensory Impaired: Perception radius -2 cells and accuracy -14% (recoverable at HQ).",
	"respiratory_impaired": "Respiratory Impaired: Stamina recovery -30% and heightened spore sensitivity (recoverable at HQ).",
	"neural_impairment": "Neural Strain: All action delays +15% ticks (recoverable at HQ).",
	"circulatory_impairment": "Circulatory Strain: Field healing effectiveness -25% (recoverable at HQ).",
	"sensory_impairment": "Sensory Impairment: Perception radius -2 cells and targeting accuracy -14%.",
	"respiratory_impairment": "Respiratory Impairment: Stamina recovery -30%.",
}


static func describe_condition(cond_id: String) -> String:
	return String(CONDITION_DESCRIPTIONS.get(cond_id, cond_id.replace("_", " ").capitalize()))


static func get_stamina_cost_modifier(anatomy: AnatomyState) -> int:
	if anatomy == null:
		return 0
	return 3 if anatomy.has_condition("arm_impaired") else 0


static func get_movement_delay_factor(anatomy: AnatomyState) -> float:
	if anatomy == null:
		return 1.0
	var f := 1.0
	if anatomy.has_condition("leg_impaired"):
		f += 0.25
	if anatomy.has_condition("neural_impairment"):
		f += 0.15
	return f


static func get_global_delay_factor(anatomy: AnatomyState) -> float:
	if anatomy == null:
		return 1.0
	return 1.15 if anatomy.has_condition("neural_impairment") else 1.0


static func get_sight_range_penalty(anatomy: AnatomyState) -> int:
	if anatomy == null:
		return 0
	return 2 if anatomy.has_condition("sensory_impaired") else 0


static func get_recovery_multiplier(anatomy: AnatomyState) -> float:
	if anatomy == null:
		return 1.0
	return 0.70 if anatomy.has_condition("respiratory_impaired") else 1.0


static func pick_struck_region(anatomy: AnatomyState, attacker_pos: Vector2i, defender_pos: Vector2i, defender_facing: Vector2i, art: WeaponArtData = null, explicit_region: String = "", roll_salt: int = 0) -> String:
	if anatomy == null or anatomy.region_states.is_empty():
		return ""
	if explicit_region != "" and anatomy.region_states.has(explicit_region):
		return explicit_region

	var is_flank := is_flanking_hit(attacker_pos, defender_pos, defender_facing)
	var is_overhead := (art != null and art.tags.has(&"overhead"))

	var total_w := 0.0
	var keys: Array[String] = []
	var weights: Array[float] = []
	for rid in anatomy.region_states.keys():
		var rs: Dictionary = anatomy.region_states[rid]
		if bool(rs.get("rolls_up_to_parent", false)):
			continue
		var w := float(rs.get("hit_weight_front", 1.0))
		if is_overhead:
			w = float(rs.get("hit_weight_overhead", w))
		elif is_flank:
			w = float(rs.get("hit_weight_flank", w))
		w = maxf(0.1, w)
		keys.append(rid)
		weights.append(w)
		total_w += w

	# Deterministic weighted selection using attacker/defender geometry, action signature & call salt
	var hash_val := absi(attacker_pos.x * 73856093 ^ defender_pos.y * 19349663 ^ roll_salt * 83492791 ^ (String(art.id).hash() if art != null else 17)) % 1000
	var roll := (float(hash_val) / 1000.0) * total_w
	var accum := 0.0
	for i in range(keys.size()):
		accum += weights[i]
		if roll <= accum:
			return keys[i]
	return keys[0]


static func is_flanking_hit(attacker_pos: Vector2i, defender_pos: Vector2i, defender_facing: Vector2i) -> bool:
	if defender_facing == Vector2i.ZERO:
		return false
	var to_attacker := attacker_pos - defender_pos
	var dir := Vector2i(signi(to_attacker.x), signi(to_attacker.y))
	var dot := dir.x * defender_facing.x + dir.y * defender_facing.y
	return dot <= 0 # Side or rear arc relative to target's facing!
