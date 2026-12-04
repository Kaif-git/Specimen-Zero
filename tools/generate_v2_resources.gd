extends SceneTree


func _init() -> void:
	for sub in ["items", "weapons", "ammo", "modules", "medical", "abilities", "statuses", "hazards", "recipes", "lab_equipment", "protocols", "experiment_rules", "observations", "crafting_recipes", "hq_projects", "training_focuses", "materials", "liquids", "gases", "fires", "reactions", "actors", "objects", "encounters", "topologies", "incidents", "field_orders", "loot_tables", "rooms"]:
		DirAccess.make_dir_recursive_absolute("res://data/" + sub)

	_gen_items()
	_gen_weapons()
	_gen_ammo()
	_gen_modules()
	_gen_medical()
	_gen_statuses()
	_gen_hazards()
	_gen_abilities()
	_gen_recipes()
	_gen_lab_equipment()
	_gen_protocols()
	_gen_experiment_rules()
	_gen_observations()
	_gen_crafting_recipes()
	_gen_hq_projects()
	_gen_training_focuses()
	_gen_materials()
	_gen_liquids()
	_gen_gases()
	_gen_fires()
	_gen_reactions()
	_gen_actors()
	_gen_objects()
	_gen_encounters()
	_gen_topologies()
	_gen_incidents()
	_gen_field_orders()
	_gen_loot_tables()
	_gen_rooms()

	print("Generated all v0.2 + v0.3 + v0.4 + v0.5 + v0.6 .tres resources in res://data/")
	quit(0)


func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Failed to save %s: %s" % [path, err])


func _eff(etype: StringName, amt: int = 0, dtype: StringName = &"physical", sid: StringName = &"", dur: int = 0, req: StringName = &"", cons: bool = false, bonus: int = 0, fid: StringName = &"", rad: int = 1) -> EffectData:
	var e := EffectData.new()
	e.effect_type = etype
	e.amount = amt
	e.damage_type = dtype
	e.status_id = sid
	e.duration_turns = dur
	e.requires_status = req
	e.consume_required_status = cons
	e.bonus_amount = bonus
	e.field_id = fid
	e.area_radius = rad
	return e


func _gen_items() -> void:
	# [id, name, desc, cat, fam, persist, legacy_props, sources, sim_tags, mat_tags, survey_tags, char_tags, survey_txt, char_txt, lab_input]
	var specs := [
		[
			&"fungal_tissue", "Fungal Tissue",
			"Fibrous bioluminescent mycelium sample recovered from fungal hosts and incubation units.",
			&"sample", &"biological", true, ["organic", "conductive-reactive"],
			[&"spore_crawler", &"spore_stalker", &"incubation_cabinet"],
			[&"organic", &"regenerative", &"conductive"], [&"organic"],
			[&"organic", &"regenerative"], [&"conductive"],
			"Cellular filaments exhibit rapid regenerative growth.",
			"Bioelectric assay confirms the mycelium conducts weak current cleanly.",
			true
		],
		[
			&"dense_tissue", "Dense Tissue",
			"Compressed fibrous structural tissue harvested from heavy Annex specimens.",
			&"sample", &"biological", true, ["organic", "dense-fiber", "resilient"],
			[&"containment_brute"],
			[&"organic", &"dense", &"impact_resistant", &"regenerative"], [&"organic"],
			[&"organic", &"dense"], [&"impact_resistant", &"regenerative"],
			"Tightly braided muscle-mycelial fibers resist deformation.",
			"High-impact stress testing shows remarkable kinetic dampening alongside cellular regrowth.",
			true
		],
		[
			&"spore_sac", "Spore Sac",
			"Intact pressurized spore gland from a fungal mortar organism.",
			&"sample", &"biological", true, ["organic", "volatile-spores", "bio-reactive"],
			[&"spore_lobber", &"specimen_cabinet"],
			[&"organic", &"spore_bearing", &"volatile"], [&"organic"],
			[&"organic", &"spore_bearing"], [&"volatile"],
			"Contains viable dormant spores suspended in aerosol fluid.",
			"Compounds volatilize rapidly unless buffered inside a biological culture vessel.",
			true
		],
		[
			&"drone_processor", "Drone Processor",
			"Compact security logic module with exposed conductive copper leads.",
			&"sample", &"mechanical", true, ["mechanical", "conductive"],
			[&"security_drone", &"specimen_cabinet"],
			[&"mechanical", &"computational", &"conductive", &"power_storage"], [&"mechanical", &"conductive"],
			[&"mechanical", &"computational"], [&"conductive", &"power_storage"],
			"Standardized facility logic board retaining patrol telemetry.",
			"Capacitive substrate sustains regulated electrical induction surges.",
			true
		],
		[
			&"hybrid_sample", "Hybrid Sample",
			"Fungal filaments fused directly into micro-actuators and alloy plating.",
			&"sample", &"hybrid", true, ["organic", "mechanical", "resonance-capable"],
			[&"grafted_sentinel", &"containment_brute", &"sealed_specimen_cabinet"],
			[&"organic", &"mechanical", &"hybrid", &"mechanical_interface", &"conductive"], [&"hybrid", &"conductive"],
			[&"hybrid", &"mechanical_interface"], [&"conductive", &"organic", &"mechanical"],
			"Biological roots bind mechanically to alloy joints without rejection.",
			"The fused junction conducts bioelectric signals across both organic and metal layers.",
			true
		],
		[
			&"core_specimen", "Core Specimen",
			"Dense central neural-mycelial cluster harvested from the Rooted Custodian.",
			&"sample", &"hybrid", true, ["boss-specimen", "hybrid", "conductive"],
			[&"rooted_custodian"],
			[&"hybrid", &"anomalous", &"resonant", &"conductive"], [&"hybrid", &"conductive"],
			[&"anomalous", &"hybrid"], [&"resonant", &"conductive"],
			"Central core shows anomalous structural geometry fused with Annex machinery.",
			"Emits a steady arcane-adjacent harmonic pulse responsive to focused electrical induction.",
			true
		],
		[
			&"archive_tablet", "Archive Tablet",
			"Etched slate-alloy tablet inscribed with anomalous geometric notation.",
			&"document", &"knowledge", true, ["ancient-notation", "decipherable"],
			[&"rooted_custodian"],
			[&"arcane_text", &"anomalous"], [&"stone", &"metal"],
			[&"arcane_text"], [&"anomalous"],
			"Inscribed with pre-Annex geometric notation. Study in Headquarters Library.",
			"Library linguistic correlation unlocks Arcane Pulse; incompatible with lab mixing slots.",
			false
		],
		[
			&"credits", "Credits",
			"Facility scrip used at Headquarters and Field Requisition terminals.",
			&"resource", &"", false, [],
			[&"supply_crate"], [], [], [], [], "", "", false
		],
		[
			&"mechanical_salvage", "Mechanical Salvage",
			"Usable alloy struts, coils, and fasteners for workshop fabrication.",
			&"salvage", &"", true, ["conductive", "structural"],
			[&"security_drone", &"security_sentry", &"salvage_crate"],
			[&"mechanical", &"conductive"], [&"mechanical", &"conductive"],
			[&"mechanical"], [&"conductive"],
			"Standard facility scrap metal, copper coils, and structural housings.",
			"Raw alloy coils conduct current cleanly during workshop fabrication.",
			true
		],
	]
	for s in specs:
		var it := ItemData.new()
		it.id = s[0]
		it.display_name = s[1]
		it.description = s[2]
		it.icon_id = String(s[0])
		it.category = s[3]
		it.sample_family = s[4]
		it.is_persistent_when_collected = s[5]
		var props: Array[String] = []
		for p in s[6]: props.append(String(p))
		it.known_properties = props
		var src: Array[StringName] = []
		for t in s[7]: src.append(t)
		it.source_tags = src
		var sim: Array[StringName] = []
		for t in s[8]: sim.append(t)
		it.simulation_tags = sim
		var mat: Array[StringName] = []
		for t in s[9]: mat.append(t)
		it.material_tags = mat
		var ks: Array[StringName] = []
		for t in s[10]: ks.append(t)
		it.known_after_survey = ks
		var kc: Array[StringName] = []
		for t in s[11]: kc.append(t)
		it.known_after_characterization = kc
		it.analysis_text = String(s[12])
		it.characterization_text = String(s[13])
		it.can_be_used_as_experiment_input = bool(s[14])
		_save(it, "res://data/items/%s.tres" % String(it.id))


func _gen_weapons() -> void:
	var field := WeaponData.new()
	field.id = &"field_implement"
	field.display_name = "Field Implement"
	field.description = "Standard heavy lab pry-bar and specimen probe."
	field.weapon_kind = &"melee"
	field.damage = 4
	field.damage_type = &"physical"
	field.range = 1
	_save(field, "res://data/weapons/field_implement.tres")

	var res := WeaponData.new()
	res.id = &"resonance_implement"
	res.display_name = "Resonance Implement"
	res.description = "Tuned hybrid-substrate baton amplifying close-range impacts."
	res.weapon_kind = &"melee"
	res.damage = 6
	res.damage_type = &"kinetic"
	res.range = 1
	res.unlock_condition_id = &"recipe_resonance_implement"
	_save(res, "res://data/weapons/resonance_implement.tres")

	var pistol := WeaponData.new()
	pistol.id = &"service_pistol"
	pistol.display_name = "Service Pistol"
	pistol.description = "Reliable semi-auto security sidearm using light rounds (8-round mag, Range 6)."
	pistol.weapon_kind = &"firearm"
	pistol.damage = 5
	pistol.damage_type = &"physical"
	pistol.range = 6
	pistol.magazine_size = 8
	pistol.ammo_type = &"light_round"
	pistol.reload_turns = 1
	_save(pistol, "res://data/weapons/service_pistol.tres")

	var shot := WeaponData.new()
	shot.id = &"breach_shotgun"
	shot.display_name = "Breach Shotgun"
	shot.description = "Short-range heavy security shotgun (2-shell mag, Range 3, 8 DMG)."
	shot.weapon_kind = &"firearm"
	shot.damage = 8
	shot.damage_type = &"physical"
	shot.range = 3
	shot.magazine_size = 2
	shot.ammo_type = &"shotgun_shell"
	shot.reload_turns = 1
	shot.credit_price = 24
	_save(shot, "res://data/weapons/breach_shotgun.tres")


func _gen_ammo() -> void:
	var lr := AmmoData.new()
	lr.id = &"light_round"
	lr.display_name = "Light Rounds"
	lr.description = "Standard 9mm security pistol cartridges."
	lr.pack_size = 8
	lr.hq_price = 10
	lr.field_price = 8
	lr.max_expedition_reserve = 32
	_save(lr, "res://data/ammo/light_round.tres")

	var sh := AmmoData.new()
	sh.id = &"shotgun_shell"
	sh.display_name = "Shotgun Shells"
	sh.description = "Heavy 12-gauge buckshot shells for the Breach Shotgun."
	sh.pack_size = 4
	sh.hq_price = 12
	sh.field_price = 10
	sh.max_expedition_reserve = 16
	_save(sh, "res://data/ammo/shotgun_shell.tres")


func _gen_modules() -> void:
	var optic := ModuleData.new()
	optic.id = &"targeting_optic"
	optic.display_name = "Targeting Optic"
	optic.description = "Head augment: +1 firearm effective range."
	optic.slot = &"head"
	optic.firearm_range_bonus = 1
	optic.hq_price = 15
	_save(optic, "res://data/modules/targeting_optic.tres")

	var arm := ModuleData.new()
	arm.id = &"reinforced_armature"
	arm.display_name = "Reinforced Armature"
	arm.description = "Arm augment: +2 bump-melee damage."
	arm.slot = &"arm"
	arm.melee_damage_bonus = 2
	arm.craft_salvage_cost = 2
	arm.craft_credit_cost = 12
	arm.unlock_condition_id = &"recipe_reinforced_armature"
	_save(arm, "res://data/modules/reinforced_armature.tres")

	var torso := ModuleData.new()
	torso.id = &"biofilter_torso"
	torso.display_name = "Biofilter Torso"
	torso.description = "Torso augment: reduces incoming Spored status duration by 1 turn (min 0)."
	torso.slot = &"torso"
	torso.status_duration_reduction = {"spored": 1}
	torso.unlock_condition_id = &"recipe_biofilter_torso"
	_save(torso, "res://data/modules/biofilter_torso.tres")

	var dermis := ModuleData.new()
	dermis.id = &"dense_dermis"
	dermis.display_name = "Dense Dermis"
	dermis.description = "Torso augment: -1 incoming physical melee damage (min 1). Drawback: +1 electrical damage received."
	dermis.slot = &"torso"
	dermis.physical_melee_damage_taken_mod = -1
	dermis.electrical_damage_taken_mod = 1
	dermis.craft_salvage_cost = 2
	dermis.craft_credit_cost = 20
	dermis.unlock_condition_id = &"blueprint_dense_dermis"
	_save(dermis, "res://data/modules/dense_dermis.tres")

	var res_mod := ModuleData.new()
	res_mod.id = &"core_resonator"
	res_mod.display_name = "Core Resonator"
	res_mod.description = "Head augment: +1 Arcane Pulse effective range (capped at 5)."
	res_mod.slot = &"head"
	res_mod.ability_range_bonus = {"arcane_pulse": 1}
	res_mod.craft_salvage_cost = 3
	res_mod.craft_credit_cost = 25
	res_mod.unlock_condition_id = &"blueprint_core_resonator"
	_save(res_mod, "res://data/modules/core_resonator.tres")


func _gen_medical() -> void:
	var med := MedicalItemData.new()
	med.id = &"field_medkit"
	med.display_name = "Field Medkit"
	med.description = "Compact trauma injector. Restores 8 HP (consumes 1 turn)."
	med.icon_id = "pickup_medkit"
	med.stack_limit = 3
	med.target_mode = &"self"
	med.range = 0
	med.hq_price = 18
	med.field_price = 12
	med.effects = [_eff(&"heal_actor", 8, &"healing")]
	_save(med, "res://data/medical/field_medkit.tres")

	var smk := MedicalItemData.new()
	smk.id = &"smoke_canister"
	smk.display_name = "Smoke Canister"
	smk.description = "Deploys a 3x3 smoke cloud blocking sight for 2 turns (Range 4, 1 turn)."
	smk.icon_id = "pickup_salvage"
	smk.stack_limit = 2
	smk.target_mode = &"visible_tile"
	smk.range = 4
	smk.hq_price = 14
	smk.field_price = 10
	smk.effects = [_eff(&"create_temporary_field", 0, &"none", &"", 2, &"", false, 0, &"smoke_cloud", 1)]
	_save(smk, "res://data/medical/smoke_canister.tres")

	var sup := MedicalItemData.new()
	sup.id = &"spore_suppressant"
	sup.display_name = "Spore Suppressant"
	sup.description = "Clears Spored and grants Spore Resistant for 3 turns (1 turn)."
	sup.icon_id = "pickup_medkit"
	sup.stack_limit = 3
	sup.target_mode = &"self"
	sup.range = 0
	sup.hq_price = 0
	sup.field_price = 10
	sup.effects = [
		_eff(&"remove_status", 0, &"none", &"spored"),
		_eff(&"apply_status", 0, &"none", &"spore_resistant", 3),
	]
	_save(sup, "res://data/medical/spore_suppressant.tres")


