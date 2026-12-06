class_name ContentRegistry
extends RefCounted

static var _initialized: bool = false
static var actors: Dictionary = {}
static var items: Dictionary = {}
static var weapons: Dictionary = {}
static var weapon_arts: Dictionary = {}
static var protection: Dictionary = {}
static var anatomies: Dictionary = {}
static var variation_traits: Dictionary = {}
static var variation_profiles: Dictionary = {}
static var config_curves: Dictionary = {}
static var modules: Dictionary = {}
static var medical_items: Dictionary = {}
static var entities: Dictionary = {}
static var remains_profiles: Dictionary = {}
static var capture_profiles: Dictionary = {}
static var species_ecology: Dictionary = {}
static var habitat_profiles: Dictionary = {}
static var eco_mutations: Dictionary = {}
static var corpse_profiles: Dictionary = {}
static var statuses: Dictionary = {}
static var hazards: Dictionary = {}
static var recipes: Dictionary = {}
static var lab_equipment: Dictionary = {}
static var protocols: Dictionary = {}
static var experiment_rules: Dictionary = {}
static var observations: Dictionary = {}
static var crafting_recipes: Dictionary = {}
static var hq_projects: Dictionary = {}
static var materials: Dictionary = {}
static var liquids: Dictionary = {}
static var gases: Dictionary = {}
static var fires: Dictionary = {}
static var reactions: Dictionary = {}
static var encounters: Dictionary = {}
static var topologies: Dictionary = {}
static var incidents: Dictionary = {}
static var field_orders: Dictionary = {}
static var loot_tables: Dictionary = {}
static var rooms_by_id: Dictionary = {}
static var rooms: Array[RoomData] = []
static var knowledge_notes: Dictionary = {}
static var validation_errors: Array[String] = []

const VALID_RESEARCH_TAGS: Array[StringName] = [
	&"organic", &"mechanical", &"hybrid", &"conductive", &"regenerative",
	&"spore_bearing", &"volatile", &"computational", &"power_storage",
	&"mechanical_interface", &"dense", &"impact_resistant",
	&"anomalous", &"resonant", &"arcane_text",
]


static func ensure_loaded() -> void:
	if _initialized:
		return
	_initialized = true
	_load_dir("res://data/items", items)
	_load_dir("res://data/weapons", weapons)
	_load_dir("res://data/weapon_arts", weapon_arts)
	_load_dir("res://data/protection", protection)
	_load_dir("res://data/anatomies", anatomies)
	_load_dir("res://data/variations", variation_traits)
	_load_dir("res://data/variation_profiles", variation_profiles)
	_load_dir("res://data/config", config_curves)
	_load_dir("res://data/modules", modules)
	_load_dir("res://data/medical", medical_items)
	_load_dir("res://data/statuses", statuses)
	_load_dir("res://data/hazards", hazards)
	_load_dir("res://data/remains_profiles", remains_profiles)
	_load_dir("res://data/capture_profiles", capture_profiles)
	_load_dir("res://data/species_ecology", species_ecology)
	_load_dir("res://data/habitat_profiles", habitat_profiles)
	_load_dir("res://data/eco_mutations", eco_mutations)
	_load_dir("res://data/corpse_profiles", corpse_profiles)
	_load_dir("res://data/recipes", recipes)
	_load_dir("res://data/lab_equipment", lab_equipment)
	_load_dir("res://data/protocols", protocols)
	_load_dir("res://data/experiment_rules", experiment_rules)
	_load_dir("res://data/observations", observations)
	_load_dir("res://data/crafting_recipes", crafting_recipes)
	_load_dir("res://data/hq_projects", hq_projects)
	_load_dir("res://data/materials", materials)
	_load_dir("res://data/liquids", liquids)
	_load_dir("res://data/gases", gases)
	_load_dir("res://data/fires", fires)
	_load_dir("res://data/reactions", reactions)
	_load_dir("res://data/actors", actors)
	_load_dir("res://data/objects", entities)
	_load_dir("res://data/encounters", encounters)
	_load_dir("res://data/topologies", topologies)
	_load_dir("res://data/incidents", incidents)
	_load_dir("res://data/field_orders", field_orders)
	_load_dir("res://data/loot_tables", loot_tables)
	_load_dir("res://data/rooms", rooms_by_id)
	rooms.clear()
	for r in rooms_by_id.values():
		rooms.append(r)
	_build_knowledge()
	validate_all()


