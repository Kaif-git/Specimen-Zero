extends SceneTree

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/remains_profiles"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/capture_profiles"))

	var remains_defs := [
		{
			"id": &"remains_spore_crawler",
			"enemy_id": &"spore_crawler",
			"sprite": "remains_bio",
			"size": &"small",
			"whole": true,
			"whole_out": [{"item_id": "fungal_tissue", "qty": 2}],
			"obs": "The outer chitin is still mostly intact. A fungal sample can be extracted with a field kit.",
			"opts": [
				{"id": &"recover_fungal", "name": "Recover Fungal Tissue", "out": [{"item_id": "fungal_tissue", "qty": 1}], "states": [&"intact", &"damaged"], "cap": 1, "secured": true},
			],
		},
		{
			"id": &"remains_spore_stalker",
			"enemy_id": &"spore_stalker",
			"sprite": "remains_bio",
			"size": &"small",
			"whole": true,
			"whole_out": [{"item_id": "fungal_tissue", "qty": 2}],
			"obs": "Dense muscle fibers bound in pale mycelium. Useful tissue may be sealed.",
			"opts": [
				{"id": &"recover_fungal", "name": "Recover Fungal Tissue", "out": [{"item_id": "fungal_tissue", "qty": 1}], "states": [&"intact", &"damaged"], "cap": 1, "secured": true},
			],
		},
		{
			"id": &"remains_spore_lobber",
			"enemy_id": &"spore_lobber",
			"sprite": "remains_bio",
			"size": &"medium",
			"whole": true,
			"whole_out": [{"item_id": "spore_sac", "qty": 1}, {"item_id": "fungal_tissue", "qty": 1}],
			"obs": "Swollen spore bladder. Careful extraction yields an intact Spore Sac.",
			"opts": [
				{"id": &"recover_spore_sac", "name": "Recover Spore Sac", "out": [{"item_id": "spore_sac", "qty": 1}], "states": [&"intact", &"damaged"], "cap": 1, "secured": true},
				{"id": &"recover_fungal", "name": "Recover Fungal Tissue", "out": [{"item_id": "fungal_tissue", "qty": 1}], "states": [&"intact"], "cap": 1, "secured": true},
			],
		},
		{
			"id": &"remains_security_drone",
			"enemy_id": &"security_drone",
			"sprite": "remains_mech",
			"size": &"small",
			"whole": true,
			"whole_out": [{"item_id": "drone_processor", "qty": 1}, {"item_id": "mechanical_salvage", "qty": 2}],
			"obs": "Powered-down patrol frame. Processor core and metal casing remain accessible.",
			"opts": [
				{"id": &"recover_processor", "name": "Extract Drone Processor", "out": [{"item_id": "drone_processor", "qty": 1}], "states": [&"intact", &"damaged"], "cap": 1, "secured": true},
				{"id": &"recover_salvage", "name": "Strip Mechanical Salvage", "out": [{"item_id": "mechanical_salvage", "qty": 1}], "states": [&"intact", &"damaged", &"severely_damaged"], "cap": 1, "secured": true},
			],
		},
		{
			"id": &"remains_security_sentry",
			"enemy_id": &"security_sentry",
			"sprite": "remains_mech",
			"size": &"large",
			"whole": false,
			"whole_out": [{"item_id": "mechanical_salvage", "qty": 2}],
			"obs": "Anchored turret chassis. Heavy frame yields mechanical salvage and usable rounds.",
			"opts": [
				{"id": &"recover_salvage", "name": "Strip Mechanical Salvage", "out": [{"item_id": "mechanical_salvage", "qty": 1}], "states": [&"intact", &"damaged", &"severely_damaged"], "cap": 1, "secured": true},
				{"id": &"recover_ammo", "name": "Recover Light Rounds (x4)", "out": [{"item_id": "light_round", "qty": 4}], "states": [&"intact", &"damaged"], "cap": 0, "secured": false},
			],
		},
		{
			"id": &"remains_grafted_sentinel",
			"enemy_id": &"grafted_sentinel",
			"sprite": "remains_hybrid",
			"size": &"medium",
			"whole": true,
			"whole_out": [{"item_id": "hybrid_sample", "qty": 2}],
			"obs": "Fused alloy and mycelium matrix. Yields a rare Hybrid Sample if unburnt.",
			"opts": [
				{"id": &"recover_hybrid", "name": "Recover Hybrid Sample", "out": [{"item_id": "hybrid_sample", "qty": 1}], "states": [&"intact", &"damaged"], "cap": 1, "secured": true},
			],
		},
		{
			"id": &"remains_containment_brute",
			"enemy_id": &"containment_brute",
			"sprite": "remains_hybrid",
			"size": &"large",
			"whole": true,
			"whole_out": [{"item_id": "dense_tissue", "qty": 2}, {"item_id": "hybrid_sample", "qty": 1}],
			"obs": "Massive reinforced biomass. Heavy to drag, or extract Dense Tissue and salvage.",
			"opts": [
				{"id": &"recover_dense", "name": "Extract Dense Tissue", "out": [{"item_id": "dense_tissue", "qty": 1}], "states": [&"intact", &"damaged"], "cap": 1, "secured": true},
				{"id": &"recover_salvage", "name": "Strip Mechanical Salvage", "out": [{"item_id": "mechanical_salvage", "qty": 1}], "states": [&"intact", &"damaged", &"severely_damaged"], "cap": 1, "secured": true},
			],
		},
		{
			"id": &"remains_rooted_custodian",
			"enemy_id": &"rooted_custodian",
			"sprite": "remains_boss",
			"size": &"large",
			"whole": false,
			"whole_out": [],
			"obs": "The Rooted Custodian's central housing is open. Core Specimen and Archive Tablet await recovery.",
			"opts": [
				{"id": &"recover_core_and_tablet", "name": "Recover Core Specimen & Archive Tablet", "out": [{"item_id": "core_specimen", "qty": 1}, {"item_id": "archive_tablet", "qty": 1}], "states": [&"intact", &"damaged", &"severely_damaged", &"unrecoverable"], "cap": 0, "secured": true},
			],
		},
	]

	for rd in remains_defs:
		var rp := RemainsProfileData.new()
		rp.id = rd["id"]
		rp.source_enemy_id = rd["enemy_id"]
		rp.remains_sprite_id = rd["sprite"]
		rp.size_class = rd["size"]
		rp.whole_remains_recoverable = rd["whole"]
		rp.whole_remains_outputs.assign(rd["whole_out"])
		rp.observation_text = rd["obs"]
		var opts: Array[RecoveryOptionData] = []
		for od in rd["opts"]:
			var opt := RecoveryOptionData.new()
			opt.id = od["id"]
			opt.display_name = od["name"]
			opt.output_items.assign(od["out"])
			opt.allowed_integrity_states.assign(od["states"])
			opt.capacity_cost = int(od["cap"])
			opt.grants_secured_sample = bool(od["secured"])
			opts.append(opt)
		rp.recovery_options = opts
		ResourceSaver.save(rp, "res://data/remains_profiles/%s.tres" % String(rp.id))

	var capture_defs := [
		{
			"id": &"capture_spore_crawler",
			"enemy_id": &"spore_crawler",
			"obs_id": "live_obs_spore_crawler",
			"title": "Live Spore Crawler Specimen",
			"text": "Active mycelial pulse observed inside containment; reveals heightened spore conductivity when alive.",
		},
		{
			"id": &"capture_spore_stalker",
			"enemy_id": &"spore_stalker",
			"obs_id": "live_obs_spore_stalker",
			"title": "Live Spore Stalker Specimen",
			"text": "Rapid twitch-fiber response recorded in stasis bay; confirms cold-reactive metabolism.",
		},
		{
			"id": &"capture_spore_lobber",
			"enemy_id": &"spore_lobber",
			"obs_id": "live_obs_spore_lobber",
			"title": "Live Spore Lobber Specimen",
			"text": "Pressurized spore bladder maintains internal pressure while alive in containment.",
		},
	]
	for cd in capture_defs:
		var cp := CaptureProfileData.new()
		cp.id = cd["id"]
		cp.source_enemy_id = cd["enemy_id"]
		cp.capture_eligible = true
		cp.live_observation_id = cd["obs_id"]
		cp.live_specimen_title = cd["title"]
		cp.live_observation_text = cd["text"]
		ResourceSaver.save(cp, "res://data/capture_profiles/%s.tres" % String(cp.id))

	# Link remains_profile_id & capture_profile_id onto ActorData
	var cap_map := {
		"spore_crawler": &"capture_spore_crawler",
		"spore_stalker": &"capture_spore_stalker",
		"spore_lobber": &"capture_spore_lobber",
	}
	for eid in ["spore_crawler", "spore_stalker", "spore_lobber", "security_drone", "security_sentry", "grafted_sentinel", "containment_brute", "rooted_custodian"]:
		var apath := "res://data/actors/%s.tres" % eid
		var ac := load(apath) as ActorData
		if ac != null:
			ac.remains_profile_id = StringName("remains_" + eid)
			if cap_map.has(eid):
				ac.capture_eligible = true
				ac.capture_profile_id = cap_map[eid]
			else:
				ac.capture_eligible = false
				ac.capture_profile_id = &""
			ResourceSaver.save(ac, apath)
	print("Generated v0.7 remains & capture profiles successfully.")
	quit(0)