func _gen_statuses() -> void:
	var ch := StatusData.new()
	ch.id = &"charged"
	ch.display_name = "Charged"
	ch.description = "Charged: Arcane Pulse deals +3 bonus damage and consumes this effect."
	ch.duration_turns = 2
	ch.tick_damage = 0
	ch.icon_id = "status_charged"
	ch.accent_color = Color(0.28, 0.88, 0.98)
	_save(ch, "res://data/statuses/charged.tres")

	var sp := StatusData.new()
	sp.id = &"spored"
	sp.display_name = "Spored"
	sp.description = "Spored: Takes 1 damage at the end of each affected turn."
	sp.duration_turns = 2
	sp.tick_damage = 1
	sp.icon_id = "status_spored"
	sp.accent_color = Color(0.78, 0.36, 0.28)
	_save(sp, "res://data/statuses/spored.tres")

	var sr := StatusData.new()
	sr.id = &"spore_resistant"
	sr.display_name = "Spore Resistant"
	sr.description = "Spore Resistant: Immune to incoming Spored status effects."
	sr.duration_turns = 3
	sr.tick_damage = 0
	sr.icon_id = "status_charged"
	sr.accent_color = Color(0.42, 0.88, 0.56)
	sr.blocks_statuses = [&"spored"]
	_save(sr, "res://data/statuses/spore_resistant.tres")

	var wet := StatusData.new()
	wet.id = &"wet"
	wet.display_name = "Wet"
	wet.description = "Wet: Conducts electricity with adjacent water/metal; +1 electrical damage received."
	wet.duration_turns = 2
	wet.tick_damage = 0
	wet.icon_id = "status_charged"
	wet.accent_color = Color(0.28, 0.65, 0.98)
	wet.conductive_link = true
	wet.electrical_damage_bonus = 1
	_save(wet, "res://data/statuses/wet.tres")

	var chd := StatusData.new()
	chd.id = &"chilled"
	chd.display_name = "Chilled"
	chd.description = "Chilled: Surface frost reduces push resistance by 1 tier for 1 turn."
	chd.duration_turns = 1
	chd.tick_damage = 0
	chd.icon_id = "status_charged"
	chd.accent_color = Color(0.64, 0.90, 1.0)
	chd.push_resistance_mod = -1
	_save(chd, "res://data/statuses/chilled.tres")


func _gen_hazards() -> void:
	var elec := HazardData.new()
	elec.id = &"electrical_floor"
	elec.display_name = "Electrical Floor"
	elec.description = "Exposed high-voltage grid. Deals 3 damage (+1 if conductive, -1 if purely organic)."
	elec.damage = 3
	elec.damage_type = &"electrical"
	elec.bonus_damage_if_tagged = {"conductive": 1}
	elec.organic_only_reduction = 1
	elec.blocks_sight = false
	elec.default_duration = -1
	elec.sprite_id = "hazard_electric"
	_save(elec, "res://data/hazards/electrical_floor.tres")

	var smoke := HazardData.new()
	smoke.id = &"smoke_cloud"
	smoke.display_name = "Smoke Cloud"
	smoke.description = "Dense obscuring aerosol. Blocks visual line of sight."
	smoke.damage = 0
	smoke.damage_type = &"none"
	smoke.blocks_sight = true
	smoke.default_duration = 2
	smoke.sprite_id = "smoke_cloud"
	_save(smoke, "res://data/hazards/smoke_cloud.tres")


func _gen_abilities() -> void:
	var rep := AbilityData.new()
	rep.id = &"repulsor_burst"
	rep.display_name = "Repulsor Burst"
	rep.description = "Kinetic pulse hitting all 4 adjacent cells (2 DMG + Push 1 cell away). Cooldown: 4 turns."
	rep.icon_id = "repulsor_burst"
	rep.target_mode = &"self_adjacent"
	rep.range = 1
	rep.area_shape = &"cardinal_adjacent"
	rep.requires_los = false
	rep.cooldown_turns = 4
	rep.effects = [
		_eff(&"damage", 2, &"kinetic"),
		_eff(&"push_actor", 1, &"kinetic"),
	]
	_save(rep, "res://data/abilities/repulsor_burst.tres")

	var ovc := AbilityData.new()
	ovc.id = &"overclock_strike"
	ovc.display_name = "Overclock Strike"
	ovc.description = "High-output strike against 1 adjacent hostile for 9 kinetic damage. Cooldown: 3 turns."
	ovc.icon_id = "overclock_strike"
	ovc.target_mode = &"adjacent_hostile"
	ovc.range = 1
	ovc.area_shape = &"single"
	ovc.requires_los = true
	ovc.cooldown_turns = 3
	ovc.effects = [_eff(&"damage", 9, &"kinetic")]
	_save(ovc, "res://data/abilities/overclock_strike.tres")

	var arc := AbilityData.new()
	arc.id = &"arcane_pulse"
	arc.display_name = "Arcane Pulse"
	arc.description = "Deciphered arcane strike (Range 4, 5 DMG, +3 & consumes Charged). Cooldown: 3 turns."
	arc.icon_id = "arcane_pulse"
	arc.target_mode = &"visible_hostile"
	arc.range = 4
	arc.max_range = 5
	arc.area_shape = &"single"
	arc.requires_los = true
	arc.cooldown_turns = 3
	arc.unlock_condition_id = &"archive_tablet_deciphered"
	arc.effects = [_eff(&"damage", 5, &"arcane", &"", 0, &"charged", true, 3)]
	_save(arc, "res://data/abilities/arcane_pulse.tres")


func _gen_recipes() -> void:
	var r1 := RecipeData.new()
	r1.id = &"recipe_bioelectric_interface"
	r1.display_name = "Bioelectric Interface Study"
	r1.description = "Pairs fungal tissue with a conductive drone processor."
	r1.inputs = {"fungal_tissue": 1, "drone_processor": 1}
	r1.result_unlock_id = &"conductive_graft"
	r1.result_type = &"mutation"
	r1.discovery_message = "The fungal tissue's response pattern remains stable when paired with the drone processor's electrical substrate. Conductive Graft unlocked."
	_save(r1, "res://data/recipes/recipe_bioelectric_interface.tres")

	var r2 := RecipeData.new()
	r2.id = &"recipe_resonance_implement"
	r2.display_name = "Resonance Implement Blueprint"
	r2.description = "Stabilizes a hybrid sample using a drone processor."
	r2.inputs = {"drone_processor": 1, "hybrid_sample": 1}
	r2.result_unlock_id = &"resonance_implement"
	r2.result_type = &"blueprint"
	r2.discovery_message = "The hybrid interface can stabilize a compact resonance channel. Resonance Implement blueprint unlocked."
	_save(r2, "res://data/recipes/recipe_resonance_implement.tres")

	var r3 := RecipeData.new()
	r3.id = &"recipe_reinforced_armature"
	r3.display_name = "Reinforced Armature Blueprint"
	r3.description = "Combines dual drone servo-processors into an arm strength augment."
	r3.inputs = {"drone_processor": 2}
	r3.result_unlock_id = &"reinforced_armature"
	r3.result_type = &"blueprint"
	r3.discovery_message = "Synchronized drone actuators yield a high-torque Arm module blueprint: Reinforced Armature (+2 Melee DMG)."
	_save(r3, "res://data/recipes/recipe_reinforced_armature.tres")

	var r4 := RecipeData.new()
	r4.id = &"recipe_biofilter_torso"
	r4.display_name = "Biofilter Torso Synthesis"
	r4.description = "Cultivates dual fungal tissues into a spore-filtering chest module."
	r4.inputs = {"fungal_tissue": 2}
	r4.result_unlock_id = &"biofilter_torso"
	r4.result_type = &"module"
	r4.discovery_message = "Cross-cultured mycelium forms an active spore-neutralizing filter. Biofilter Torso (-1 Spored duration) synthesized."
	_save(r4, "res://data/recipes/recipe_biofilter_torso.tres")


func _gen_lab_equipment() -> void:
	var eqs := [
		[&"basic_analyzer", "Basic Analyzer", "Baseline optical and mass analyzer for initial sample surveys.", true, &"", &"", &"", []],
		[&"standard_mixing_station", "Standard Mixing Station", "Baseline reagent and pairwise mixing bench.", true, &"", &"", &"", [&"standard_assay"]],
		[&"culture_incubator", "Culture Incubator", "Temperature-stabilized chamber for sustained fungal culture assays.", false, &"spore_sac", &"surveyed", &"fungal_tissue", [&"culture_incubation"]],
		[&"electrical_induction_rig", "Electrical Induction Rig", "Regulated high-voltage induction bench for conductive and resonant cores.", false, &"drone_processor", &"characterized", &"", [&"electrical_induction"]],
		[&"hybrid_integration_bench", "Hybrid Integration Bench", "Precision interface rig for bonding organic structures onto mechanical substrates.", false, &"hybrid_sample", &"characterized", &"", [&"hybrid_integration"]],
	]
	for spec in eqs:
		var eq := LaboratoryEquipmentData.new()
		eq.id = spec[0]
		eq.display_name = spec[1]
		eq.description = spec[2]
		eq.starting_unlocked = bool(spec[3])
		eq.unlocked_by_specimen_id = spec[4]
		eq.unlocked_by_stage = spec[5]
		eq.unlocked_by_secondary_specimen_id = spec[6]
		var pids: Array[StringName] = []
		for pid in spec[7]: pids.append(pid)
		eq.supported_protocol_ids = pids
		_save(eq, "res://data/lab_equipment/%s.tres" % String(eq.id))


func _gen_protocols() -> void:
	var specs := [
		[&"standard_assay", "Standard Assay", "Baseline physical and chemical pairwise assay.", &"standard_mixing_station", [&"organic", &"mechanical", &"hybrid"], "Starting protocol.", "Compare samples at ambient laboratory temperature."],
		[&"culture_incubation", "Culture Incubation", "Sustained nutrient and spore culture method.", &"culture_incubator", [&"organic", &"spore_bearing", &"regenerative"], "Survey Spore Sac and Fungal Tissue to unlock Culture Conditions.", "Isolate viable biological compounds over regulated culture cycles."],
		[&"electrical_induction", "Electrical Induction", "Controlled current and harmonic frequency sweep.", &"electrical_induction_rig", [&"conductive", &"power_storage", &"resonant"], "Characterize Drone Processor to isolate induction pathways.", "Induce regulated harmonic currents across conductive substrates."],
		[&"hybrid_integration", "Hybrid Integration", "Structural interface bonding under microscopic tension.", &"hybrid_integration_bench", [&"hybrid", &"mechanical_interface", &"dense"], "Characterize Hybrid Sample to calibrate interface tooling.", "Join structural organic fibers with hybrid micro-actuators."],
	]
	for s in specs:
		var p := ExperimentProtocolData.new()
		p.id = s[0]
		p.display_name = s[1]
		p.description = s[2]
		p.required_equipment_id = s[3]
		var ctags: Array[StringName] = []
		for t in s[4]: ctags.append(t)
		p.compatible_tags = ctags
		p.unlock_hint = s[5]
		p.default_method_text = s[6]
		_save(p, "res://data/protocols/%s.tres" % String(p.id))


func _gen_experiment_rules() -> void:
	# Preserve ALL 4 v0.2 canonical recipes + add the 3 new v0.3 rules
	var rules := [
		[
			&"recipe_bioelectric_interface", "Bioelectric Interface Study",
			"Pairs fungal tissue with a conductive drone processor under Standard Assay.",
			{"fungal_tissue": 1, "drone_processor": 1},
			&"standard_assay", &"standard_mixing_station", false, [],
			&"mutation", &"conductive_graft", "Mutation unlocked: Conductive Graft",
			"The fungal tissue's response pattern remains stable when paired with the drone processor's electrical substrate. Conductive Graft unlocked.",
			120
		],
		[
			&"recipe_resonance_implement", "Resonance Implement Blueprint",
			"Stabilizes a hybrid interface using a drone processor under Standard Assay.",
			{"drone_processor": 1, "hybrid_sample": 1},
			&"standard_assay", &"standard_mixing_station", false, [],
			&"blueprint", &"resonance_implement", "Blueprint unlocked: Resonance Implement",
			"The hybrid interface can stabilize a compact resonance channel. Resonance Implement blueprint unlocked.",
			120
		],
		[
			&"recipe_reinforced_armature", "Reinforced Armature Blueprint",
			"Synchronizes dual drone servo-processors into an arm strength augment.",
			{"drone_processor": 2},
			&"standard_assay", &"standard_mixing_station", false, [],
			&"blueprint", &"reinforced_armature", "Blueprint unlocked: Reinforced Armature",
			"Synchronized drone actuators yield a high-torque Arm module blueprint: Reinforced Armature (+2 Melee DMG).",
			120
		],
		[
			&"recipe_biofilter_torso", "Biofilter Torso Synthesis",
			"Cultivates dual fungal tissues into a spore-filtering chest module.",
			{"fungal_tissue": 2},
			&"standard_assay", &"standard_mixing_station", false, [],
			&"module", &"biofilter_torso", "Module synthesized: Biofilter Torso",
			"Cross-cultured mycelium forms an active spore-neutralizing filter. Biofilter Torso (-1 Spored duration) synthesized.",
			120
		],
		[
			&"recipe_spore_filtration", "Spore Filtration Study",
			"Separates active spore-neutralizing compounds via Culture Incubation.",
			{"spore_sac": 1, "fungal_tissue": 1},
			&"culture_incubation", &"culture_incubator", false, [],
			&"blueprint", &"blueprint_spore_suppressant", "Blueprint unlocked: Spore Suppressant",
			"The spore sac's active compounds can be separated from the carrier tissue. A temporary filtration compound is possible.",
			130
		],
		[
			&"recipe_dense_matrix_integration", "Dense Matrix Integration",
			"Bonds dense fibrous tissue to a hybrid interface via Hybrid Integration.",
			{"dense_tissue": 1, "hybrid_sample": 1},
			&"hybrid_integration", &"hybrid_integration_bench", false, [],
			&"blueprint", &"blueprint_dense_dermis", "Blueprint unlocked: Dense Dermis",
			"The dense tissue maintains structural integrity when joined to the hybrid interface. A reinforced dermal module can be manufactured.",
			130
		],
		[
			&"recipe_core_resonance", "Core Resonance Study",
			"Isolates repeatable anomalous resonance from a characterized Core Specimen via Electrical Induction.",
			{"core_specimen": 1, "drone_processor": 1},
			&"electrical_induction", &"electrical_induction_rig", true, [&"core_specimen"],
			&"blueprint", &"blueprint_core_resonator", "Blueprint unlocked: Core Resonator",
			"The core specimen carries a repeatable resonance. The processor can isolate and focus it into a compact resonator.",
			140
		],
	]
	for r in rules:
		var er := ExperimentRuleData.new()
		er.id = r[0]
		er.display_name = r[1]
		er.description = r[2]
		er.inputs = r[3]
		er.required_protocol_id = r[4]
		er.required_equipment_id = r[5]
		er.prerequisite_tablet = bool(r[6])
		var pch: Array[StringName] = []
		for cid in r[7]: pch.append(cid)
		er.prerequisite_characterized_ids = pch
		er.result_type = r[8]
		er.result_unlock_id = r[9]
		er.unlock_notification = String(r[10])
		er.discovery_message = String(r[11])
		er.priority = int(r[12])
		er.consume_inputs_on_success = true
		_save(er, "res://data/experiment_rules/%s.tres" % String(er.id))


func _gen_observations() -> void:
	var obs := [
		[&"obs_resonant_standard", &"standard_assay", &"", &"", &"resonant", [], "The sample produces a recurring signal that the standard apparatus cannot isolate.", 40],
		[&"obs_spore_wrong_protocol", &"", &"culture_incubation", &"", &"spore_bearing", [], "The specimen releases dormant particles, but the current conditions do not sustain growth.", 30],
		[&"obs_both_conductive", &"", &"electrical_induction", &"conductive", &"", [], "A faint response is detected across both samples. An electrical method may reveal more.", 20],
		[&"obs_organic_mechanical", &"", &"hybrid_integration", &"", &"", [&"organic", &"mechanical"], "The samples do not combine cleanly, but the interface between them remains stable.", 10],
	]
	for o in obs:
		var ob := ResearchObservationData.new()
		ob.id = o[0]
		ob.required_protocol_id = o[1]
		ob.excluded_protocol_id = o[2]
		ob.require_both_have_tag = o[3]
		ob.require_any_has_tag = o[4]
		var rpair: Array[StringName] = []
		for pt in o[5]: rpair.append(pt)
		ob.require_pair_tags = rpair
		ob.observation_text = String(o[6])
		ob.priority = int(o[7])
		_save(ob, "res://data/observations/%s.tres" % String(ob.id))


