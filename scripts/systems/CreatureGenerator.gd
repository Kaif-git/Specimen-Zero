class_name CreatureGenerator
extends RefCounted


static func make_individual_seed(run_seed: int, room_id: String, spawn_idx: int, species_id: String, gen_ver: int = 1) -> int:
	var key := "%d|%s|%d|%s|%d" % [run_seed, room_id, spawn_idx, species_id, gen_ver]
	return int(absi(key.hash()))


static func apply_individual_generation(actor: Actor, ind_seed: int) -> void:
	if actor == null or actor.data == null:
		return
	actor.individual_seed = ind_seed
	var anat_def := ContentRegistry.get_anatomy(actor.data.anatomy_id)
	actor.anatomy_state = AnatomyState.create_from_definition(anat_def)

	var base_str := actor.data.base_strength
	var base_spd := actor.data.base_speed
	var base_stm := actor.data.base_stamina_attr
	actor.attributes = AttributeComponent.new()
	actor.attributes.setup(base_str, base_spd, base_stm)
	actor.stamina = StaminaComponent.new()
	actor.stamina.setup(actor.data.max_stamina)
	actor.posture = actor.data.base_posture
	actor.max_posture = actor.data.base_posture

	if actor.is_player:
		return

	var prof_id := actor.data.variation_profile_id
	if prof_id == &"":
		return
	var prof := ContentRegistry.get_variation_profile(prof_id)
	if prof == null or prof.trait_pool.is_empty():
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = int(ind_seed)
	var count := rng.randi_range(prof.min_traits, mini(prof.max_traits, prof.trait_pool.size()))
	var pool := prof.trait_pool.duplicate()
	var chosen: Array[String] = []
	for _i in range(count):
		if pool.is_empty():
			break
		var pick_idx := rng.randi_range(0, pool.size() - 1)
		var tid := String(pool[pick_idx])
		pool.remove_at(pick_idx)
		var tr := ContentRegistry.get_variation_trait(StringName(tid))
		if tr == null:
			continue
		if _apply_trait_to_actor(actor, tr):
			chosen.append(tid)
	actor.anatomy_state.applied_traits = chosen


static func reapply_saved_traits(actor: Actor, saved_anatomy_dict: Dictionary) -> void:
	if actor == null or actor.data == null:
		return
	var anat_def := ContentRegistry.get_anatomy(actor.data.anatomy_id)
	actor.anatomy_state = AnatomyState.from_dict(saved_anatomy_dict, anat_def)
	for tid in actor.anatomy_state.applied_traits:
		var tr := ContentRegistry.get_variation_trait(StringName(tid))
		if tr != null:
			_apply_trait_behavior_only(actor, tr)


static func _apply_trait_to_actor(actor: Actor, tr: VariationTraitData) -> bool:
	if actor.anatomy_state == null:
		return false
	var reg_id := String(tr.target_region_id)
	if reg_id != "" and actor.anatomy_state.region_states.has(reg_id):
		var rs: Dictionary = actor.anatomy_state.region_states[reg_id]
		rs["cut_armor"] = maxi(0, int(rs.get("cut_armor", 0)) + tr.cut_armor_delta)
		rs["pierce_armor"] = maxi(0, int(rs.get("pierce_armor", 0)) + tr.pierce_armor_delta)
		rs["blunt_armor"] = maxi(0, int(rs.get("blunt_armor", 0)) + tr.blunt_armor_delta)
		var new_max_i := maxi(6, int(rs.get("max_integrity", 20)) + tr.region_integrity_delta)
		rs["max_integrity"] = new_max_i
		rs["integrity"] = new_max_i
	actor.sight_range_mod += tr.sight_range_delta
	actor.special_range_mod += tr.special_range_delta
	if tr.speed_delta != 0 and actor.attributes != null:
		actor.attributes.setup(actor.attributes.strength, clampi(actor.attributes.speed + tr.speed_delta, 2, 12), actor.attributes.stamina_attr)
	if tr.posture_threshold_delta != 0:
		actor.max_posture = maxi(10, actor.max_posture + tr.posture_threshold_delta)
		actor.posture = actor.max_posture
	_apply_trait_behavior_only(actor, tr)
	return true


static func _apply_trait_behavior_only(actor: Actor, tr: VariationTraitData) -> void:
	if tr.behavior_override != &"":
		actor.behavior_trait = String(tr.behavior_override)
	if tr.mass_class_override == &"immovable" and actor.data != null:
		actor.runtime_tags.append(&"push_resistant")