static func _load_dir(dir_path: String, target_dict: Dictionary) -> void:
	target_dict.clear()
	var da := DirAccess.open(dir_path)
	if da == null:
		validation_errors.append("Missing data directory: " + dir_path)
		return
	da.list_dir_begin()
	var fname := da.get_next()
	while fname != "":
		if not da.current_is_dir() and fname.ends_with(".tres"):
			var res := load(dir_path + "/" + fname)
			if res != null:
				var key_val: StringName = &""
				if "id" in res and res.id != &"":
					key_val = res.id
				elif "species_id" in res and res.species_id != &"":
					key_val = res.species_id
				elif "room_id" in res and res.room_id != &"":
					key_val = res.room_id
				if key_val != &"":
					target_dict[key_val] = res
				else:
					validation_errors.append("Invalid or missing id in resource: %s/%s" % [dir_path, fname])
			else:
				validation_errors.append("Invalid or missing id in resource: %s/%s" % [dir_path, fname])
		fname = da.get_next()
	da.list_dir_end()


static func get_actor(id: StringName) -> ActorData:
	ensure_loaded()
	return actors.get(id, null)


static func get_item(id: StringName) -> ItemData:
	ensure_loaded()
	return items.get(id, null)


static func get_weapon(id: StringName) -> WeaponData:
	ensure_loaded()
	return weapons.get(id, null)


static func get_all_weapons() -> Array[WeaponData]:
	ensure_loaded()
	var list: Array[WeaponData] = []
	for w in weapons.values():
		list.append(w)
	list.sort_custom(func(a: WeaponData, b: WeaponData) -> bool: return String(a.id) < String(b.id))
	return list


static func get_weapon_art(id: StringName) -> WeaponArtData:
	ensure_loaded()
	return weapon_arts.get(id, null)


static func get_all_weapon_arts() -> Array[WeaponArtData]:
	ensure_loaded()
	var list: Array[WeaponArtData] = []
	for wa in weapon_arts.values():
		list.append(wa)
	list.sort_custom(func(a: WeaponArtData, b: WeaponArtData) -> bool: return String(a.id) < String(b.id))
	return list


static func get_weapon_arts_for_family(family: StringName) -> Array[WeaponArtData]:
	ensure_loaded()
	var list: Array[WeaponArtData] = []
	for wa: WeaponArtData in weapon_arts.values():
		if wa.weapon_family == family:
			list.append(wa)
	list.sort_custom(func(a: WeaponArtData, b: WeaponArtData) -> bool:
		if a.unlock_order != b.unlock_order:
			return a.unlock_order < b.unlock_order
		return String(a.id) < String(b.id)
	)
	return list


static func get_protection(id: StringName) -> ProtectionData:
	ensure_loaded()
	return protection.get(id, null)


static func get_all_protection() -> Array[ProtectionData]:
	ensure_loaded()
	var list: Array[ProtectionData] = []
	for p in protection.values():
		list.append(p)
	list.sort_custom(func(a: ProtectionData, b: ProtectionData) -> bool: return String(a.id) < String(b.id))
	return list


static func get_anatomy(id: StringName) -> AnatomyDefinition:
	ensure_loaded()
	return anatomies.get(id, null)


static func get_variation_trait(id: StringName) -> VariationTraitData:
	ensure_loaded()
	return variation_traits.get(id, null)


static func get_variation_profile(id: StringName) -> SpeciesVariationProfileData:
	ensure_loaded()
	return variation_profiles.get(id, null)


static func get_attribute_curves() -> AttributeCurveData:
	ensure_loaded()
	return config_curves.get(&"default_attributes", null)


static func get_movement_action(id: StringName) -> MovementActionData:
	ensure_loaded()
	return config_curves.get(id, null) as MovementActionData


static func get_module(id: StringName) -> ModuleData:
	ensure_loaded()
	return modules.get(id, null)


static func get_all_modules() -> Array[ModuleData]:
	ensure_loaded()
	var list: Array[ModuleData] = []
	for m in modules.values():
		list.append(m)
	return list