func _gen_crafting_recipes() -> void:
	var cr_specs := [
		[
			&"craft_resonance_implement", "Resonance Implement",
			"Melee weapon: 6 kinetic damage.",
			&"weapon", &"resonance_implement", 1,
			{"mechanical_salvage": 2}, 10, &"resonance_implement", &"standard_mixing_station", 1,
			"Mechanical Salvage drops from Drones, Sentries, and crates."
		],
		[
			&"craft_reinforced_armature", "Reinforced Armature",
			"Arm module: +2 bump-melee damage.",
			&"module", &"reinforced_armature", 1,
			{"mechanical_salvage": 2}, 12, &"reinforced_armature", &"standard_mixing_station", 1,
			"Mechanical Salvage drops from Drones, Sentries, and crates."
		],
		[
			&"craft_spore_suppressant", "Spore Suppressant",
			"Field consumable: removes Spored and grants Spore Resistant (3 turns).",
			&"consumable", &"spore_suppressant", 1,
			{"mechanical_salvage": 1}, 6, &"blueprint_spore_suppressant", &"culture_incubator", 3,
			"Requires Spore Filtration Study blueprint & 1 Mechanical Salvage."
		],
		[
			&"craft_dense_dermis", "Dense Dermis",
			"Torso module: -1 physical melee damage taken (min 1). Drawback: +1 electrical damage taken.",
			&"module", &"dense_dermis", 1,
			{"fungal_tissue": 1, "mechanical_salvage": 2}, 20, &"blueprint_dense_dermis", &"hybrid_integration_bench", 1,
			"Requires Dense Matrix Integration blueprint, Fungal Tissue, and Mechanical Salvage."
		],
		[
			&"craft_core_resonator", "Core Resonator",
			"Head module: +1 Arcane Pulse range (max 5).",
			&"module", &"core_resonator", 1,
			{"mechanical_salvage": 3}, 25, &"blueprint_core_resonator", &"electrical_induction_rig", 1,
			"Requires Core Resonance Study blueprint and 3 Mechanical Salvage."
		],
	]
	for s in cr_specs:
		var c := CraftingRecipeData.new()
		c.id = s[0]
		c.display_name = s[1]
		c.description = s[2]
		c.output_kind = s[3]
		c.output_id = s[4]
		c.output_quantity = int(s[5])
		c.inputs = s[6]
		c.credit_cost = int(s[7])
		c.required_blueprint_id = s[8]
		c.required_equipment_id = s[9]
		c.max_owned = int(s[10])
		c.source_hint = String(s[11])
		_save(c, "res://data/crafting_recipes/%s.tres" % String(c.id))

	var ap_light := CraftingRecipeData.new()
	ap_light.id = &"ammo_press_light_rounds"
	ap_light.display_name = "Press 6 Light Rounds"
	ap_light.description = "Stamps 6 Light Rounds into HQ ammunition stock from salvage."
	ap_light.output_kind = &"ammo"
	ap_light.output_id = &"light_round"
	ap_light.output_quantity = 6
	ap_light.inputs = {"mechanical_salvage": 1}
	ap_light.credit_cost = 4
	ap_light.required_project_id = &"armory_ammunition_press"
	ap_light.required_equipment_id = &"standard_mixing_station"
	ap_light.max_owned = 0
	ap_light.source_hint = "Requires Ammunition Press HQ project."
	_save(ap_light, "res://data/crafting_recipes/ammo_press_light_rounds.tres")

	var ap_shell := CraftingRecipeData.new()
	ap_shell.id = &"ammo_press_shotgun_shells"
	ap_shell.display_name = "Press 2 Shotgun Shells"
	ap_shell.description = "Loads 2 heavy Shotgun Shells into HQ stock (requires Breach Shotgun owned)."
	ap_shell.output_kind = &"ammo"
	ap_shell.output_id = &"shotgun_shell"
	ap_shell.output_quantity = 2
	ap_shell.inputs = {"mechanical_salvage": 1}
	ap_shell.credit_cost = 5
	ap_shell.required_project_id = &"armory_ammunition_press"
	ap_shell.requires_crafted_item = &"breach_shotgun"
	ap_shell.required_equipment_id = &"standard_mixing_station"
	ap_shell.max_owned = 0
	ap_shell.source_hint = "Requires Ammunition Press HQ project & Breach Shotgun."
	_save(ap_shell, "res://data/crafting_recipes/ammo_press_shotgun_shells.tres")


func _gen_hq_projects() -> void:
	# Exact 7 v0.5 HQ Projects
	var specs := [
		[
			&"conditioning_1", "Conditioning I",
			"Permanent endurance conditioning for subterranean expeditions.",
			&"gym", [], [], 0, false, false, false, false,
			25, {}, [&"max_hp_plus_4"], [&"conditioning_1"],
			"+4 Permanent Max HP (24 -> 28)", "[Conditioning I]", 10
		],
		[
			&"conditioning_2", "Conditioning II",
			"Reinforced musculoskeletal resilience calibrated using Dense Matrix data.",
			&"gym", [&"conditioning_1"], [&"recipe_dense_matrix_integration"], 0, false, false, false, false,
			40, {"dense_tissue": 2}, [&"max_hp_plus_4"], [&"conditioning_2"],
			"+4 Permanent Max HP (28 -> 32)", "[Weights & Conditioning II]", 20
		],
		[
			&"gym_focus_close_quarters", "Close-Quarters Drills",
			"Structured melee sparring drills selectable before deploying.",
			&"gym", [], [], 1, false, false, false, false,
			25, {}, [&"unlock_focus"], [&"focus_close_quarters"],
			"Unlocks Training Focus: +1 Bump Melee DMG (next run)", "[Combat Rig]", 30
		],
		[
			&"gym_focus_field_medicine", "Field Medicine Practice",
			"Emergency triage technique improving Field Medkit application.",
			&"gym", [], [], 0, false, false, false, true,
			25, {}, [&"unlock_focus"], [&"focus_field_medicine"],
			"Unlocks Training Focus: +2 Field Medkit heal (next run)", "[Triage Station]", 40
		],
		[
			&"armory_ammunition_press", "Ammunition Press",
			"Installs a precision brass/shell press at the Armory workbench.",
			&"armory", [], [], 1, false, false, true, false,
			35, {"mechanical_salvage": 3}, [&"unlock_ammo_press"], [&"ammo_press_light_rounds", &"ammo_press_shotgun_shells"],
			"Unlocks HQ ammo fabrication from Mechanical Salvage", "[Ammo Press Online]", 50
		],
		[
			&"armory_loadout_rack", "Loadout Rack",
			"Dedicated Armory locker storing 2 custom expedition loadout presets.",
			&"armory", [], [], 0, false, true, false, false,
			20, {"mechanical_salvage": 1}, [&"unlock_presets"], [&"loadout_presets"],
			"Unlocks 2 named Expedition Loadout Presets", "[Loadout Rack]", 60
		],
		[
			&"library_arcane_annotation", "Arcane Annotation",
			"Harmonic annotation marginalia calibrating Arcane Pulse against Charged foes.",
			&"library", [], [&"recipe_core_resonance"], 0, true, false, false, false,
			30, {}, [&"unlock_attunement"], [&"harmonic_focus"],
			"Unlocks Harmonic Focus: +1 Charged synergy damage on Arcane Pulse (9 total)", "[Annotated Table]", 70
		],
	]
	for s in specs:
		var p := HeadquartersProjectData.new()
		p.id = s[0]
		p.display_name = s[1]
		p.description = s[2]
		p.facility_id = s[3]
		var pproj: Array[StringName] = []
		for pr in s[4]: pproj.append(pr)
		p.prerequisite_project_ids = pproj
		var pres: Array[StringName] = []
		for rr in s[5]: pres.append(rr)
		p.prerequisite_research_ids = pres
		p.prerequisite_min_expeditions = int(s[6])
		p.prerequisite_tablet_deciphered = bool(s[7])
		p.prerequisite_requires_shotgun_or_2_modules = bool(s[8])
		p.prerequisite_requires_mechanical_study = bool(s[9])
		p.prerequisite_requires_medkit_known = bool(s[10])
		p.credit_cost = int(s[11])
		p.material_costs = s[12]
		var reff: Array[StringName] = []
		for ef in s[13]: reff.append(ef)
		p.result_effect_ids = reff
		var uis: Array[StringName] = []
		for ui in s[14]: uis.append(ui)
		p.unlock_ids = uis
		p.result_summary = String(s[15])
		p.visual_badge = String(s[16])
		p.display_order = int(s[17])
		_save(p, "res://data/hq_projects/%s.tres" % String(p.id))


func _gen_training_focuses() -> void:
	var fspecs := [
		[&"focus_endurance", "Endurance Conditioning", "Next expedition only: +2 Maximum HP.", true, &"", 2, 0, 0],
		[&"focus_close_quarters", "Close-Quarters Drills", "Next expedition only: +1 Bump Melee Damage.", false, &"gym_focus_close_quarters", 0, 1, 0],
		[&"focus_field_medicine", "Field Medicine Practice", "Next expedition only: Field Medkits heal +2 HP (8 -> 10).", false, &"gym_focus_field_medicine", 0, 0, 2],
	]
	for fs in fspecs:
		var tf := TrainingFocusData.new()
		tf.id = fs[0]
		tf.display_name = fs[1]
		tf.description = fs[2]
		tf.starting_unlocked = bool(fs[3])
		tf.unlocked_by_project_id = fs[4]
		tf.max_hp_bonus = int(fs[5])
		tf.melee_damage_bonus = int(fs[6])
		tf.medkit_heal_bonus = int(fs[7])
		_save(tf, "res://data/training_focuses/%s.tres" % String(tf.id))


func _gen_materials() -> void:
	var specs := [
		[&"metal", "Metal", [&"mechanical", &"conductive", &"heat_conductive"], 1.0, 0.0, 0.0, 0.8, 2, 2, true, false, false],
		[&"glass", "Glass", [&"transparent", &"brittle", &"non_conductive"], 0.0, 0.0, 0.0, 0.1, 0, 0, false, true, true],
		[&"concrete", "Concrete", [&"rigid", &"non_flammable"], 0.0, 0.0, 0.0, 0.2, 3, 3, true, false, false],
		[&"stone", "Stone", [&"rigid", &"non_flammable"], 0.0, 0.0, 0.0, 0.2, 3, 3, true, false, false],
		[&"wood", "Wood / Paper", [&"plant_derived", &"flammable", &"absorbent"], 0.0, 0.8, 0.4, 0.2, 0, 1, false, false, false],
		[&"tissue", "Living Tissue", [&"organic", &"flammable", &"absorbent"], 0.1, 0.5, 0.7, 0.2, 0, 1, false, false, false],
		[&"fungal", "Fungal Growth", [&"organic", &"flammable", &"spore_compatible", &"absorbent"], 0.2, 0.6, 0.9, 0.2, 0, 0, false, false, false],
		[&"rubber", "Rubber / Insulator", [&"insulating", &"heat_sensitive"], 0.0, 0.3, 0.0, 0.1, 0, 1, false, false, false],
		[&"ceramic", "Ceramic", [&"rigid", &"insulating", &"heat_resistant"], 0.0, 0.0, 0.0, 0.1, 3, 2, true, false, false],
	]
	for s in specs:
		var m := MaterialData.new()
		m.id = s[0]
		m.display_name = s[1]
		var tags: Array[StringName] = []
		for t in s[2]: tags.append(t)
		m.tags = tags
		m.conductivity = float(s[3])
		m.flammability = float(s[4])
		m.absorbency = float(s[5])
		m.heat_retention = float(s[6])
		m.thermal_resistance = int(s[7])
		m.impact_resistance = int(s[8])
		m.supports_ice = bool(s[9])
		m.blocks_liquid = bool(s[10])
		m.blocks_gas = bool(s[11])
		_save(m, "res://data/materials/%s.tres" % String(m.id))


func _gen_liquids() -> void:
	var w := LiquidData.new()
	w.id = &"water"
	w.display_name = "Standing Water"
	w.description = "Conductive liquid pool. Applies Wet, extinguishes fire, conducts electrical pulses, and freezes at cold temperatures."
	w.tags = [&"liquid", &"conductive", &"wetting"]
	w.conductivity = 0.8
	w.wets_actors = true
	w.extinguishes_fire_depth = 1
	w.thermal_target = 0
	w.thermal_radius = 0
	w.can_freeze = true
	w.max_depth = 3
	w.flow_mode = &"bounded_spread"
	w.max_spread_radius = 2
	w.max_cells = 12
	w.color_tint = Color(0.20, 0.56, 0.92, 0.45)
	_save(w, "res://data/liquids/water.tres")

	var c := LiquidData.new()
	c.id = &"coolant"
	c.display_name = "Industrial Coolant"
	c.description = "Non-conductive cryogenic liquid. Lowers local temperature to -2, suppresses fire, and freezes adjacent water into ice."
	c.tags = [&"liquid", &"cold_source", &"non_flammable"]
	c.conductivity = 0.0
	c.wets_actors = false
	c.extinguishes_fire_depth = 2
	c.thermal_target = -2
	c.thermal_radius = 1
	c.can_freeze = false
	c.max_depth = 3
	c.flow_mode = &"bounded_spread"
	c.max_spread_radius = 2
	c.max_cells = 10
	c.color_tint = Color(0.32, 0.88, 0.96, 0.48)
	_save(c, "res://data/liquids/coolant.tres")


func _gen_gases() -> void:
	var sp := GasData.new()
	sp.id = &"spore_cloud"
	sp.display_name = "Spore Cloud"
	sp.description = "Airborne fungal aerosol. Applies Spored to susceptible actors at density 2+."
	sp.tags = [&"gas", &"organic", &"status_bearing"]
	sp.affected_actor_tags = [&"spore_susceptible"]
	sp.max_density = 3
	sp.spread_radius = 3
	sp.max_active_cells = 16
	sp.dissipation_turns = 2
	sp.blocks_sight_at_density = 99
	sp.blocks_projectiles = false
	sp.applies_status_id = &"spored"
	sp.status_density_threshold = 2
	sp.status_duration = 2
	sp.flammable = false
	sp.priority = 20
	sp.color_tint = Color(0.68, 0.42, 0.24, 0.50)
	_save(sp, "res://data/gases/spore_cloud.tres")

	var sm := GasData.new()
	sm.id = &"smoke"
	sm.display_name = "Smoke"
	sm.description = "Dense obscuring aerosol. Blocks line of sight at density 2+; does not block projectiles."
	sm.tags = [&"gas", &"sight_obscuring"]
	sm.affected_actor_tags = []
	sm.max_density = 3
	sm.spread_radius = 2
	sm.max_active_cells = 12
	sm.dissipation_turns = 2
	sm.blocks_sight_at_density = 2
	sm.blocks_projectiles = false
	sm.flammable = false
	sm.priority = 30
	sm.color_tint = Color(0.55, 0.58, 0.62, 0.58)
	_save(sm, "res://data/gases/smoke.tres")

	var vp := GasData.new()
	vp.id = &"volatile_vapour"
	vp.display_name = "Volatile Vapour"
	vp.description = "Pressurized flammable vapour. Harmless until ignited, then triggers one bounded thermal flash across its source group."
	vp.tags = [&"gas", &"flammable", &"flammable_gas"]
	vp.affected_actor_tags = []
	vp.max_density = 3
	vp.spread_radius = 2
	vp.max_active_cells = 9
	vp.dissipation_turns = 4
	vp.blocks_sight_at_density = 99
	vp.blocks_projectiles = false
	vp.flammable = true
	vp.ignition_damage = 5
	vp.priority = 25
	vp.color_tint = Color(0.86, 0.72, 0.28, 0.48)
	_save(vp, "res://data/gases/volatile_vapour.tres")


func _gen_fires() -> void:
	var f := FireData.new()
	f.id = &"standard_fire"
	f.display_name = "Fire"
	f.base_damage_by_intensity = [0, 2, 3, 4]
	f.default_lifetime = 3
	f.ignition_threshold = 0.5
	f.max_new_cells_per_turn = 2
	f.emits_gas_id = &"smoke"
	f.emits_gas_density = 1
	_save(f, "res://data/fires/standard_fire.tres")


func _gen_reactions() -> void:
	# [id, name, priority, cond_type, liq, min_d, gas, min_g, req_fire, req_surf, min_t, max_t, out_type, out_val, out_id, log_msg]
	var specs := [
		[&"reaction_water_extinguishes_fire", "Water Extinguishes Fire", 100, &"water_fire", &"water", 1, &"", 0, true, &"", -99, 99, &"extinguish_fire", 0, &"", "The water extinguishes the fire."],
		[&"reaction_coolant_extinguishes_fire", "Coolant Suppresses Fire", 95, &"coolant_fire", &"coolant", 1, &"", 0, true, &"", -99, 99, &"coolant_fire", 1, &"", "The coolant suppresses the flames."],
		[&"reaction_coolant_freezes_water", "Coolant Freezes Water", 85, &"freeze_water", &"water", 1, &"", 0, false, &"", -99, -1, &"freeze_water", 3, &"ice", "The coolant freezes the water."],
		[&"reaction_ice_thaws", "Heat Thaws Ice", 80, &"thaw_ice", &"", 0, &"", 0, false, &"ice", 2, 99, &"thaw_ice", 1, &"water", "The heat thaws the ice into water."],
		[&"reaction_heat_evaporates_water", "Heat Evaporates Water", 75, &"heat_water", &"water", 1, &"", 0, false, &"", 2, 99, &"evaporate_water", 1, &"smoke", "The heat evaporates shallow standing water."],
		[&"reaction_fire_ignites_volatile_vapour", "Ignition Ignites Vapour", 70, &"flash_vapour", &"", 0, &"volatile_vapour", 1, false, &"", -99, 99, &"flash_vapour", 5, &"", "The volatile vapour ignites in a brief thermal flash!"],
		[&"reaction_hot_surface_ignites_paper", "Hot Surface Ignites Flammables", 60, &"hot_ignite", &"", 0, &"", 0, false, &"", 2, 99, &"ignite", 1, &"standard_fire", "Intense heat ignites flammable material!"],
		[&"reaction_fire_burns_flammable", "Fire Spreads to Flammables", 55, &"spread_fire", &"", 0, &"", 0, true, &"", -99, 99, &"spread_fire", 1, &"standard_fire", "The flame catches on adjacent flammable material."],
		[&"reaction_electricity_conducts_water", "Conductive Network Pulse", 50, &"conduct_electric", &"", 0, &"", 0, false, &"", -99, 99, &"conduct_electric", 3, &"", "Electrical current surges across conductive surfaces."],
		[&"reaction_spores_affect_susceptible", "Spores Affect Susceptible", 40, &"spore_apply", &"", 0, &"spore_cloud", 2, false, &"", -99, 99, &"apply_status", 2, &"spored", "The spore cloud afflicts susceptible actors."],
		[&"reaction_smoke_obscures_sight", "Smoke Obscures Sight", 30, &"smoke_los", &"", 0, &"smoke", 2, false, &"", -99, 99, &"obscure_sight", 1, &"", ""],
	]
	for s in specs:
		var r := ReactionRuleData.new()
		r.id = s[0]
		r.display_name = s[1]
		r.priority = int(s[2])
		r.condition_type = s[3]
		r.required_liquid = s[4]
		r.min_liquid_depth = int(s[5])
		r.required_gas = s[6]
		r.min_gas_density = int(s[7])
		r.required_fire = bool(s[8])
		r.required_surface = s[9]
		r.min_temp = int(s[10])
		r.max_temp = int(s[11])
		r.outcome_type = s[12]
		r.outcome_value = int(s[13])
		r.outcome_id = s[14]
		r.log_message = String(s[15])
		_save(r, "res://data/reactions/%s.tres" % String(r.id))


func _gen_actors() -> void:
	_make_actor(&"player", "Field Scientist", "Investigator equipped with close-range tools, firearms, and experimental augments.", "player", 24, 4, 0, 0, 8, [&"organic"], [&"biological", &"spore_susceptible", &"cold_sensitive", &"flammable", &"absorbent"], &"player", [], 0, &"player")
	_make_actor(&"spore_crawler", "Spore Crawler", "Aggressive chitinous scavenger overgrown with Annex mycelium.", "spore_crawler", 6, 3, 0, 0, 7, [&"organic"], [&"organic", &"biological", &"flammable"], &"melee_chaser", [{"item_id": "fungal_tissue", "qty": 1, "chance": 1.0}], 1, &"melee")
	_make_actor(&"spore_stalker", "Spore Stalker", "Fast flanking runner that routes around cover to strike from the side.", "spore_stalker", 5, 2, 0, 0, 8, [&"organic"], [&"organic", &"biological", &"flammable", &"cold_sensitive"], &"flanker", [{"item_id": "fungal_tissue", "qty": 1, "chance": 0.65}], 1, &"flanker")
	_make_actor(&"spore_lobber", "Spore Lobber", "Bloated fungal mortar. Telegraphs a target tile before lobbing corrosive spores.", "spore_lobber", 7, 2, 2, 5, 8, [&"organic"], [&"organic", &"biological", &"flammable"], &"lobber", [{"item_id": "spore_sac", "qty": 1, "chance": 1.0}, {"item_id": "fungal_tissue", "qty": 1, "chance": 0.5}], 2, &"area_denial")
	_make_actor(&"security_drone", "Security Drone", "Automated ranged patrol unit. Maintains firing distance and engages visible intruders.", "security_drone", 8, 1, 3, 5, 8, [&"metal"], [&"mechanical", &"conductive", &"heat_sensitive"], &"ranged_kiter", [{"item_id": "drone_processor", "qty": 1, "chance": 1.0}, {"item_id": "mechanical_salvage", "qty": 1, "chance": 1.0}], 2, &"ranged")
	_make_actor(&"security_sentry", "Security Sentry", "Stationary corridor turret. Telegraphs a high-velocity line shot before firing.", "security_sentry", 10, 0, 4, 6, 9, [&"metal"], [&"mechanical", &"conductive", &"push_resistant"], &"stationary_sentry", [{"item_id": "mechanical_salvage", "qty": 1, "chance": 1.0}, {"item_id": "light_round", "qty": 4, "chance": 0.7}], 2, &"sentry")
	_make_actor(&"grafted_sentinel", "Grafted Sentinel", "Armored hybrid frame bound in fungal tendrils. Telegraphs an adjacent Spore Burst.", "grafted_sentinel", 14, 4, 0, 0, 8, [&"organic", &"metal"], [&"hybrid", &"organic", &"mechanical", &"conductive"], &"grafted_sentinel", [{"item_id": "hybrid_sample", "qty": 1, "chance": 1.0}], 3, &"hybrid")
	_make_actor(&"containment_brute", "Containment Brute", "Heavy armored hulk. Telegraphs a 3-cell straight corridor charge before lunging.", "containment_brute", 20, 5, 0, 0, 7, [&"organic", &"metal"], [&"hybrid", &"organic", &"mechanical", &"cold_sensitive", &"push_resistant"], &"heavy_charger", [{"item_id": "dense_tissue", "qty": 1, "chance": 1.0}, {"item_id": "hybrid_sample", "qty": 1, "chance": 0.75}, {"item_id": "mechanical_salvage", "qty": 1, "chance": 1.0}], 4, &"brute")
	var boss := _make_actor(&"rooted_custodian", "The Rooted Custodian", "Central Annex security core fused with deep mycelium. Stationary, conductive, telegraphed attacks.", "rooted_custodian", 36, 5, 4, 5, 14, [&"organic", &"metal"], [&"hybrid", &"mechanical", &"organic", &"conductive", &"boss", &"push_resistant"], &"rooted_custodian", [{"item_id": "core_specimen", "qty": 1, "chance": 1.0}, {"item_id": "archive_tablet", "qty": 1, "chance": 1.0}], 10, &"boss")
	boss.is_boss = true
	_save(boss, "res://data/actors/rooted_custodian.tres")


func _make_actor(id: StringName, dname: String, desc: String, sid: String, hp: int, melee: int, r_dmg: int, r_rng: int, sight: int, mats: Array, props: Array, beh: StringName, drops: Array, threat: int = 1, role: StringName = &"melee") -> ActorData:
	var a := ActorData.new()
	a.id = id
	a.display_name = dname
	a.description = desc
	a.sprite_id = sid
	a.max_hp = hp
	a.base_melee_damage = melee
	a.ranged_damage = r_dmg
	a.ranged_range = r_rng
	a.sight_range = sight
	a.threat_cost = threat
	a.combat_role = role
	var m_arr: Array[StringName] = []
	for m in mats: m_arr.append(m)
	a.material_tags = m_arr
	var p_arr: Array[StringName] = []
	for p in props: p_arr.append(p)
	a.property_tags = p_arr
	a.behaviour_id = beh
	var d_arr: Array[Dictionary] = []
	for d in drops: d_arr.append(d)
	a.drop_table = d_arr
	_save(a, "res://data/actors/%s.tres" % String(id))
	return a


func _gen_objects() -> void:
	_make_obj(&"door", "Blast Door", "Reinforced facility partition door. Blocks movement and sight while closed.", &"door", [&"metal"], [&"mechanical"], Vector2i.ONE, true, true, true, false, false, true, false, [&"inspect", &"open", &"close"], "door_closed")
	_make_obj(&"intake_terminal", "Intake Terminal", "Entry security log station.", &"terminal", [&"metal"], [&"mechanical", &"conductive"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"read"], "terminal", "LOG 01 — ENTRY VESTIBULE", "ANNEX WING SEALED. Expect mixed biological and automated threats ahead. Check ammunition before advancing; a Field Requisition terminal sits past the Research Hub.", "note_intake_log")
	_make_obj(&"supply_crate", "Supply Crate", "Polymer-lined wood supply crate.", &"container", [&"wood"], [&"sealed"], Vector2i.ONE, true, false, true, false, false, false, false, [&"inspect", &"search"], "crate_supply")
	_make_obj(&"salvage_crate", "Salvage Crate", "Heavy storage crate stamped with maintenance markings.", &"container", [&"wood"], [&"sealed"], Vector2i.ONE, true, false, true, false, false, false, false, [&"inspect", &"search"], "crate_salvage")
	_make_obj(&"empty_pushable_crate", "Storage Crate", "Light wooden storage crate. Can be pushed once emptied.", &"container", [&"wood"], [&"sealed"], Vector2i.ONE, true, false, true, false, true, false, false, [&"inspect", &"search"], "crate_pushable")
	_make_obj(&"pushable_cart", "Utility Cart", "Wheeled metal equipment cart. Conductive and always pushable.", &"prop", [&"metal"], [&"mechanical", &"conductive", &"pushable"], Vector2i.ONE, true, false, true, true, false, true, false, [&"inspect", &"push"], "crate_pushable")
	_make_obj(&"fungal_growth", "Fungal Growth", "Pulsing cluster of subterranean mycelium.", &"prop", [&"organic"], [&"biological"], Vector2i.ONE, false, false, false, false, false, false, true, [&"inspect"], "fungal_growth")
	_make_obj(&"specimen_cabinet", "Specimen Cabinet", "Refrigerated biological sample locker.", &"container", [&"metal"], [&"mechanical", &"sealed"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"search"], "cabinet_specimen")
	_make_obj(&"research_terminal", "Research Terminal", "Workstation displaying bioelectric diagnostics.", &"terminal", [&"metal"], [&"mechanical", &"conductive"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"read", &"search"], "terminal", "LOG 04 — BIOELECTRIC NOTES", "Fungal tissue pairs cleanly with drone processors. Glass tanks block movement without blocking sight or gunfire.", "note_research_log")
	_make_obj(&"glass_tank", "Glass Specimen Tank", "Reinforced 1x2 glass vat. Blocks movement, transparent to sight and gunfire. Shatters if attacked, spilling water.", &"prop", [&"glass"], [&"transparent", &"brittle", &"destructible"], Vector2i(1, 2), true, false, false, false, false, false, true, [&"inspect"], "glass_tank_2x1", "", "", "", true, 4, {"material_id": &"glass", "on_destroy_liquid_id": &"water", "blocks_liquid": true})
	_make_obj(&"archive_desk", "Archive Desk", "Field desk with locked drawers.", &"container", [&"wood", &"metal"], [&"sealed"], Vector2i.ONE, true, false, true, false, false, false, false, [&"inspect", &"search"], "archive_desk")
	_make_obj(&"generator_panel", "Generator Control Panel", "High-voltage breaker wired to the room's floor grid.", &"hazard_controller", [&"metal"], [&"mechanical", &"conductive"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"disable"], "control_panel_on", "", "", "", false, 0, {"material_id": &"metal"})
	_make_obj(&"maintenance_crate", "Maintenance Crate", "Insulated tool chest.", &"container", [&"wood"], [&"sealed"], Vector2i.ONE, true, false, true, false, false, false, false, [&"inspect", &"search"], "crate_salvage", "", "", "", false, 0, {"material_id": &"wood"})
	_make_obj(&"field_shop_terminal", "Field Requisition Terminal", "Protected supply kiosk accepting run credits for ammunition, medkits, and canisters.", &"vendor", [&"metal"], [&"mechanical", &"conductive"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"purchase"], "field_shop_terminal")
	_make_obj(&"armory_locker", "Security Armory Locker", "Reinforced firearm locker holding breach hardware.", &"container", [&"metal"], [&"mechanical", &"sealed"], Vector2i.ONE, true, true, true, false, false, true, false, [&"inspect", &"search"], "armory_locker")
	_make_obj(&"security_console", "Security Console", "Checkpoint console monitoring Vault and Containment corridors.", &"terminal", [&"metal"], [&"mechanical", &"conductive"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"read", &"search"], "terminal", "LOG 06 — CHECKPOINT DISPATCH", "North branch leads to the Specimen Vault (loops back into Containment Ward). East continues to Containment Ward and the Central Chamber.", "note_checkpoint_log")
	_make_obj(&"metal_cabinet", "Metal Storage Cabinet", "Heavy bolted steel locker. Blocks movement, sight, and gunfire; conducts electricity.", &"container", [&"metal"], [&"mechanical", &"conductive", &"sealed"], Vector2i.ONE, true, true, true, false, false, true, false, [&"inspect", &"search"], "cabinet_metal", "", "", "", false, 0, {"material_id": &"metal"})
	_make_obj(&"sealed_specimen_cabinet", "Sealed Specimen Cabinet", "Reinforced containment cabinet.", &"container", [&"metal"], [&"mechanical", &"hybrid", &"sealed"], Vector2i.ONE, true, true, true, false, false, true, false, [&"inspect", &"search"], "cabinet_specimen")
	_make_obj(&"credit_drawer", "Credit Drawer", "Wall-mounted scrip strongbox.", &"container", [&"metal"], [&"mechanical", &"sealed"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"search"], "credit_drawer")
	_make_obj(&"central_archive_console", "Central Archive Console", "Ancient stone-and-brass plinth requiring Headquarters Library translation.", &"terminal", [&"stone", &"metal"], [&"mechanical"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"read"], "archive_console", "CENTRAL ARCHIVE CONSOLE", "Surface glyphs match the Custodian's embedded Archive Tablet. Decipher at Headquarters Library.", "note_central_console")
	_make_obj(&"extraction_door", "Extraction Lift", "Emergency return lift to Headquarters. Unlocks when the Rooted Custodian falls.", &"exit", [&"metal"], [&"mechanical"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"use"], "extraction_locked")
	_make_obj(&"damaged_casing", "Damaged Fuse Casing", "Buckled conductive alloy housing. Blocks sight and movement until shattered; conducts electrical floor surges.", &"prop", [&"metal"], [&"mechanical", &"conductive", &"destructible"], Vector2i.ONE, true, true, true, false, false, true, false, [&"inspect"], "crate_salvage", "", "", "", true, 6, {"material_id": &"metal"})
	_make_obj(&"water_pipe", "Leaking Water Conduit", "Ruptured coolant-adjacent water line. Releases bounded standing water until its valve is closed.", &"device", [&"metal"], [&"mechanical", &"conductive", &"leak_source", &"emits_liquid"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"disable"], "control_panel_on", "", "", "", true, 6, {"material_id": &"metal", "emits_liquid_id": &"water", "max_radius": 2})
	_make_obj(&"coolant_pipe", "Coolant Pipe", "Cryogenic line dripping non-conductive coolant onto the floor while active.", &"device", [&"metal"], [&"mechanical", &"conductive", &"leak_source", &"emits_liquid"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"disable"], "control_panel_on", "", "", "", true, 6, {"material_id": &"metal", "emits_liquid_id": &"coolant", "max_radius": 2})
	_make_obj(&"spore_vent", "Spore Vent", "Mycelial exhaust louver emitting bounded Spore Clouds while open.", &"device", [&"metal", &"organic"], [&"mechanical", &"emits_gas"], Vector2i.ONE, true, false, false, false, false, false, false, [&"inspect", &"disable"], "fungal_growth", "", "", "", true, 6, {"material_id": &"metal", "emits_gas_id": &"spore_cloud", "max_radius": 3})
	_make_obj(&"pressure_canister", "Pressure Canister", "Volatile gas cylinder. Opening safely or breaking it releases a bounded Volatile Vapour cloud.", &"prop", [&"metal"], [&"mechanical", &"conductive", &"destructible", &"volatile"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"open"], "crate_salvage", "", "", "", true, 4, {"material_id": &"metal", "on_destroy_gas_id": &"volatile_vapour", "max_radius": 2})
	_make_obj(&"organic_growth_mat", "Organic Growth Mat", "Dense flammable mycelial carpet. Absorbs moisture, hosts spores, and burns cleanly.", &"prop", [&"fungal"], [&"organic", &"flammable", &"absorbent", &"spore_compatible", &"destructible"], Vector2i.ONE, false, false, false, false, false, false, true, [&"inspect"], "fungal_growth", "", "", "", true, 4, {"material_id": &"fungal"})
	_make_obj(&"floor_drain", "Floor Drain", "Mechanical sump drain pulling shallow liquid depth from adjacent floor tiles.", &"device", [&"metal"], [&"mechanical", &"liquid_absorbing"], Vector2i.ONE, false, false, false, false, false, true, true, [&"inspect", &"disable"], "control_panel_off", "", "", "", false, 0, {"material_id": &"metal", "absorbs_liquid": true})
	_make_obj(&"cold_storage_unit", "Cold Storage Unit", "Powered cryogenic unit holding adjacent cells at -2 Severe Cold while active.", &"device", [&"metal"], [&"mechanical", &"cold_source", &"heat_resistant"], Vector2i.ONE, true, false, true, false, false, false, false, [&"inspect", &"disable"], "cabinet_metal", "", "", "", false, 0, {"material_id": &"ceramic", "emits_thermal_level": -2, "max_radius": 2})
	_make_obj(&"relay_console", "Auxiliary Relay Console", "Disabled wing power relay awaiting reactivation.", &"device", [&"metal"], [&"mechanical", &"conductive"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"enable"], "control_panel_off", "", "", "", false, 0, {"material_id": &"metal"})
	_make_obj(&"medical_cabinet", "Infirmary Medical Cabinet", "Emergency triage locker containing sealed medical stock.", &"container", [&"metal"], [&"mechanical", &"sealed"], Vector2i.ONE, true, false, true, false, false, true, false, [&"inspect", &"search"], "cabinet_specimen", "", "", "", false, 0, {"material_id": &"metal"})
	_make_obj(&"pickup", "Dropped Item", "Item or sample on the floor.", &"pickup", [], [], Vector2i.ONE, false, false, false, false, false, false, true, [&"inspect", &"collect"], "pickup_sample")