static func get_medical_item(id: StringName) -> MedicalItemData:
	ensure_loaded()
	return medical_items.get(id, null)


static func get_entity(id: StringName) -> WorldEntityData:
	ensure_loaded()
	return entities.get(id, null)


static func get_remains_profile(id: StringName) -> RemainsProfileData:
	ensure_loaded()
	return remains_profiles.get(id, null)


static func get_capture_profile(id: StringName) -> CaptureProfileData:
	ensure_loaded()
	return capture_profiles.get(id, null)


static func get_species_ecology(id: StringName) -> SpeciesEcologyData:
	ensure_loaded()
	return species_ecology.get(id, null)


static func get_all_species_ecology() -> Array[SpeciesEcologyData]:
	ensure_loaded()
	var list: Array[SpeciesEcologyData] = []
	for s in species_ecology.values():
		list.append(s)
	list.sort_custom(func(a: SpeciesEcologyData, b: SpeciesEcologyData) -> bool: return String(a.species_id) < String(b.species_id))
	return list


static func get_habitat_profile(id: StringName) -> HabitatProfileData:
	ensure_loaded()
	return habitat_profiles.get(id, null)


static func get_all_habitat_profiles() -> Array[HabitatProfileData]:
	ensure_loaded()
	var list: Array[HabitatProfileData] = []
	for h in habitat_profiles.values():
		list.append(h)
	list.sort_custom(func(a: HabitatProfileData, b: HabitatProfileData) -> bool: return String(a.room_id) < String(b.room_id))
	return list


static func get_eco_mutation(id: StringName) -> EcosystemMutationData:
	ensure_loaded()
	return eco_mutations.get(id, null)


static func get_corpse_profile(id: StringName) -> CorpseProfileData:
	ensure_loaded()
	return corpse_profiles.get(id, null)


static func get_corpse_profile_for_species(sp_id: StringName) -> CorpseProfileData:
	ensure_loaded()
	for cp: CorpseProfileData in corpse_profiles.values():
		if cp.species_id == sp_id:
			return cp
	return null


static func get_status(id: StringName) -> StatusData:
	ensure_loaded()
	return statuses.get(id, null)


static func get_hazard(id: StringName) -> HazardData:
	ensure_loaded()
	return hazards.get(id, null)


static func get_recipe(id: StringName) -> Resource:
	ensure_loaded()
	if experiment_rules.has(id):
		return experiment_rules[id]
	return recipes.get(id, null)


static func get_all_recipes() -> Array[RecipeData]:
	ensure_loaded()
	var list: Array[RecipeData] = []
	for r in recipes.values():
		list.append(r)
	return list


static func get_lab_equipment(id: StringName) -> LaboratoryEquipmentData:
	ensure_loaded()
	return lab_equipment.get(id, null)


static func get_all_lab_equipment() -> Array[LaboratoryEquipmentData]:
	ensure_loaded()
	var list: Array[LaboratoryEquipmentData] = []
	for e in lab_equipment.values():
		list.append(e)
	list.sort_custom(func(a: LaboratoryEquipmentData, b: LaboratoryEquipmentData) -> bool: return String(a.id) < String(b.id))
	return list


static func get_protocol(id: StringName) -> ExperimentProtocolData:
	ensure_loaded()
	return protocols.get(id, null)


static func get_all_protocols() -> Array[ExperimentProtocolData]:
	ensure_loaded()
	var list: Array[ExperimentProtocolData] = []
	for p in protocols.values():
		list.append(p)
	list.sort_custom(func(a: ExperimentProtocolData, b: ExperimentProtocolData) -> bool: return String(a.id) < String(b.id))
	return list


static func get_experiment_rule(id: StringName) -> ExperimentRuleData:
	ensure_loaded()
	return experiment_rules.get(id, null)


static func get_all_experiment_rules() -> Array[ExperimentRuleData]:
	ensure_loaded()
	var list: Array[ExperimentRuleData] = []
	for r in experiment_rules.values():
		list.append(r)
	list.sort_custom(func(a: ExperimentRuleData, b: ExperimentRuleData) -> bool:
		if a.priority != b.priority:
			return a.priority > b.priority
		return String(a.id) < String(b.id)
	)
	return list