func _make_obj(id: StringName, dname: String, desc: String, etype: StringName, mats: Array, props: Array, fp: Vector2i, bm: bool, bs: bool, bp: bool, push: bool, push_empty: bool, cond: bool, transp: bool, inters: Array, sid: String, rtitle: String = "", rtext: String = "", nid: String = "", destr: bool = false, mhp: int = 0, extra: Dictionary = {}) -> void:
	var e := WorldEntityData.new()
	e.id = id
	e.display_name = dname
	e.description = desc
	e.entity_type = etype
	var m_arr: Array[StringName] = []
	for m in mats: m_arr.append(m)
	e.material_tags = m_arr
	var p_arr: Array[StringName] = []
	for p in props: p_arr.append(p)
	e.property_tags = p_arr
	e.footprint = fp
	e.blocks_movement = bm
	e.blocks_sight = bs
	e.blocks_projectiles = bp
	e.pushable = push
	e.makes_pushable_on_empty = push_empty
	e.conductive = cond
	e.transparent = transp
	var i_arr: Array[StringName] = []
	for i in inters: i_arr.append(i)
	e.interaction_ids = i_arr
	e.sprite_id = sid
	e.readable_title = rtitle
	e.readable_text = rtext
	e.knowledge_note_id = nid
	e.destructible = destr
	e.max_hp = mhp
	if extra.has("material_id"): e.material_id = extra["material_id"]
	if extra.has("emits_liquid_id"): e.emits_liquid_id = extra["emits_liquid_id"]
	if extra.has("emits_gas_id"): e.emits_gas_id = extra["emits_gas_id"]
	if extra.has("emits_thermal_level"): e.emits_thermal_level = int(extra["emits_thermal_level"])
	if extra.has("emits_electric_power"): e.emits_electric_power = bool(extra["emits_electric_power"])
	if extra.has("absorbs_liquid"): e.absorbs_liquid = bool(extra["absorbs_liquid"])
	if extra.has("max_radius"): e.max_radius = int(extra["max_radius"])
	if extra.has("on_destroy_liquid_id"): e.on_destroy_liquid_id = extra["on_destroy_liquid_id"]
	if extra.has("on_destroy_gas_id"): e.on_destroy_gas_id = extra["on_destroy_gas_id"]
	if extra.has("blocks_liquid"): e.blocks_liquid = bool(extra["blocks_liquid"])
	_save(e, "res://data/objects/%s.tres" % String(id))


func _gen_encounters() -> void:
	var packs := [
		[&"enc_decon_1", &"decon", [&"spore_crawler", &"spore_stalker"], 1, [&"decon", &"storage"], &"front_pressure", &"melee"],
		[&"enc_decon_2", &"decon", [&"spore_crawler"], 1, [&"decon", &"storage"], &"front_pressure", &"melee"],
		[&"enc_storage_1", &"storage", [&"spore_crawler", &"spore_stalker"], 1, [&"storage", &"decon", &"abandoned_infirmary"], &"side_flank", &"melee"],
		[&"enc_storage_2", &"storage", [&"spore_crawler"], 1, [&"storage", &"decon"], &"front_pressure", &"melee"],
		[&"enc_incubation_1", &"incubation", [&"spore_crawler", &"spore_lobber"], 2, [&"incubation", &"greenhouse", &"quarantine_annex"], &"hazard_edge", &"area_denial"],
		[&"enc_incubation_2", &"incubation", [&"spore_stalker", &"spore_lobber"], 2, [&"incubation", &"greenhouse"], &"side_flank", &"area_denial"],
		[&"enc_greenhouse_1", &"greenhouse", [&"spore_lobber", &"spore_crawler"], 2, [&"greenhouse", &"incubation", &"quarantine_annex"], &"hazard_edge", &"area_denial"],
		[&"enc_greenhouse_2", &"greenhouse", [&"spore_lobber", &"spore_stalker"], 2, [&"greenhouse", &"incubation"], &"mixed_cover", &"area_denial"],
		[&"enc_maintenance_1", &"maintenance", [&"security_drone", &"spore_crawler"], 2, [&"maintenance", &"generator", &"flooded_utility"], &"cross_lane", &"ranged"],
		[&"enc_maintenance_2", &"maintenance", [&"security_drone", &"spore_stalker"], 2, [&"maintenance", &"armory", &"flooded_utility"], &"side_flank", &"ranged"],
		[&"enc_armory_1", &"armory", [&"security_drone", &"security_sentry"], 2, [&"armory", &"transit", &"checkpoint"], &"cross_lane", &"ranged"],
		[&"enc_armory_2", &"armory", [&"security_sentry", &"spore_stalker"], 2, [&"armory", &"maintenance"], &"guarded_objective", &"sentry"],
		[&"enc_research_1", &"research", [&"spore_crawler", &"security_drone"], 2, [&"research", &"observation_theatre"], &"mixed_cover", &"ranged"],
		[&"enc_research_2", &"research", [&"spore_stalker", &"security_drone"], 2, [&"research", &"observation_theatre"], &"cross_lane", &"ranged"],
		[&"enc_generator_1", &"generator", [&"security_drone", &"spore_stalker"], 2, [&"generator", &"flooded_utility"], &"hazard_edge", &"ranged"],
		[&"enc_generator_2", &"generator", [&"security_sentry", &"spore_crawler"], 2, [&"generator", &"maintenance"], &"cross_lane", &"sentry"],
		[&"enc_salvage_1", &"salvage_cache", [&"spore_stalker", &"security_drone"], 2, [&"salvage_cache", &"abandoned_infirmary"], &"guarded_objective", &"ranged"],
		[&"enc_transit_1", &"transit", [&"security_sentry", &"security_drone"], 3, [&"transit", &"armory"], &"cross_lane", &"sentry"],
		[&"enc_checkpoint_1", &"checkpoint", [&"security_drone", &"grafted_sentinel"], 3, [&"checkpoint", &"observation_theatre"], &"guarded_objective", &"hybrid"],
		[&"enc_checkpoint_2", &"checkpoint", [&"security_sentry", &"grafted_sentinel"], 3, [&"checkpoint", &"containment"], &"cross_lane", &"hybrid"],
		[&"enc_vault_1", &"vault", [&"grafted_sentinel", &"spore_lobber"], 3, [&"vault", &"quarantine_annex"], &"guarded_objective", &"hybrid"],
		[&"enc_containment_1", &"containment", [&"containment_brute", &"grafted_sentinel"], 3, [&"containment"], &"front_pressure", &"brute"],
		[&"enc_containment_2", &"containment", [&"containment_brute", &"security_drone"], 3, [&"containment", &"vault"], &"cross_lane", &"brute"],
		# 6 New v0.6 Remix Encounter Packs
		[&"pack_greenhouse_cluster", &"greenhouse", [&"spore_lobber", &"spore_crawler", &"spore_crawler"], 2, [&"greenhouse", &"incubation", &"quarantine_annex"], &"hazard_edge", &"area_denial"],
		[&"pack_stalker_flank", &"incubation", [&"spore_stalker", &"spore_stalker", &"spore_crawler"], 2, [&"incubation", &"salvage_cache", &"abandoned_infirmary"], &"side_flank", &"flanker"],
		[&"pack_drone_crossfire", &"maintenance", [&"security_drone", &"security_drone", &"spore_crawler"], 2, [&"maintenance", &"research", &"flooded_utility", &"observation_theatre"], &"cross_lane", &"ranged"],
		[&"pack_sentry_nest", &"armory", [&"security_sentry", &"security_sentry", &"spore_stalker"], 3, [&"armory", &"checkpoint", &"transit"], &"cross_lane", &"sentry"],
		[&"pack_hybrid_hunt", &"research", [&"grafted_sentinel", &"spore_lobber", &"spore_crawler"], 3, [&"research", &"vault", &"quarantine_annex", &"checkpoint"], &"mixed_cover", &"hybrid"],
		[&"pack_brute_support", &"containment", [&"containment_brute", &"spore_stalker"], 3, [&"containment", &"vault"], &"side_flank", &"brute"],
	]
	for p in packs:
		var enc := EncounterData.new()
		enc.id = p[0]
		enc.room_role = p[1]
		var eids: Array[StringName] = []
		for eid in p[2]: eids.append(eid)
		enc.enemy_ids = eids
		enc.danger_tier = p[3]
		var allowed_r: Array[StringName] = []
		for rr in p[4]: allowed_r.append(rr)
		enc.allowed_room_roles = allowed_r
		enc.formation_id = p[5]
		enc.dominant_role = p[6]
		var tsum := 0
		for eid in eids:
			match eid:
				&"spore_crawler", &"spore_stalker": tsum += 1
				&"spore_lobber", &"security_drone", &"security_sentry": tsum += 2
				&"grafted_sentinel": tsum += 3
				&"containment_brute": tsum += 4
				_: tsum += 1
		enc.threat_cost = maxi(1, tsum)
		_save(enc, "res://data/encounters/%s.tres" % String(enc.id))


func _gen_topologies() -> void:
	var topos := [
		[
			&"topology_split_branch",
			"Split Wing Reconnection",
			"Dual wing branching out from Storage Atrium into Bio (Incubation/Greenhouse) and Mech (Maintenance/Armory) routes.",
			[&"entry", &"decon", &"storage", &"research", &"generator", &"shop", &"checkpoint", &"containment", &"central"],
			[&"incubation", &"greenhouse"],
			[&"maintenance", &"armory"],
			[&"salvage_cache", &"vault", &"observation_theatre", &"flooded_utility", &"quarantine_annex", &"abandoned_infirmary", &"transit"],
			10
		],
		[
			&"topology_research_loop",
			"Research Hub Hub-and-Loop",
			"Direct access into Research Hub early, with branching Biological & Mechanical containment loops back through Storage.",
			[&"entry", &"decon", &"storage", &"research", &"generator", &"shop", &"checkpoint", &"containment", &"central"],
			[&"incubation", &"greenhouse"],
			[&"maintenance", &"armory"],
			[&"salvage_cache", &"vault", &"observation_theatre", &"flooded_utility", &"quarantine_annex", &"abandoned_infirmary"],
			20
		],
		[
			&"topology_service_spine",
			"Service Corridor Spine",
			"Direct central service spine through Maintenance Bay and Research Hub, with optional biological and armory spurs.",
			[&"entry", &"decon", &"storage", &"maintenance", &"research", &"generator", &"shop", &"checkpoint", &"containment", &"central"],
			[&"incubation", &"greenhouse"],
			[&"armory"],
			[&"vault", &"salvage_cache", &"flooded_utility", &"observation_theatre", &"quarantine_annex", &"abandoned_infirmary"],
			30
		],
	]
	for tspec in topos:
		var t := DungeonTopologyData.new()
		t.id = tspec[0]
		t.display_name = tspec[1]
		t.description = tspec[2]
		var man: Array[StringName] = []
		for r in tspec[3]: man.append(r)
		t.mandatory_roles = man
		var ba: Array[StringName] = []
		for r in tspec[4]: ba.append(r)
		t.branch_a_roles = ba
		var bb: Array[StringName] = []
		for r in tspec[5]: bb.append(r)
		t.branch_b_roles = bb
		var op: Array[StringName] = []
		for r in tspec[6]: op.append(r)
		t.optional_roles = op
		t.display_order = int(tspec[7])
		_save(t, "res://data/topologies/%s.tres" % String(t.id))


func _gen_incidents() -> void:
	var incs := [
		[
			&"incident_routine_operations", "Routine Containment State",
			"Baseline facility status with no active wing-wide environmental anomalies.",
			"Standard environmental readings.", "Follow standard exploration procedures.",
			[], &"", &"none", 0, 0, [], ""
		],
		[
			&"incident_spore_bloom", "Spore Bloom",
			"Biological overgrowth has reactivated one or more spore vents in the Annex.",
			"INCIDENT ALERT: Active Spore Vent seeding dense fungal spores!",
			"Disable the Spore Vent or wear Biofilter / Spore Suppressant.",
			[&"incubation", &"greenhouse", &"quarantine_annex"], &"spore_vent", &"spore_bloom", 1, 2, [], "Contained a Spore Bloom vent"
		],
		[
			&"incident_power_fluctuation", "Power Fluctuation",
			"The facility power network is unstable. Active conduits may energize connected materials.",
			"INCIDENT ALERT: Live electrical floor surge active in wing!",
			"Disable the Generator Panel or avoid conductive wet/metal tiles.",
			[&"generator", &"maintenance", &"flooded_utility", &"armory"], &"electric", &"power_fluctuation", 1, 2, [&"order_restore_relays"], "Stabilized unstable power conduits"
		],
		[
			&"incident_coolant_leak", "Coolant Leak",
			"A damaged coolant line has flooded part of the service wing.",
			"INCIDENT ALERT: Cryogenic coolant spill chilling nearby cells!",
			"Close the Coolant Pipe valve or watch for frozen slippery ice surfaces.",
			[&"maintenance", &"decon", &"flooded_utility"], &"coolant", &"coolant_leak", 1, 2, [], "Shut off a ruptured coolant leak"
		],
		[
			&"incident_volatile_vapour", "Volatile Vapour",
			"A failed containment process has left volatile vapour in one sealed area.",
			"INCIDENT ALERT: Flammable Volatile Vapour pocket detected!",
			"Avoid open flame or ignite safely from cover.",
			[&"containment", &"vault", &"research", &"observation_theatre"], &"volatile", &"volatile_vapour", 1, 2, [], "Navigated volatile vapour pocket safely"
		],
		[
			&"incident_security_lockdown", "Security Lockdown",
			"Automated security has reactivated parts of the Annex lockdown network.",
			"INCIDENT ALERT: Elevated sentry patrols and sealed partition doors active.",
			"Inspect consoles or bypass patrol lanes via side chambers.",
			[&"armory", &"checkpoint", &"transit"], &"security", &"security_lockdown", 1, 2, [], "Breached an active security lockdown sector"
		],
	]
	for ispec in incs:
		var inc := FacilityIncidentData.new()
		inc.id = ispec[0]
		inc.display_name = ispec[1]
		inc.briefing_description = ispec[2]
		inc.room_event_notice = ispec[3]
		inc.countermeasure_hint = ispec[4]
		var ar: Array[StringName] = []
		for r in ispec[5]: ar.append(r)
		inc.allowed_room_roles = ar
		inc.required_marker_tag = ispec[6]
		inc.effect_kind = ispec[7]
		inc.affected_room_min = int(ispec[8])
		inc.affected_room_max = int(ispec[9])
		var inco: Array[StringName] = []
		for o in ispec[10]: inco.append(o)
		inc.incompatible_order_ids = inco
		inc.highlight_key = String(ispec[11])
		_save(inc, "res://data/incidents/%s.tres" % String(inc.id))


func _gen_field_orders() -> void:
	var orders := [
		[
			&"order_biological_survey", "Biological Survey",
			"Secure 4 biological specimen units (Fungal Tissue, Spore Sac, or Dense Tissue) during this run.",
			"Biological Route / Specimen sources", "Low",
			&"collect_items", {"__bio_any__": 4}, 4, &"", &"", 20, [], 10
		],
		[
			&"order_mechanical_recovery", "Mechanical Recovery",
			"Secure 2 Drone Processors and 3 Mechanical Salvage during this expedition.",
			"Mechanical wing or Salvage caches", "Moderate",
			&"collect_pair", {"drone_processor": 2, "mechanical_salvage": 3}, 5, &"", &"", 22, [], 20
		],
		[
			&"order_restore_relays", "Restore the Relay Network",
			"Activate two disabled Auxiliary Relay Consoles in different rooms.",
			"Relay consoles across Annex wings", "Moderate",
			&"activate_devices", {}, 2, &"", &"relay_console", 24, [&"incident_power_fluctuation"], 30
		],
		[
			&"order_containment_stabilization", "Containment Stabilization",
			"Deactivate two active Spore Vent sources across biological wings.",
			"Biological rooms with Spore Vents", "Moderate",
			&"disable_sources", {}, 2, &"", &"spore_vent", 22, [], 40
		],
		[
			&"order_specimen_vault_retrieval", "Specimen Vault Retrieval",
			"Enter the optional Specimen Vault and search the Sealed Specimen Cabinet.",
			"Optional Specimen Vault chamber", "High",
			&"search_room_container", {}, 1, &"vault", &"sealed_specimen_cabinet", 28, [], 50
		],
		[
			&"order_security_data_recovery", "Security Data Recovery",
			"Search two distinct security or research terminals to recover log entries.",
			"Research Hub / Security Checkpoint terminals", "Low",
			&"search_terminals", {}, 2, &"", &"security_console", 24, [], 60
		],
	]
	for ospec in orders:
		var fo := FieldOrderData.new()
		fo.id = ospec[0]
		fo.display_name = ospec[1]
		fo.objective_summary = ospec[2]
		fo.route_requirement_text = ospec[3]
		fo.risk_label = ospec[4]
		fo.objective_type = ospec[5]
		fo.target_items = ospec[6]
		fo.target_count = int(ospec[7])
		fo.target_room_role = ospec[8]
		fo.required_device_id = ospec[9]
		fo.reward_credits = int(ospec[10])
		var inco: Array[StringName] = []
		for i in ospec[11]: inco.append(i)
		fo.incompatible_incident_ids = inco
		fo.display_order = int(ospec[12])
		_save(fo, "res://data/field_orders/%s.tres" % String(fo.id))


func _gen_loot_tables() -> void:
	var tables := [
		[&"loot_salvage_cache", &"salvage_cache", [{"item_id": "mechanical_salvage", "qty": 2}, {"item_id": "credits", "qty": 8}], [{"item_id": "light_round", "qty_min": 4, "qty_max": 6, "weight": 3}, {"item_id": "shotgun_shell", "qty_min": 2, "qty_max": 3, "weight": 2}, {"item_id": "credits", "qty_min": 5, "qty_max": 10, "weight": 2}], 1],
		[&"loot_specimen_vault", &"vault", [{"item_id": "hybrid_sample", "qty": 1}], [{"item_id": "dense_tissue", "qty_min": 1, "qty_max": 1, "weight": 2}, {"item_id": "spore_sac", "qty_min": 1, "qty_max": 1, "weight": 2}, {"item_id": "drone_processor", "qty_min": 1, "qty_max": 2, "weight": 2}], 1],
		[&"loot_observation_theatre", &"observation_theatre", [{"item_id": "credits", "qty": 8}], [{"item_id": "fungal_tissue", "qty_min": 1, "qty_max": 2, "weight": 3}, {"item_id": "drone_processor", "qty_min": 1, "qty_max": 1, "weight": 2}], 1],
		[&"loot_flooded_utility", &"flooded_utility", [{"item_id": "mechanical_salvage", "qty": 1}], [{"item_id": "drone_processor", "qty_min": 1, "qty_max": 1, "weight": 2}, {"item_id": "light_round", "qty_min": 4, "qty_max": 6, "weight": 3}, {"item_id": "credits", "qty_min": 6, "qty_max": 9, "weight": 2}], 1],
		[&"loot_quarantine_annex", &"quarantine_annex", [{"item_id": "spore_sac", "qty": 1}], [{"item_id": "spore_suppressant", "qty_min": 1, "qty_max": 1, "weight": 3}, {"item_id": "fungal_tissue", "qty_min": 1, "qty_max": 2, "weight": 2}], 1],
		[&"loot_abandoned_infirmary", &"abandoned_infirmary", [{"item_id": "field_medkit", "qty": 1}], [{"item_id": "spore_suppressant", "qty_min": 1, "qty_max": 1, "weight": 2}, {"item_id": "credits", "qty_min": 4, "qty_max": 8, "weight": 2}], 1],
	]
	for lspec in tables:
		var lt := LootTableData.new()
		lt.id = lspec[0]
		lt.room_role = lspec[1]
		var ge: Array[Dictionary] = []
		for e in lspec[2]: ge.append(e)
		lt.guaranteed_entries = ge
		var we: Array[Dictionary] = []
		for w in lspec[3]: we.append(w)
		lt.weighted_entries = we
		lt.bonus_roll_count = int(lspec[4])
		_save(lt, "res://data/loot_tables/%s.tres" % String(lt.id))