static func get_all_observations() -> Array[ResearchObservationData]:
	ensure_loaded()
	var list: Array[ResearchObservationData] = []
	for o in observations.values():
		list.append(o)
	list.sort_custom(func(a: ResearchObservationData, b: ResearchObservationData) -> bool:
		if a.priority != b.priority:
			return a.priority > b.priority
		return String(a.id) < String(b.id)
	)
	return list


static func get_crafting_recipe(id: StringName) -> CraftingRecipeData:
	ensure_loaded()
	return crafting_recipes.get(id, null)


static func get_material(id: StringName) -> MaterialData:
	ensure_loaded()
	return materials.get(id, null)


static func get_liquid(id: StringName) -> LiquidData:
	ensure_loaded()
	return liquids.get(id, null)


static func get_gas(id: StringName) -> GasData:
	ensure_loaded()
	return gases.get(id, null)


static func get_fire(id: StringName) -> FireData:
	ensure_loaded()
	return fires.get(id, null)


static func get_all_reactions() -> Array[ReactionRuleData]:
	ensure_loaded()
	var list: Array[ReactionRuleData] = []
	for r in reactions.values():
		list.append(r)
	list.sort_custom(func(a: ReactionRuleData, b: ReactionRuleData) -> bool:
		if a.priority != b.priority:
			return a.priority > b.priority
		return String(a.id) < String(b.id)
	)
	return list


static func get_hq_project(id: StringName) -> HeadquartersProjectData:
	ensure_loaded()
	return hq_projects.get(id, null)


static func get_all_hq_projects() -> Array[HeadquartersProjectData]:
	ensure_loaded()
	var list: Array[HeadquartersProjectData] = []
	for p in hq_projects.values():
		list.append(p)
	list.sort_custom(func(a: HeadquartersProjectData, b: HeadquartersProjectData) -> bool:
		if a.display_order != b.display_order:
			return a.display_order < b.display_order
		return String(a.id) < String(b.id)
	)
	return list


static func get_all_crafting_recipes() -> Array[CraftingRecipeData]:
	ensure_loaded()
	var list: Array[CraftingRecipeData] = []
	for c in crafting_recipes.values():
		list.append(c)
	list.sort_custom(func(a: CraftingRecipeData, b: CraftingRecipeData) -> bool: return String(a.id) < String(b.id))
	return list


static func get_encounter(id: StringName) -> EncounterData:
	ensure_loaded()
	return encounters.get(id, null)


static func get_all_encounters() -> Array[EncounterData]:
	ensure_loaded()
	var list: Array[EncounterData] = []
	for e in encounters.values():
		list.append(e)
	list.sort_custom(func(a: EncounterData, b: EncounterData) -> bool: return String(a.id) < String(b.id))
	return list


static func get_topology(id: StringName) -> DungeonTopologyData:
	ensure_loaded()
	return topologies.get(id, null)


static func get_all_topologies() -> Array[DungeonTopologyData]:
	ensure_loaded()
	var list: Array[DungeonTopologyData] = []
	for t in topologies.values():
		list.append(t)
	list.sort_custom(func(a: DungeonTopologyData, b: DungeonTopologyData) -> bool:
		if a.display_order != b.display_order:
			return a.display_order < b.display_order
		return String(a.id) < String(b.id)
	)
	return list


static func get_incident(id: StringName) -> FacilityIncidentData:
	ensure_loaded()
	return incidents.get(id, null)


static func get_all_incidents() -> Array[FacilityIncidentData]:
	ensure_loaded()
	var list: Array[FacilityIncidentData] = []
	for inc in incidents.values():
		list.append(inc)
	list.sort_custom(func(a: FacilityIncidentData, b: FacilityIncidentData) -> bool: return String(a.id) < String(b.id))
	return list


static func get_field_order(id: StringName) -> FieldOrderData:
	ensure_loaded()
	return field_orders.get(id, null)


static func get_all_field_orders() -> Array[FieldOrderData]:
	ensure_loaded()
	var list: Array[FieldOrderData] = []
	for fo in field_orders.values():
		list.append(fo)
	list.sort_custom(func(a: FieldOrderData, b: FieldOrderData) -> bool:
		if a.display_order != b.display_order:
			return a.display_order < b.display_order
		return String(a.id) < String(b.id)
	)
	return list


static func get_loot_table_for_role(role: StringName) -> LootTableData:
	ensure_loaded()
	for lt: LootTableData in loot_tables.values():
		if lt.room_role == role:
			return lt
	return null


static func get_room(id: StringName) -> RoomData:
	ensure_loaded()
	return rooms_by_id.get(id, null)


static func get_rooms_by_role(role: StringName) -> Array[RoomData]:
	ensure_loaded()
	var list: Array[RoomData] = []
	for r in rooms:
		if r.role == role:
			list.append(r)
	list.sort_custom(func(a: RoomData, b: RoomData) -> bool: return String(a.id) < String(b.id))
	return list


static func get_knowledge(id: String) -> Dictionary:
	ensure_loaded()
	return knowledge_notes.get(id, {})


static func validate_all() -> Array[String]:
	validation_errors.clear()
	var valid_slots := [&"head", &"torso", &"arm", &"legs"]

	for mod: ModuleData in modules.values():
		if not valid_slots.has(mod.slot):
			validation_errors.append("Invalid slot '%s' on module %s" % [mod.slot, mod.id])

	# v0.8 / v0.9 Combat, Weapon Art & Anatomy Validation
	var required_movesets := {
		&"sword": ["Lunge", "Riposte", "Feint", "Draw Cut", "Passing Cut"],
		&"axe": ["Wide Swing", "Hook", "Cleaving Step", "Falling Axe", "Deep Chop", "Hurl"],
		&"spear": ["Long Thrust", "Advancing Thrust", "Retreating Thrust", "Brace", "Impale", "Twist"],
		&"hammer": ["Stunning Blow", "Knockback", "Bonebreaker", "Crushing Leap", "Area Smash"],
		&"short_blade": ["Slip Inside", "Quick Cut", "Gap Strike", "Impale", "Twist", "Backstep Cut", "Rush of Cuts"],
		&"two_handed": ["Weapon Guard", "Hard Parry", "Overwhelming Blow", "Driving Blow"],
		&"small_shield": ["Deflect", "Shield Tap", "Shield Check"],
		&"large_shield": ["Shield Bash", "Shield Advance", "Wall Press"],
		&"unarmed": ["Quick Jab", "Palm Strike", "Clinch", "Trip", "Disengage Step"],
	}
	var valid_shapes := [&"single", &"line", &"arc", &"self_adjacent", &"self_lane", &"self_guard"]
	var valid_moves := [&"none", &"advance_to_target", &"retreat_step", &"pass_through", &"side_step", &"crushing_leap", &"lance_brace", &"active_guard", &"hard_parry", &"deflect", &"clinch_turn", &"disengage"]

	for wa: WeaponArtData in weapon_arts.values():
		if wa.stamina_cost <= 0 or wa.time_cost <= 0:
			validation_errors.append("WeaponArt %s must have stamina_cost > 0 and time_cost > 0" % wa.id)
		if wa.min_range < 1 or wa.max_range < wa.min_range:
			validation_errors.append("WeaponArt %s has invalid range %d..%d" % [wa.id, wa.min_range, wa.max_range])
		if not valid_shapes.has(wa.targeting_shape):
			validation_errors.append("WeaponArt %s has unknown targeting_shape '%s'" % [wa.id, wa.targeting_shape])
		if not valid_moves.has(wa.movement_pattern):
			validation_errors.append("WeaponArt %s has unknown movement_pattern '%s'" % [wa.id, wa.movement_pattern])
		if wa.icon_id == "" or wa.vfx_id == &"":
			validation_errors.append("WeaponArt %s missing icon_id or vfx_id" % wa.id)

	for fam in required_movesets.keys():
		var fam_arts := get_weapon_arts_for_family(fam)
		var names_in_fam: Array[String] = []
		for fa in fam_arts:
			names_in_fam.append(fa.display_name)
		for req_name in (required_movesets[fam] as Array):
			var found := false
			for aname in names_in_fam:
				if aname == req_name or (req_name == "Hurl" and aname == "Hurl Axe"):
					found = true
					break
			if not found:
				validation_errors.append("Weapon family '%s' missing required art '%s'" % [fam, req_name])

	for w: WeaponData in weapons.values():
		if w.hand_requirement == 2 and w.offhand_compatible:
			validation_errors.append("Two-handed weapon %s cannot mark offhand_compatible=true" % w.id)
		for aid in w.available_art_ids:
			if not weapon_arts.has(aid):
				validation_errors.append("Weapon %s references missing weapon art %s" % [w.id, aid])

	for anat: AnatomyDefinition in anatomies.values():
		var reg_ids: Dictionary = {}
		for reg: BodyRegionDefinition in anat.body_regions:
			if reg != null and reg.id != &"":
				reg_ids[reg.id] = true
		for reg: BodyRegionDefinition in anat.body_regions:
			if reg == null:
				continue
			if reg.parent_region_id != &"" and not reg_ids.has(reg.parent_region_id):
				validation_errors.append("Anatomy %s region %s references missing parent %s" % [anat.id, reg.id, reg.parent_region_id])
			if reg.diagram_pos.x < 0 or reg.diagram_pos.y < 0:
				validation_errors.append("Anatomy %s region %s missing diagram layout coordinates" % [anat.id, reg.id])
		for org: OrganDefinition in anat.organ_definitions:
			if org == null:
				continue
			if not reg_ids.has(org.region_id):
				validation_errors.append("Anatomy %s organ %s references missing region %s" % [anat.id, org.id, org.region_id])

	for ac: ActorData in actors.values():
		if ac.anatomy_id != &"" and not anatomies.has(ac.anatomy_id):
			validation_errors.append("Actor %s references missing anatomy %s" % [ac.id, ac.anatomy_id])
		if ac.variation_profile_id != &"" and not variation_profiles.has(ac.variation_profile_id):
			validation_errors.append("Actor %s references missing variation profile %s" % [ac.id, ac.variation_profile_id])

	for vp: SpeciesVariationProfileData in variation_profiles.values():
		for tid in vp.trait_pool:
			if not variation_traits.has(tid):
				validation_errors.append("VariationProfile %s references missing trait %s" % [vp.id, tid])

	# Sec 12.5 Research Content Validation
	for it: ItemData in items.values():
		for tag in it.simulation_tags:
			if not VALID_RESEARCH_TAGS.has(tag):
				validation_errors.append("Unknown simulation tag '%s' on item %s" % [tag, it.id])
		for tag in it.known_after_survey:
			if not it.simulation_tags.has(tag):
				validation_errors.append("Survey tag '%s' missing from simulation_tags on item %s" % [tag, it.id])
		for tag in it.known_after_characterization:
			if not it.simulation_tags.has(tag):
				validation_errors.append("Characterization tag '%s' missing from simulation_tags on item %s" % [tag, it.id])

	for pr: ExperimentProtocolData in protocols.values():
		if pr.required_equipment_id != &"" and not lab_equipment.has(pr.required_equipment_id):
			validation_errors.append("Protocol %s references missing equipment %s" % [pr.id, pr.required_equipment_id])

	var seen_exact_signatures: Dictionary = {}
	for er: ExperimentRuleData in experiment_rules.values():
		if er.required_protocol_id != &"" and not protocols.has(er.required_protocol_id):
			validation_errors.append("Rule %s references missing protocol %s" % [er.id, er.required_protocol_id])
		if er.required_equipment_id != &"" and not lab_equipment.has(er.required_equipment_id):
			validation_errors.append("Rule %s references missing equipment %s" % [er.id, er.required_equipment_id])
		var sig_parts: Array[String] = []
		for req_k in er.inputs.keys():
			if not items.has(StringName(req_k)):
				validation_errors.append("Rule %s references unknown input item %s" % [er.id, req_k])
			var qty := int(er.inputs[req_k])
			if qty <= 0:
				validation_errors.append("Rule %s has invalid input quantity %d for %s" % [er.id, qty, req_k])
			sig_parts.append("%s:%d" % [String(req_k), qty])
		sig_parts.sort()
		var sig := "%s|%s" % [String(er.required_protocol_id), "+".join(sig_parts)]
		if not er.inputs.is_empty():
			if seen_exact_signatures.has(sig):
				validation_errors.append("Ambiguous experiment rules '%s' and '%s' share signature %s" % [seen_exact_signatures[sig], er.id, sig])
			seen_exact_signatures[sig] = String(er.id)
		if er.result_type == &"blueprint":
			var has_craft := false
			for cr: CraftingRecipeData in crafting_recipes.values():
				if cr.required_blueprint_id == er.result_unlock_id:
					has_craft = true
					break
			if not has_craft:
				validation_errors.append("Rule %s unlocks blueprint '%s' with no matching CraftingRecipeData" % [er.id, er.result_unlock_id])

	for cr: CraftingRecipeData in crafting_recipes.values():
		if cr.credit_cost < 0 or cr.output_quantity <= 0:
			validation_errors.append("CraftingRecipe %s has negative cost or invalid output quantity" % cr.id)
		for in_k in cr.inputs.keys():
			if not items.has(StringName(in_k)) or int(cr.inputs[in_k]) <= 0:
				validation_errors.append("CraftingRecipe %s has invalid input %s" % [cr.id, in_k])
		if cr.output_kind == &"weapon" and not weapons.has(cr.output_id):
			validation_errors.append("CraftingRecipe %s references missing weapon %s" % [cr.id, cr.output_id])
		elif cr.output_kind == &"module" and not modules.has(cr.output_id):
			validation_errors.append("CraftingRecipe %s references missing module %s" % [cr.id, cr.output_id])
		elif cr.output_kind == &"consumable" and not medical_items.has(cr.output_id):
			validation_errors.append("CraftingRecipe %s references missing consumable %s" % [cr.id, cr.output_id])

	for hp: HeadquartersProjectData in hq_projects.values():
		if hp.credit_cost < 0:
			validation_errors.append("HQ Project %s has negative credit_cost" % hp.id)
		for mk in hp.material_costs.keys():
			if not items.has(StringName(mk)) or int(hp.material_costs[mk]) <= 0:
				validation_errors.append("HQ Project %s has invalid material cost %s" % [hp.id, mk])
		for pp in hp.prerequisite_project_ids:
			if not hq_projects.has(pp):
				validation_errors.append("HQ Project %s references missing prerequisite project %s" % [hp.id, pp])

	for ob: ResearchObservationData in observations.values():
		for tag in [ob.require_both_have_tag, ob.require_any_has_tag]:
			if tag != &"" and not VALID_RESEARCH_TAGS.has(tag):
				validation_errors.append("Observation %s references unknown tag %s" % [ob.id, tag])
		for tag in ob.require_pair_tags:
			if not VALID_RESEARCH_TAGS.has(tag):
				validation_errors.append("Observation %s references unknown pair tag %s" % [ob.id, tag])

	# Sec 14.4 v0.4 Simulation Content Validation
	for liq: LiquidData in liquids.values():
		if liq.max_depth < 1 or liq.max_depth > 3 or liq.max_spread_radius <= 0 or liq.max_cells <= 0:
			validation_errors.append("Liquid %s has out-of-range depth/radius/cap" % liq.id)
	for gas: GasData in gases.values():
		if gas.max_density < 1 or gas.max_density > 3 or gas.spread_radius <= 0 or gas.max_active_cells <= 0:
			validation_errors.append("Gas %s has out-of-range density/radius/cap" % gas.id)
		if gas.applies_status_id != &"" and not statuses.has(gas.applies_status_id):
			validation_errors.append("Gas %s references missing status %s" % [gas.id, gas.applies_status_id])
	for f: FireData in fires.values():
		if f.max_new_cells_per_turn <= 0 or f.default_lifetime <= 0:
			validation_errors.append("Fire %s has invalid cap/lifetime" % f.id)
		if f.emits_gas_id != &"" and not gases.has(f.emits_gas_id):
			validation_errors.append("Fire %s emits missing gas %s" % [f.id, f.emits_gas_id])
	for ent: WorldEntityData in entities.values():
		if ent.material_id != &"" and not materials.has(ent.material_id):
			validation_errors.append("Entity %s references missing material %s" % [ent.id, ent.material_id])
		if ent.emits_liquid_id != &"" and not liquids.has(ent.emits_liquid_id):
			validation_errors.append("Entity %s emits missing liquid %s" % [ent.id, ent.emits_liquid_id])
		if ent.emits_gas_id != &"" and not gases.has(ent.emits_gas_id):
			validation_errors.append("Entity %s emits missing gas %s" % [ent.id, ent.emits_gas_id])

	for ac: ActorData in actors.values():
		if not AssetRegistry.has_asset(ac.sprite_id):
			validation_errors.append("Missing sprite '%s' for actor %s" % [ac.sprite_id, ac.id])

	for enc: EncounterData in encounters.values():
		for eid in enc.enemy_ids:
			if not actors.has(eid):
				validation_errors.append("Encounter %s references missing actor %s" % [enc.id, eid])

	for lt: LootTableData in loot_tables.values():
		for ge in lt.guaranteed_entries:
			var iid := String(ge.get("item_id", ""))
			if iid == "archive_tablet" or iid == "core_specimen":
				validation_errors.append("LootTable %s must not contain boss progression item %s" % [lt.id, iid])
		for we in lt.weighted_entries:
			var iid := String(we.get("item_id", ""))
			if iid == "archive_tablet" or iid == "core_specimen":
				validation_errors.append("LootTable %s must not contain boss progression item %s" % [lt.id, iid])

	for r: RoomData in rooms:
		if r.is_safe_room and not r.allowed_encounters.is_empty():
			validation_errors.append("Safe room %s must not have allowed_encounters" % r.id)
		for enc_id in r.allowed_encounters:
			if not encounters.has(enc_id):
				validation_errors.append("Room %s references missing encounter %s" % [r.id, enc_id])
		for isp in r.interactable_spawns:
			var def_id: StringName = isp.get("def_id", &"")
			if not entities.has(def_id):
				validation_errors.append("Room %s references missing entity %s" % [r.id, def_id])
			var lp: Vector2i = isp.get("local_pos", Vector2i(-1, -1))
			if not is_local_cell_playable(r, lp):
				validation_errors.append("Room %s interactable %s at %s is not playable" % [r.id, def_id, lp])
		for sp in r.spawn_markers:
			if not is_local_cell_playable(r, sp):
				validation_errors.append("Room %s spawn marker %s is not playable" % [r.id, sp])

	var anat_errs := AnatomyGraphValidator.validate_all()
	for ae in anat_errs:
		validation_errors.append(ae)

	if not validation_errors.is_empty():
		for err in validation_errors:
			push_warning("ContentValidation: " + err)
	return validation_errors