func _gen_rooms() -> void:
	# 1. Entry Vestibule Variant A (vestibule, 12x10)
	_save_room(&"annex_entry", &"entry", &"a", &"vestibule", "Entry Vestibule", Vector2i(12, 10), Vector2i(2, 21), &"slate", &"lab_gray", true, [], [], [],
		[{"local_pos": Vector2i(11, 5), "dir": Vector2i(1, 0), "target_room": &"annex_decon", "has_door": true}],
		[], [], [],
		[{"def_id": &"intake_terminal", "local_pos": Vector2i(4, 3)}, {"def_id": &"supply_crate", "local_pos": Vector2i(8, 6), "loot": [{"item_id": "credits", "qty": 4}, {"item_id": "light_round", "qty": 4}]}],
		[]
	)

	# 1b. Entry Vestibule Variant B (vestibule, 12x10)
	_save_room(&"annex_entry_b", &"entry", &"b", &"vestibule", "Entry Vestibule", Vector2i(12, 10), Vector2i(2, 21), &"slate", &"lab_gray", true, [],
		[Vector2i(5, 2), Vector2i(5, 7)], [],
		[{"local_pos": Vector2i(11, 5), "dir": Vector2i(1, 0), "target_room": &"annex_decon", "has_door": true}],
		[], [], [],
		[{"def_id": &"intake_terminal", "local_pos": Vector2i(3, 7)}, {"def_id": &"supply_crate", "local_pos": Vector2i(8, 2), "loot": [{"item_id": "credits", "qty": 4}, {"item_id": "light_round", "qty": 4}]}],
		[]
	)

	# 2. Decon Passage Variant A (corridor, 14x6)
	_save_room(&"annex_decon", &"decon", &"a", &"corridor", "Decon Passage", Vector2i(14, 6), Vector2i(16, 23), &"slate", &"lab_cyan", false, [],
		[Vector2i(4, 1), Vector2i(9, 4)], [],
		[{"local_pos": Vector2i(0, 3), "dir": Vector2i(-1, 0), "target_room": &"annex_entry", "has_door": false}, {"local_pos": Vector2i(13, 3), "dir": Vector2i(1, 0), "target_room": &"annex_storage", "has_door": true}],
		[Vector2i(7, 2), Vector2i(10, 3)], [&"enc_decon_1", &"enc_decon_2"], [],
		[{"def_id": &"water_pipe", "local_pos": Vector2i(3, 2)}, {"def_id": &"floor_drain", "local_pos": Vector2i(7, 4)}, {"def_id": &"supply_crate", "local_pos": Vector2i(5, 4), "loot": [{"item_id": "light_round", "qty": 4}]}],
		[]
	)

	# 2b. Decon Passage Variant B (corridor, 14x6)
	_save_room(&"annex_decon_b", &"decon", &"b", &"corridor", "Decon Passage", Vector2i(14, 6), Vector2i(16, 23), &"slate", &"lab_cyan", false, [],
		[Vector2i(6, 2), Vector2i(11, 1)], [],
		[{"local_pos": Vector2i(0, 3), "dir": Vector2i(-1, 0), "target_room": &"annex_entry", "has_door": false}, {"local_pos": Vector2i(13, 3), "dir": Vector2i(1, 0), "target_room": &"annex_storage", "has_door": true}],
		[Vector2i(8, 4), Vector2i(11, 3)], [&"enc_decon_2", &"enc_decon_1"], [],
		[{"def_id": &"coolant_pipe", "local_pos": Vector2i(4, 4)}, {"def_id": &"floor_drain", "local_pos": Vector2i(9, 2)}, {"def_id": &"supply_crate", "local_pos": Vector2i(3, 1), "loot": [{"item_id": "light_round", "qty": 4}]}],
		[]
	)

	# 3a. Storage Atrium Variant A (atrium, 16x12)
	_save_room(&"annex_storage_a", &"storage", &"a", &"atrium", "Storage Atrium", Vector2i(16, 12), Vector2i(32, 20), &"industrial", &"rust", false, [],
		[Vector2i(5, 4), Vector2i(10, 4), Vector2i(5, 7), Vector2i(10, 7)], [],
		[
			{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_decon", "has_door": false},
			{"local_pos": Vector2i(8, 0), "dir": Vector2i(0, -1), "target_room": &"annex_incubation", "has_door": true},
			{"local_pos": Vector2i(8, 11), "dir": Vector2i(0, 1), "target_room": &"annex_maintenance", "has_door": true},
		],
		[Vector2i(11, 3), Vector2i(12, 8), Vector2i(7, 3)], [&"enc_storage_1", &"enc_storage_2"], [],
		[{"def_id": &"salvage_crate", "local_pos": Vector2i(3, 2), "loot": [{"item_id": "credits", "qty": 6}, {"item_id": "mechanical_salvage", "qty": 1}]}, {"def_id": &"empty_pushable_crate", "local_pos": Vector2i(7, 6), "loot": []}],
		[]
	)

	# 3b. Storage Atrium Variant B (atrium, 16x12)
	_save_room(&"annex_storage_b", &"storage", &"b", &"atrium", "Storage Atrium", Vector2i(16, 12), Vector2i(32, 20), &"industrial", &"rust", false, [],
		[Vector2i(7, 4), Vector2i(8, 4), Vector2i(7, 7), Vector2i(8, 7)], [],
		[
			{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_decon", "has_door": false},
			{"local_pos": Vector2i(8, 0), "dir": Vector2i(0, -1), "target_room": &"annex_incubation", "has_door": true},
			{"local_pos": Vector2i(8, 11), "dir": Vector2i(0, 1), "target_room": &"annex_maintenance", "has_door": true},
		],
		[Vector2i(12, 4), Vector2i(11, 8), Vector2i(4, 3)], [&"enc_storage_2", &"enc_storage_1"], [],
		[{"def_id": &"salvage_crate", "local_pos": Vector2i(12, 2), "loot": [{"item_id": "credits", "qty": 6}, {"item_id": "mechanical_salvage", "qty": 1}]}, {"def_id": &"empty_pushable_crate", "local_pos": Vector2i(4, 8), "loot": []}],
		[]
	)

	# 4a. Branch A1: Incubation Gallery Variant A (l_shape, 16x12)
	_save_room(&"annex_incubation_a", &"incubation", &"a", &"l_shape", "Incubation Gallery", Vector2i(16, 12), Vector2i(36, 6), &"moss", &"moss_green", false,
		[Rect2i(9, 7, 7, 5)], [], [],
		[{"local_pos": Vector2i(4, 11), "dir": Vector2i(0, 1), "target_room": &"annex_storage", "has_door": false}, {"local_pos": Vector2i(15, 5), "dir": Vector2i(1, 0), "target_room": &"annex_greenhouse", "has_door": true}],
		[Vector2i(6, 4), Vector2i(11, 3), Vector2i(5, 8)], [&"enc_incubation_1"], [],
		[{"def_id": &"spore_vent", "local_pos": Vector2i(2, 6)}, {"def_id": &"organic_growth_mat", "local_pos": Vector2i(4, 3)}, {"def_id": &"fungal_growth", "local_pos": Vector2i(3, 2)}, {"def_id": &"specimen_cabinet", "local_pos": Vector2i(12, 2), "loot": [{"item_id": "fungal_tissue", "qty": 1}, {"item_id": "field_medkit", "qty": 1}]}],
		[]
	)

	# 4b. Branch A1: Incubation Gallery Variant B (l_shape, 16x12)
	_save_room(&"annex_incubation_b", &"incubation", &"b", &"l_shape", "Incubation Gallery", Vector2i(16, 12), Vector2i(36, 6), &"moss", &"moss_green", false,
		[Rect2i(0, 0, 7, 5)], [], [],
		[{"local_pos": Vector2i(4, 11), "dir": Vector2i(0, 1), "target_room": &"annex_storage", "has_door": false}, {"local_pos": Vector2i(15, 5), "dir": Vector2i(1, 0), "target_room": &"annex_greenhouse", "has_door": true}],
		[Vector2i(9, 4), Vector2i(12, 6), Vector2i(6, 8)], [&"enc_incubation_1"], [],
		[{"def_id": &"spore_vent", "local_pos": Vector2i(12, 3)}, {"def_id": &"organic_growth_mat", "local_pos": Vector2i(8, 6)}, {"def_id": &"fungal_growth", "local_pos": Vector2i(10, 2)}, {"def_id": &"specimen_cabinet", "local_pos": Vector2i(3, 7), "loot": [{"item_id": "fungal_tissue", "qty": 1}, {"item_id": "field_medkit", "qty": 1}]}],
		[]
	)

	# 5a. Branch A2: Fungal Greenhouse Variant A (atrium, 16x12)
	_save_room(&"annex_greenhouse_a", &"greenhouse", &"a", &"atrium", "Fungal Greenhouse", Vector2i(16, 12), Vector2i(55, 6), &"moss", &"moss_green", false,
		[], [Vector2i(4, 4), Vector2i(11, 4), Vector2i(7, 8)], [],
		[{"local_pos": Vector2i(0, 5), "dir": Vector2i(-1, 0), "target_room": &"annex_incubation", "has_door": false}, {"local_pos": Vector2i(10, 11), "dir": Vector2i(0, 1), "target_room": &"annex_research", "has_door": true}],
		[Vector2i(10, 4), Vector2i(5, 8), Vector2i(12, 8)], [&"enc_greenhouse_1", &"enc_greenhouse_2"], [],
		[{"def_id": &"spore_vent", "local_pos": Vector2i(3, 3)}, {"def_id": &"organic_growth_mat", "local_pos": Vector2i(6, 4)}, {"def_id": &"water_pipe", "local_pos": Vector2i(12, 7)}, {"def_id": &"fungal_growth", "local_pos": Vector2i(7, 3)}, {"def_id": &"specimen_cabinet", "local_pos": Vector2i(13, 2), "loot": [{"item_id": "fungal_tissue", "qty": 1}, {"item_id": "credits", "qty": 6}]}],
		[Vector2i(6, 6), Vector2i(7, 6), Vector2i(8, 6)]
	)

	# 5b. Branch A2: Fungal Greenhouse Variant B (atrium, 16x12)
	_save_room(&"annex_greenhouse_b", &"greenhouse", &"b", &"atrium", "Fungal Greenhouse", Vector2i(16, 12), Vector2i(55, 6), &"moss", &"moss_green", false,
		[], [Vector2i(5, 3), Vector2i(10, 8), Vector2i(12, 4)], [],
		[{"local_pos": Vector2i(0, 5), "dir": Vector2i(-1, 0), "target_room": &"annex_incubation", "has_door": false}, {"local_pos": Vector2i(10, 11), "dir": Vector2i(0, 1), "target_room": &"annex_research", "has_door": true}],
		[Vector2i(9, 3), Vector2i(4, 8), Vector2i(12, 7)], [&"enc_greenhouse_2", &"enc_greenhouse_1"], [],
		[{"def_id": &"spore_vent", "local_pos": Vector2i(3, 5)}, {"def_id": &"organic_growth_mat", "local_pos": Vector2i(6, 4)}, {"def_id": &"water_pipe", "local_pos": Vector2i(11, 6)}, {"def_id": &"fungal_growth", "local_pos": Vector2i(4, 3)}, {"def_id": &"specimen_cabinet", "local_pos": Vector2i(13, 9), "loot": [{"item_id": "fungal_tissue", "qty": 1}, {"item_id": "credits", "qty": 6}]}],
		[Vector2i(7, 5), Vector2i(8, 5), Vector2i(8, 6)]
	)

	# 6a. Branch B1: Maintenance Bay Variant A (multi_chamber, 16x12)
	_save_room(&"annex_maintenance_a", &"maintenance", &"a", &"multi_chamber", "Maintenance Bay", Vector2i(16, 12), Vector2i(36, 34), &"industrial", &"ochre", false,
		[], [Vector2i(8, 1), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 6), Vector2i(8, 7), Vector2i(8, 8), Vector2i(8, 9), Vector2i(8, 10)], [Vector2i(8, 2), Vector2i(8, 5)],
		[{"local_pos": Vector2i(4, 0), "dir": Vector2i(0, -1), "target_room": &"annex_storage", "has_door": false}, {"local_pos": Vector2i(15, 6), "dir": Vector2i(1, 0), "target_room": &"annex_armory", "has_door": true}],
		[Vector2i(4, 4), Vector2i(11, 4), Vector2i(12, 8)], [&"enc_maintenance_1", &"enc_maintenance_2"], [],
		[{"def_id": &"coolant_pipe", "local_pos": Vector2i(2, 7)}, {"def_id": &"pushable_cart", "local_pos": Vector2i(5, 7)}, {"def_id": &"damaged_casing", "local_pos": Vector2i(10, 5)}, {"def_id": &"maintenance_crate", "local_pos": Vector2i(12, 2), "loot": [{"item_id": "mechanical_salvage", "qty": 1}, {"item_id": "light_round", "qty": 6}]}],
		[]
	)

	# 6b. Branch B1: Maintenance Bay Variant B (multi_chamber, 16x12)
	_save_room(&"annex_maintenance_b", &"maintenance", &"b", &"multi_chamber", "Maintenance Bay", Vector2i(16, 12), Vector2i(36, 34), &"industrial", &"ochre", false,
		[], [Vector2i(6, 1), Vector2i(6, 2), Vector2i(6, 4), Vector2i(6, 5), Vector2i(6, 6), Vector2i(6, 8), Vector2i(6, 9), Vector2i(6, 10)], [Vector2i(6, 3), Vector2i(6, 7)],
		[{"local_pos": Vector2i(4, 0), "dir": Vector2i(0, -1), "target_room": &"annex_storage", "has_door": false}, {"local_pos": Vector2i(15, 6), "dir": Vector2i(1, 0), "target_room": &"annex_armory", "has_door": true}],
		[Vector2i(3, 8), Vector2i(10, 3), Vector2i(12, 7)], [&"enc_maintenance_2", &"enc_maintenance_1"], [],
		[{"def_id": &"coolant_pipe", "local_pos": Vector2i(2, 7)}, {"def_id": &"pushable_cart", "local_pos": Vector2i(9, 6)}, {"def_id": &"damaged_casing", "local_pos": Vector2i(4, 5)}, {"def_id": &"maintenance_crate", "local_pos": Vector2i(13, 9), "loot": [{"item_id": "mechanical_salvage", "qty": 1}, {"item_id": "light_round", "qty": 6}]}],
		[]
	)

	# 7a. Branch B2: Security Armory Variant A (corridor, 14x10)
	_save_room(&"annex_armory_a", &"armory", &"a", &"corridor", "Security Armory", Vector2i(14, 10), Vector2i(55, 35), &"purple", &"purple_brick", false,
		[], [Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6)], [],
		[{"local_pos": Vector2i(0, 5), "dir": Vector2i(-1, 0), "target_room": &"annex_maintenance", "has_door": false}, {"local_pos": Vector2i(10, 0), "dir": Vector2i(0, -1), "target_room": &"annex_research", "has_door": true}],
		[Vector2i(5, 2), Vector2i(10, 5), Vector2i(9, 8)], [&"enc_armory_1", &"enc_armory_2"], [],
		[{"def_id": &"armory_locker", "local_pos": Vector2i(6, 4), "loot": [{"item_id": "breach_shotgun", "qty": 1}, {"item_id": "shotgun_shell", "qty": 4}]}, {"def_id": &"metal_cabinet", "local_pos": Vector2i(12, 7), "loot": [{"item_id": "credits", "qty": 6}]}],
		[]
	)

	# 7b. Branch B2: Security Armory Variant B (corridor, 14x10)
	_save_room(&"annex_armory_b", &"armory", &"b", &"corridor", "Security Armory", Vector2i(14, 10), Vector2i(55, 35), &"purple", &"purple_brick", false,
		[], [Vector2i(3, 2), Vector2i(3, 7), Vector2i(9, 2), Vector2i(9, 7)], [],
		[{"local_pos": Vector2i(0, 5), "dir": Vector2i(-1, 0), "target_room": &"annex_maintenance", "has_door": false}, {"local_pos": Vector2i(10, 0), "dir": Vector2i(0, -1), "target_room": &"annex_research", "has_door": true}],
		[Vector2i(6, 2), Vector2i(11, 5), Vector2i(7, 8)], [&"enc_armory_2", &"enc_armory_1"], [],
		[{"def_id": &"armory_locker", "local_pos": Vector2i(6, 5), "loot": [{"item_id": "breach_shotgun", "qty": 1}, {"item_id": "shotgun_shell", "qty": 4}]}, {"def_id": &"metal_cabinet", "local_pos": Vector2i(2, 2), "loot": [{"item_id": "credits", "qty": 6}]}],
		[]
	)

	# 8. Research Hub Variant A (multi_chamber, 16x12)
	_save_room(&"annex_research", &"research", &"a", &"multi_chamber", "Research Hub", Vector2i(16, 12), Vector2i(55, 20), &"slate", &"lab_cyan", false,
		[], [Vector2i(11, 1), Vector2i(11, 2), Vector2i(11, 4), Vector2i(11, 5), Vector2i(12, 5), Vector2i(13, 5), Vector2i(14, 5)], [Vector2i(11, 3)],
		[
			{"local_pos": Vector2i(10, 0), "dir": Vector2i(0, -1), "target_room": &"annex_greenhouse", "has_door": false},
			{"local_pos": Vector2i(10, 11), "dir": Vector2i(0, 1), "target_room": &"annex_armory", "has_door": false},
			{"local_pos": Vector2i(15, 6), "dir": Vector2i(1, 0), "target_room": &"annex_generator", "has_door": true},
		],
		[Vector2i(5, 6), Vector2i(13, 8), Vector2i(8, 9)], [&"enc_research_1", &"enc_research_2", &"pack_drone_crossfire"], [],
		[
			{"def_id": &"research_terminal", "local_pos": Vector2i(3, 3)},
			{"def_id": &"relay_console", "local_pos": Vector2i(8, 3)},
			{"def_id": &"glass_tank", "local_pos": Vector2i(7, 4)},
			{"def_id": &"archive_desk", "local_pos": Vector2i(13, 2), "loot": [{"item_id": "credits", "qty": 5}], "note_id": "note_research_desk"},
			{"def_id": &"specimen_cabinet", "local_pos": Vector2i(4, 9), "loot": [{"item_id": "drone_processor", "qty": 1}]},
		],
		[]
	)

	# 8b. Research Hub Variant B (multi_chamber, 16x12)
	_save_room(&"annex_research_b", &"research", &"b", &"multi_chamber", "Research Hub", Vector2i(16, 12), Vector2i(55, 20), &"slate", &"lab_cyan", false,
		[], [Vector2i(5, 1), Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 5), Vector2i(5, 6), Vector2i(5, 8)], [Vector2i(5, 4), Vector2i(5, 7)],
		[
			{"local_pos": Vector2i(10, 0), "dir": Vector2i(0, -1), "target_room": &"annex_greenhouse", "has_door": false},
			{"local_pos": Vector2i(10, 11), "dir": Vector2i(0, 1), "target_room": &"annex_armory", "has_door": false},
			{"local_pos": Vector2i(15, 6), "dir": Vector2i(1, 0), "target_room": &"annex_generator", "has_door": true},
		],
		[Vector2i(8, 4), Vector2i(12, 8), Vector2i(7, 9)], [&"enc_research_2", &"enc_research_1", &"pack_hybrid_hunt"], [],
		[
			{"def_id": &"research_terminal", "local_pos": Vector2i(2, 8)},
			{"def_id": &"relay_console", "local_pos": Vector2i(13, 3)},
			{"def_id": &"glass_tank", "local_pos": Vector2i(9, 5)},
			{"def_id": &"archive_desk", "local_pos": Vector2i(3, 2), "loot": [{"item_id": "credits", "qty": 5}], "note_id": "note_research_desk"},
			{"def_id": &"specimen_cabinet", "local_pos": Vector2i(12, 9), "loot": [{"item_id": "drone_processor", "qty": 1}]},
		],
		[]
	)

	# 9a. Generator Hall Variant A (atrium, 16x12)
	_save_room(&"annex_generator_a", &"generator", &"a", &"atrium", "Generator Hall", Vector2i(16, 12), Vector2i(73, 20), &"industrial", &"vent_ochre", false,
		[], [Vector2i(5, 3), Vector2i(5, 8), Vector2i(11, 3), Vector2i(11, 8)], [],
		[{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_research", "has_door": false}, {"local_pos": Vector2i(15, 6), "dir": Vector2i(1, 0), "target_room": &"annex_requisition", "has_door": true}],
		[Vector2i(10, 3), Vector2i(12, 6), Vector2i(7, 9)], [&"enc_generator_1", &"enc_generator_2"], [],
		[{"def_id": &"generator_panel", "local_pos": Vector2i(3, 6), "links_room_hazards": true}, {"def_id": &"relay_console", "local_pos": Vector2i(4, 2)}, {"def_id": &"damaged_casing", "local_pos": Vector2i(6, 4)}, {"def_id": &"maintenance_crate", "local_pos": Vector2i(12, 9), "loot": [{"item_id": "credits", "qty": 5}, {"item_id": "mechanical_salvage", "qty": 1}]}],
		[Vector2i(7, 4), Vector2i(8, 4), Vector2i(9, 4), Vector2i(9, 5), Vector2i(9, 6), Vector2i(9, 7)]
	)

	# 9b. Generator Hall Variant B (atrium, 16x12)
	_save_room(&"annex_generator_b", &"generator", &"b", &"atrium", "Generator Hall", Vector2i(16, 12), Vector2i(73, 20), &"industrial", &"vent_ochre", false,
		[], [Vector2i(6, 4), Vector2i(6, 7), Vector2i(11, 4), Vector2i(11, 7)], [],
		[{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_research", "has_door": false}, {"local_pos": Vector2i(15, 6), "dir": Vector2i(1, 0), "target_room": &"annex_requisition", "has_door": true}],
		[Vector2i(12, 3), Vector2i(10, 9), Vector2i(4, 9)], [&"enc_generator_2", &"enc_generator_1"], [],
		[{"def_id": &"generator_panel", "local_pos": Vector2i(3, 4), "links_room_hazards": true}, {"def_id": &"relay_console", "local_pos": Vector2i(9, 2)}, {"def_id": &"damaged_casing", "local_pos": Vector2i(7, 6)}, {"def_id": &"maintenance_crate", "local_pos": Vector2i(13, 8), "loot": [{"item_id": "credits", "qty": 5}, {"item_id": "mechanical_salvage", "qty": 1}]}],
		[Vector2i(7, 5), Vector2i(8, 5), Vector2i(8, 6), Vector2i(9, 6), Vector2i(9, 7)]
	)

	# 10. Field Requisition (vestibule, 12x10, safe room!)
	_save_room(&"annex_requisition", &"shop", &"a", &"vestibule", "Field Requisition", Vector2i(12, 10), Vector2i(91, 21), &"slate", &"lab_gray", true,
		[], [], [],
		[
			{"local_pos": Vector2i(0, 5), "dir": Vector2i(-1, 0), "target_room": &"annex_generator", "has_door": false},
			{"local_pos": Vector2i(11, 5), "dir": Vector2i(1, 0), "target_room": &"annex_transit", "has_door": true},
			{"local_pos": Vector2i(6, 9), "dir": Vector2i(0, 1), "target_room": &"annex_salvage_cache", "has_door": true},
		],
		[], [], [],
		[{"def_id": &"field_shop_terminal", "local_pos": Vector2i(6, 3)}, {"def_id": &"supply_crate", "local_pos": Vector2i(3, 7), "loot": [{"item_id": "credits", "qty": 4}, {"item_id": "light_round", "qty": 4}]}],
		[]
	)

	# 11. Optional Salvage Cache (l_shape, 10x8)
	_save_room(&"annex_salvage_cache", &"salvage_cache", &"a", &"l_shape", "Salvage Cache", Vector2i(10, 8), Vector2i(92, 34), &"industrial", &"rust", false,
		[Rect2i(0, 4, 4, 4)], [], [],
		[{"local_pos": Vector2i(5, 0), "dir": Vector2i(0, -1), "target_room": &"annex_requisition", "has_door": false}],
		[Vector2i(6, 4), Vector2i(8, 5)], [&"enc_salvage_1"], [],
		[{"def_id": &"pressure_canister", "local_pos": Vector2i(6, 2)}, {"def_id": &"salvage_crate", "local_pos": Vector2i(7, 2), "loot": [{"item_id": "mechanical_salvage", "qty": 2}, {"item_id": "credits", "qty": 8}]}, {"def_id": &"credit_drawer", "local_pos": Vector2i(7, 6), "loot": [{"item_id": "credits", "qty": 6}, {"item_id": "shotgun_shell", "qty": 2}]}],
		[]
	)

	# 12. Transit Gallery Variant A (corridor, 14x8)
	_save_room(&"annex_transit", &"transit", &"a", &"corridor", "Transit Gallery", Vector2i(14, 8), Vector2i(105, 22), &"slate", &"lab_cyan", false,
		[], [Vector2i(4, 2), Vector2i(4, 5), Vector2i(9, 2), Vector2i(9, 5)], [],
		[{"local_pos": Vector2i(0, 4), "dir": Vector2i(-1, 0), "target_room": &"annex_requisition", "has_door": false}, {"local_pos": Vector2i(13, 4), "dir": Vector2i(1, 0), "target_room": &"annex_checkpoint", "has_door": true}],
		[Vector2i(11, 4), Vector2i(7, 3), Vector2i(7, 5)], [&"enc_transit_1", &"pack_sentry_nest"], [],
		[{"def_id": &"supply_crate", "local_pos": Vector2i(2, 2), "loot": [{"item_id": "light_round", "qty": 4}]}, {"def_id": &"relay_console", "local_pos": Vector2i(7, 1)}],
		[]
	)

	# 12b. Transit Gallery Variant B (corridor, 14x8)
	_save_room(&"annex_transit_b", &"transit", &"b", &"corridor", "Transit Gallery", Vector2i(14, 8), Vector2i(105, 22), &"slate", &"lab_cyan", false,
		[], [Vector2i(6, 3), Vector2i(6, 4), Vector2i(7, 3), Vector2i(7, 4)], [],
		[{"local_pos": Vector2i(0, 4), "dir": Vector2i(-1, 0), "target_room": &"annex_requisition", "has_door": false}, {"local_pos": Vector2i(13, 4), "dir": Vector2i(1, 0), "target_room": &"annex_checkpoint", "has_door": true}],
		[Vector2i(10, 2), Vector2i(10, 6), Vector2i(3, 5)], [&"pack_sentry_nest", &"enc_transit_1"], [],
		[{"def_id": &"supply_crate", "local_pos": Vector2i(11, 6), "loot": [{"item_id": "light_round", "qty": 4}]}, {"def_id": &"relay_console", "local_pos": Vector2i(2, 6)}],
		[]
	)

	# 12c-f. Additional Optional Discovery Chambers (Sec 10.1)
	_save_room(&"annex_observation_theatre", &"observation_theatre", &"a", &"multi_chamber", "Observation Theatre", Vector2i(14, 10), Vector2i(74, 4), &"slate", &"lab_cyan", false,
		[], [Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 4), Vector2i(8, 5), Vector2i(8, 7), Vector2i(8, 8)], [Vector2i(8, 3), Vector2i(8, 6)],
		[],
		[Vector2i(4, 6), Vector2i(11, 4), Vector2i(11, 7)], [&"enc_research_1", &"pack_drone_crossfire"], [],
		[{"def_id": &"research_terminal", "local_pos": Vector2i(11, 2)}, {"def_id": &"glass_tank", "local_pos": Vector2i(6, 4)}, {"def_id": &"specimen_cabinet", "local_pos": Vector2i(3, 2), "loot": [{"item_id": "fungal_tissue", "qty": 1}]}],
		[], true
	)

	_save_room(&"annex_flooded_utility", &"flooded_utility", &"a", &"atrium", "Flooded Utility", Vector2i(15, 10), Vector2i(74, 36), &"industrial", &"rust", false,
		[], [Vector2i(5, 3), Vector2i(9, 6)], [],
		[],
		[Vector2i(10, 3), Vector2i(12, 7), Vector2i(6, 7)], [&"enc_maintenance_1", &"pack_drone_crossfire"], [],
		[{"def_id": &"water_pipe", "local_pos": Vector2i(3, 4)}, {"def_id": &"relay_console", "local_pos": Vector2i(12, 2)}, {"def_id": &"floor_drain", "local_pos": Vector2i(7, 5)}, {"def_id": &"salvage_crate", "local_pos": Vector2i(12, 8), "loot": [{"item_id": "mechanical_salvage", "qty": 2}]}],
		[Vector2i(7, 3), Vector2i(8, 3)], true, &"", [], [], [Vector2i(3, 5), Vector2i(4, 5), Vector2i(4, 6)]
	)

	_save_room(&"annex_abandoned_infirmary", &"abandoned_infirmary", &"a", &"l_shape", "Abandoned Infirmary", Vector2i(14, 10), Vector2i(92, 4), &"slate", &"lab_gray", false,
		[Rect2i(10, 0, 4, 4)], [Vector2i(5, 4)], [],
		[],
		[Vector2i(7, 6), Vector2i(3, 7)], [&"enc_storage_1", &"pack_stalker_flank"], [],
		[{"def_id": &"medical_cabinet", "local_pos": Vector2i(3, 2), "loot": [{"item_id": "field_medkit", "qty": 1}, {"item_id": "credits", "qty": 6}]}, {"def_id": &"supply_crate", "local_pos": Vector2i(8, 8), "loot": [{"item_id": "spore_suppressant", "qty": 1}]}],
		[], true
	)

	_save_room(&"annex_quarantine_annex", &"quarantine_annex", &"a", &"irregular", "Quarantine Annex", Vector2i(15, 10), Vector2i(140, 4), &"moss", &"moss_green", false,
		[Rect2i(0, 0, 4, 3)], [Vector2i(7, 4), Vector2i(7, 5)], [],
		[],
		[Vector2i(10, 3), Vector2i(11, 7), Vector2i(4, 7)], [&"enc_greenhouse_1", &"pack_greenhouse_cluster", &"pack_hybrid_hunt"], [],
		[{"def_id": &"spore_vent", "local_pos": Vector2i(5, 2)}, {"def_id": &"organic_growth_mat", "local_pos": Vector2i(6, 6)}, {"def_id": &"specimen_cabinet", "local_pos": Vector2i(12, 2), "loot": [{"item_id": "spore_sac", "qty": 1}, {"item_id": "fungal_tissue", "qty": 1}]}],
		[], true
	)

	# 13a. Security Checkpoint Variant A (irregular, 16x12)
	_save_room(&"annex_checkpoint_a", &"checkpoint", &"a", &"irregular", "Security Checkpoint", Vector2i(16, 12), Vector2i(121, 20), &"purple", &"purple_brick", false,
		[Rect2i(0, 0, 4, 4), Rect2i(12, 8, 4, 4)], [Vector2i(7, 5), Vector2i(7, 6)], [],
		[
			{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_transit", "has_door": false},
			{"local_pos": Vector2i(8, 0), "dir": Vector2i(0, -1), "target_room": &"annex_vault", "has_door": true},
			{"local_pos": Vector2i(15, 6), "dir": Vector2i(1, 0), "target_room": &"annex_containment", "has_door": true},
		],
		[Vector2i(10, 4), Vector2i(12, 5), Vector2i(10, 8)], [&"enc_checkpoint_1", &"enc_checkpoint_2"], [],
		[{"def_id": &"security_console", "local_pos": Vector2i(5, 2)}, {"def_id": &"metal_cabinet", "local_pos": Vector2i(5, 9), "loot": [{"item_id": "credits", "qty": 6}, {"item_id": "field_medkit", "qty": 1}]}],
		[]
	)

	# 13b. Security Checkpoint Variant B (irregular, 16x12)
	_save_room(&"annex_checkpoint_b", &"checkpoint", &"b", &"irregular", "Security Checkpoint", Vector2i(16, 12), Vector2i(121, 20), &"purple", &"purple_brick", false,
		[Rect2i(12, 0, 4, 4), Rect2i(0, 8, 4, 4)], [Vector2i(8, 4), Vector2i(8, 7)], [],
		[
			{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_transit", "has_door": false},
			{"local_pos": Vector2i(8, 0), "dir": Vector2i(0, -1), "target_room": &"annex_vault", "has_door": true},
			{"local_pos": Vector2i(15, 6), "dir": Vector2i(1, 0), "target_room": &"annex_containment", "has_door": true},
		],
		[Vector2i(6, 4), Vector2i(11, 6), Vector2i(9, 9)], [&"enc_checkpoint_2", &"enc_checkpoint_1"], [],
		[{"def_id": &"security_console", "local_pos": Vector2i(3, 2)}, {"def_id": &"metal_cabinet", "local_pos": Vector2i(11, 9), "loot": [{"item_id": "credits", "qty": 6}, {"item_id": "field_medkit", "qty": 1}]}],
		[]
	)

	# 14. Optional Specimen Vault (l_shape so Checkpoint -> Vault -> Containment avoids 3x irregular, 14x10)
	_save_room(&"annex_vault", &"vault", &"a", &"l_shape", "Specimen Vault", Vector2i(14, 10), Vector2i(122, 6), &"purple", &"purple_stone", false,
		[Rect2i(10, 0, 4, 4)], [], [],
		[{"local_pos": Vector2i(7, 9), "dir": Vector2i(0, 1), "target_room": &"annex_checkpoint", "has_door": false}, {"local_pos": Vector2i(13, 5), "dir": Vector2i(1, 0), "target_room": &"annex_containment", "has_door": true}],
		[Vector2i(9, 5), Vector2i(11, 7)], [&"enc_vault_1"], [],
		[{"def_id": &"sealed_specimen_cabinet", "local_pos": Vector2i(3, 3), "loot": [{"item_id": "hybrid_sample", "qty": 1}]}, {"def_id": &"glass_tank", "local_pos": Vector2i(6, 3)}, {"def_id": &"credit_drawer", "local_pos": Vector2i(3, 7), "loot": [{"item_id": "credits", "qty": 10}, {"item_id": "smoke_canister", "qty": 1}]}],
		[]
	)

	# 15a. Containment Ward Variant A (irregular, 16x12)
	_save_room(&"annex_containment_a", &"containment", &"a", &"irregular", "Containment Ward", Vector2i(16, 12), Vector2i(139, 20), &"purple", &"purple_stone", false,
		[Rect2i(0, 8, 4, 4)], [Vector2i(5, 3), Vector2i(5, 4), Vector2i(10, 7), Vector2i(10, 8)], [],
		[
			{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_checkpoint", "has_door": false},
			{"local_pos": Vector2i(8, 0), "dir": Vector2i(0, -1), "target_room": &"annex_vault", "has_door": false},
			{"local_pos": Vector2i(15, 6), "dir": Vector2i(1, 0), "target_room": &"annex_central", "has_door": true},
		],
		[Vector2i(8, 5), Vector2i(12, 4), Vector2i(12, 8)], [&"enc_containment_1", &"enc_containment_2"], [],
		[{"def_id": &"pressure_canister", "local_pos": Vector2i(7, 3)}, {"def_id": &"cold_storage_unit", "local_pos": Vector2i(12, 2)}, {"def_id": &"specimen_cabinet", "local_pos": Vector2i(3, 2), "loot": [{"item_id": "hybrid_sample", "qty": 1}, {"item_id": "light_round", "qty": 6}]}],
		[]
	)

	# 15b. Containment Ward Variant B (irregular, 16x12)
	_save_room(&"annex_containment_b", &"containment", &"b", &"irregular", "Containment Ward", Vector2i(16, 12), Vector2i(139, 20), &"purple", &"purple_stone", false,
		[Rect2i(12, 8, 4, 4)], [Vector2i(6, 6), Vector2i(6, 7), Vector2i(10, 3), Vector2i(10, 4)], [],
		[
			{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_checkpoint", "has_door": false},
			{"local_pos": Vector2i(8, 0), "dir": Vector2i(0, -1), "target_room": &"annex_vault", "has_door": false},
			{"local_pos": Vector2i(15, 6), "dir": Vector2i(1, 0), "target_room": &"annex_central", "has_door": true},
		],
		[Vector2i(7, 4), Vector2i(12, 5), Vector2i(9, 8)], [&"enc_containment_2", &"enc_containment_1"], [],
		[{"def_id": &"pressure_canister", "local_pos": Vector2i(4, 3)}, {"def_id": &"cold_storage_unit", "local_pos": Vector2i(12, 3)}, {"def_id": &"specimen_cabinet", "local_pos": Vector2i(3, 8), "loot": [{"item_id": "hybrid_sample", "qty": 1}, {"item_id": "light_round", "qty": 6}]}],
		[]
	)

	# 16a. Central Chamber Boss Arena Variant A — Conduit Floor (atrium, 18x12)
	_save_room(&"annex_central", &"central", &"a", &"atrium", "Central Chamber", Vector2i(18, 12), Vector2i(157, 20), &"arcane", &"central_mix", false,
		[], [Vector2i(5, 3), Vector2i(13, 3), Vector2i(5, 8), Vector2i(13, 8)], [],
		[{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_containment", "has_door": false}, {"local_pos": Vector2i(9, 11), "dir": Vector2i(0, 1), "target_room": &"", "has_door": false}],
		[], [], [{"actor_id": &"rooted_custodian", "local_pos": Vector2i(9, 5)}],
		[{"def_id": &"central_archive_console", "local_pos": Vector2i(9, 2)}, {"def_id": &"extraction_door", "local_pos": Vector2i(9, 11)}],
		[Vector2i(6, 2), Vector2i(12, 2), Vector2i(6, 9), Vector2i(12, 9)], false, &"arena_conduit_floor"
	)

	# 16b. Central Chamber Boss Arena Variant B — Containment Pillars (atrium, 18x12)
	_save_room(&"annex_central_b", &"central", &"b", &"atrium", "Central Chamber", Vector2i(18, 12), Vector2i(157, 20), &"arcane", &"central_mix", false,
		[], [Vector2i(4, 5), Vector2i(4, 7), Vector2i(7, 2), Vector2i(11, 2), Vector2i(14, 5), Vector2i(14, 7)], [],
		[{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_containment", "has_door": false}, {"local_pos": Vector2i(9, 11), "dir": Vector2i(0, 1), "target_room": &"", "has_door": false}],
		[], [], [{"actor_id": &"rooted_custodian", "local_pos": Vector2i(9, 5)}],
		[{"def_id": &"central_archive_console", "local_pos": Vector2i(9, 1)}, {"def_id": &"extraction_door", "local_pos": Vector2i(9, 11)}, {"def_id": &"glass_tank", "local_pos": Vector2i(6, 7)}, {"def_id": &"glass_tank", "local_pos": Vector2i(12, 7)}],
		[], false, &"arena_containment_pillars"
	)

	# 16c. Central Chamber Boss Arena Variant C — Flooded Perimeter (atrium, 18x12)
	_save_room(&"annex_central_c", &"central", &"c", &"atrium", "Central Chamber", Vector2i(18, 12), Vector2i(157, 20), &"arcane", &"central_mix", false,
		[], [Vector2i(6, 4), Vector2i(12, 4), Vector2i(6, 8), Vector2i(12, 8)], [],
		[{"local_pos": Vector2i(0, 6), "dir": Vector2i(-1, 0), "target_room": &"annex_containment", "has_door": false}, {"local_pos": Vector2i(9, 11), "dir": Vector2i(0, 1), "target_room": &"", "has_door": false}],
		[], [], [{"actor_id": &"rooted_custodian", "local_pos": Vector2i(9, 5)}],
		[{"def_id": &"central_archive_console", "local_pos": Vector2i(9, 2)}, {"def_id": &"extraction_door", "local_pos": Vector2i(9, 11)}],
		[], false, &"arena_flooded_perimeter", [], [], [Vector2i(2, 2), Vector2i(3, 2), Vector2i(15, 2), Vector2i(15, 9), Vector2i(2, 9)]
	)


func _save_room(id: StringName, role: StringName, var_id: StringName, geom: StringName, dname: String, sz: Vector2i, orig: Vector2i, ftheme: StringName, wstyle: StringName, safe: bool, voids: Array, iwalls: Array, idoors: Array, conns: Array, sp_marks: Array, encs: Array, fixed_en: Array, inters: Array, haz: Array, is_opt: bool = false, arena_id: StringName = &"", pvars: Array = [], inc_compat: Array = [], pliq: Array = []) -> void:
	var r := RoomData.new()
	r.id = id
	r.role = role
	r.variant_id = var_id
	r.geometry_family = geom
	r.display_name = dname
	r.room_size = sz
	r.grid_origin = orig
	r.floor_theme = ftheme
	r.wall_style = wstyle
	r.is_safe_room = safe
	r.is_optional_room = is_opt
	r.boss_arena_variant_id = arena_id
	r.prop_variants = pvars
	var ic_arr: Array[StringName] = []
	for ic in inc_compat: ic_arr.append(ic)
	r.compatible_incidents = ic_arr
	var pl_arr: Array[Vector2i] = []
	for pl in pliq: pl_arr.append(pl)
	r.preset_liquids = pl_arr
	var v_arr: Array[Rect2i] = []
	for v in voids: v_arr.append(v)
	r.void_rects = v_arr
	var iw_arr: Array[Vector2i] = []
	for w in iwalls: iw_arr.append(w)
	r.interior_wall_cells = iw_arr
	var id_arr: Array[Vector2i] = []
	for d in idoors: id_arr.append(d)
	r.interior_doors = id_arr
	var c_arr: Array[Dictionary] = []
	for c in conns: c_arr.append(c)
	r.connectors = c_arr
	var s_arr: Array[Vector2i] = []
	for s in sp_marks: s_arr.append(s)
	r.spawn_markers = s_arr
	var enc_arr: Array[StringName] = []
	for e in encs: enc_arr.append(e)
	r.allowed_encounters = enc_arr
	var fe_arr: Array[Dictionary] = []
	for f in fixed_en: fe_arr.append(f)
	r.enemy_spawns = fe_arr
	var i_arr: Array[Dictionary] = []
	for it in inters: i_arr.append(it)
	r.interactable_spawns = i_arr
	var h_arr: Array[Vector2i] = []
	for h in haz: h_arr.append(h)
	r.hazard_cells = h_arr
	_save(r, "res://data/rooms/%s.tres" % String(id))