static func is_local_cell_playable(r: RoomData, lp: Vector2i) -> bool:
	for conn in r.connectors:
		if conn.get("local_pos") == lp:
			return true
	if lp.x <= 0 or lp.x >= r.room_size.x - 1 or lp.y <= 0 or lp.y >= r.room_size.y - 1:
		return false
	for vr in r.void_rects:
		if vr.has_point(lp):
			return false
	if r.interior_wall_cells.has(lp):
		return false
	return true


static func _build_knowledge() -> void:
	knowledge_notes["note_intake_log"] = {
		"title": "Intake Terminal Log",
		"body": "Entry Vestibule records confirm Annex lockdown, branching maintenance/incubation wings, and an active Field Requisition terminal mid-route.",
	}
	knowledge_notes["note_research_log"] = {
		"title": "Bioelectric Compatibility Log",
		"body": "Fungal tissue stabilizes when paired with drone processors. Glass specimen tanks block movement without obstructing sight or gunfire.",
	}
	knowledge_notes["note_research_desk"] = {
		"title": "Lab Bench Field Note",
		"body": "Handwritten note: 'Dual fungal samples can filter airborne spores; dual drone processors yield reinforced arm actuators.'",
	}
	knowledge_notes["note_checkpoint_log"] = {
		"title": "Checkpoint Dispatch",
		"body": "North branch loops through the Specimen Vault into Containment Ward. East proceeds directly to Containment Ward.",
	}
	knowledge_notes["note_central_console"] = {
		"title": "Central Archive Console",
		"body": "Console references an Archive Tablet bound inside the Rooted Custodian. Decipherable at the Headquarters Library.",
	}
	knowledge_notes["note_boss_defeated"] = {
		"title": "Rooted Custodian Neutralized",
		"body": "The Annex's central security unit was fused with deep fungal roots. Its recovered Archive Tablet contains active arcane notation.",
	}
