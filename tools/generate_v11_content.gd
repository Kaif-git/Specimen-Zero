extends SceneTree

func _init() -> void:
	print("=== Generating v1.1 Functional Anatomy Dependencies & Species Survival Models ===")
	var specs := {
		"anatomy_humanoid": {
			"survival_mode": &"vital_organ_or_pool",
			"vital_node_ids": [&"head", &"torso", &"neural_core", &"circulatory_core"],
			"distributed_collapse_threshold": 0.25,
			"defeat_cause_template": "Vital organ trauma / operative incapacitated",
			"integrity_unit_label": "Tissue Durability",
			"regions": {
				"head": {"structural_group": &"sensory", "capability_weights": {"vision": 0.6, "neural": 0.5}},
				"skull": {"structural_group": &"protection", "capability_weights": {"posture": 0.25}, "rolls_up_to_parent": false, "durability_label": "Cranial Bone Durability"},
				"face": {"structural_group": &"sensory", "capability_weights": {"vision": 0.85, "breathing": 0.25}, "rolls_up_to_parent": false, "durability_label": "Sensory Tissue Durability"},
				"torso": {"structural_group": &"core", "capability_weights": {"core": 1.0, "posture": 0.5, "breathing": 0.5}},
				"chest": {"structural_group": &"respiratory", "capability_weights": {"breathing": 0.75}, "rolls_up_to_parent": false},
				"abdomen": {"structural_group": &"core", "capability_weights": {"core": 0.65, "posture": 0.35}, "rolls_up_to_parent": false},
				"back": {"structural_group": &"stabilizer", "capability_weights": {"posture": 0.55}, "rolls_up_to_parent": false},
				"pelvis": {"structural_group": &"stabilizer", "capability_weights": {"posture": 0.5, "locomotion": 0.35}, "rolls_up_to_parent": false},
				"left_arm": {"structural_group": &"attack", "capability_weights": {"arm_force": 0.45, "grip": 0.35}},
				"left_shoulder": {"structural_group": &"attack", "capability_weights": {"arm_force": 0.65}, "rolls_up_to_parent": false, "linked_capabilities": [&"arm_force"]},
				"left_upper_arm": {"structural_group": &"attack", "capability_weights": {"arm_force": 0.55}, "rolls_up_to_parent": false, "linked_capabilities": [&"arm_force"]},
				"left_elbow": {"structural_group": &"attack", "capability_weights": {"arm_force": 0.4, "weapon_stability": 0.4}, "rolls_up_to_parent": false, "linked_capabilities": [&"weapon_stability"]},
				"left_forearm": {"structural_group": &"attack", "capability_weights": {"weapon_stability": 0.65, "grip": 0.3}, "rolls_up_to_parent": false, "linked_capabilities": [&"weapon_stability", &"grip"]},
				"left_wrist": {"structural_group": &"attack", "capability_weights": {"weapon_stability": 0.55, "grip": 0.5}, "rolls_up_to_parent": false, "linked_capabilities": [&"grip"]},
				"left_hand": {"structural_group": &"attack", "capability_weights": {"grip": 0.75}, "rolls_up_to_parent": false, "linked_capabilities": [&"grip"]},
				"left_fingers": {"structural_group": &"attack", "capability_weights": {"grip": 0.55}, "rolls_up_to_parent": false, "linked_capabilities": [&"grip"]},
				"right_arm": {"structural_group": &"attack", "capability_weights": {"arm_force": 0.45, "grip": 0.35}},
				"right_shoulder": {"structural_group": &"attack", "capability_weights": {"arm_force": 0.65}, "rolls_up_to_parent": false, "linked_capabilities": [&"arm_force"]},
				"right_upper_arm": {"structural_group": &"attack", "capability_weights": {"arm_force": 0.55}, "rolls_up_to_parent": false, "linked_capabilities": [&"arm_force"]},
				"right_elbow": {"structural_group": &"attack", "capability_weights": {"arm_force": 0.4, "weapon_stability": 0.4}, "rolls_up_to_parent": false, "linked_capabilities": [&"weapon_stability"]},
				"right_forearm": {"structural_group": &"attack", "capability_weights": {"weapon_stability": 0.65, "grip": 0.3}, "rolls_up_to_parent": false, "linked_capabilities": [&"weapon_stability", &"grip"]},
				"right_wrist": {"structural_group": &"attack", "capability_weights": {"weapon_stability": 0.55, "grip": 0.5}, "rolls_up_to_parent": false, "linked_capabilities": [&"grip"]},
				"right_hand": {"structural_group": &"attack", "capability_weights": {"grip": 0.75}, "rolls_up_to_parent": false, "linked_capabilities": [&"grip"]},
				"right_fingers": {"structural_group": &"attack", "capability_weights": {"grip": 0.55}, "rolls_up_to_parent": false, "linked_capabilities": [&"grip"]},
				"left_leg": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.5}},
				"left_hip": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.45, "posture": 0.3}, "rolls_up_to_parent": false},
				"left_thigh": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.45}, "rolls_up_to_parent": false},
				"left_knee": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.5}, "rolls_up_to_parent": false},
				"left_lower_leg": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.4}, "rolls_up_to_parent": false},
				"left_ankle": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.45}, "rolls_up_to_parent": false},
				"left_foot": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.45}, "rolls_up_to_parent": false},
				"right_leg": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.5}},
				"right_hip": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.45, "posture": 0.3}, "rolls_up_to_parent": false},
				"right_thigh": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.45}, "rolls_up_to_parent": false},
				"right_knee": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.5}, "rolls_up_to_parent": false},
				"right_lower_leg": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.4}, "rolls_up_to_parent": false},
				"right_ankle": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.45}, "rolls_up_to_parent": false},
				"right_foot": {"structural_group": &"locomotion", "capability_weights": {"locomotion": 0.45}, "rolls_up_to_parent": false},
			},
		},
		"anatomy_spore_crawler": {
			"survival_mode": &"distributed_network",
			"vital_node_ids": [&"mycelium_core", &"crawler_spore_sac"],
			"distributed_collapse_threshold": 0.32,
			"defeat_cause_template": "Vital mycelium network collapsed",
			"integrity_unit_label": "Chitin / Mycelial Durability",
			"regions": {
				"sensory_cluster": {"capability_weights": {"vision": 1.0, "sensory_cluster": 1.0}, "durability_label": "Sensory Node Tissue"},
				"carapace": {"capability_weights": {"posture": 0.8}, "durability_label": "Chitin Carapace Durability"},
				"mycelium_core": {"capability_weights": {"core": 1.0, "spore_sac": 1.0}, "durability_label": "Vital Core Integrity"},
				"forelimbs": {"capability_weights": {"arm_force": 0.9, "grip": 0.8}, "durability_label": "Mandible / Forelimb Durability"},
				"hind_legs": {"capability_weights": {"locomotion": 1.0}, "durability_label": "Locomotor Leg Durability"},
			},
		},
		"anatomy_spore_stalker": {
			"survival_mode": &"vital_organ_or_pool",
			"vital_node_ids": [&"head", &"torso", &"stalker_neural_node"],
			"distributed_collapse_threshold": 0.30,
			"defeat_cause_template": "Neural crest & vital thorax destroyed",
			"integrity_unit_label": "Fungal Muscle Durability",
			"regions": {
				"head": {"capability_weights": {"vision": 1.0, "arm_force": 0.6}, "durability_label": "Crest & Jaw Durability"},
				"torso": {"capability_weights": {"core": 1.0, "posture": 0.7}, "durability_label": "Thorax Durability"},
				"hind_limbs": {"capability_weights": {"locomotion": 1.0}, "durability_label": "Pounce Limb Durability"},
			},
		},
		"anatomy_spore_lobber": {
			"survival_mode": &"distributed_network",
			"vital_node_ids": [&"spore_sac", &"carapace", &"lobber_sac_organ"],
			"distributed_collapse_threshold": 0.35,
			"defeat_cause_template": "Spore reservoir & mycelium husk ruptured",
			"integrity_unit_label": "Fungal Sac / Carapace Durability",
			"regions": {
				"spore_sac": {"capability_weights": {"spore_sac": 1.0, "core": 0.7}, "durability_label": "Volatile Sac Durability"},
				"carapace": {"capability_weights": {"posture": 0.9}, "durability_label": "Plating Durability"},
				"legs": {"capability_weights": {"locomotion": 1.0}, "durability_label": "Stalk Leg Durability"},
			},
		},
		"anatomy_security_drone": {
			"survival_mode": &"chassis_power_core",
			"vital_node_ids": [&"chassis_shell", &"processor_bay", &"drone_power_cell"],
			"distributed_collapse_threshold": 0.25,
			"defeat_cause_template": "Power core disabled / chassis shutdown",
			"integrity_unit_label": "Alloy Structural Integrity",
			"regions": {
				"optic_array": {"capability_weights": {"vision": 1.0}, "durability_label": "Optic Sensor Integrity"},
				"chassis_shell": {"capability_weights": {"posture": 0.8, "core": 0.7}, "durability_label": "Alloy Hull Integrity"},
				"processor_bay": {"capability_weights": {"neural": 1.0, "core": 0.8}, "durability_label": "Logic Bus Integrity"},
				"stabilizers": {"capability_weights": {"locomotion": 1.0}, "durability_label": "Thruster Mount Integrity"},
			},
		},
		"anatomy_security_sentry": {
			"survival_mode": &"chassis_power_core",
			"vital_node_ids": [&"turret_head", &"sentry_power_core"],
			"distributed_collapse_threshold": 0.25,
			"defeat_cause_template": "Power core & targeting assembly disabled",
			"integrity_unit_label": "Turret Hardware Integrity",
			"regions": {
				"turret_head": {"capability_weights": {"vision": 1.0, "arm_force": 0.8}, "durability_label": "Barrel & Optic Integrity"},
				"pedestal": {"capability_weights": {"posture": 1.0, "core": 0.9}, "durability_label": "Armoured Pedestal Integrity"},
			},
		},
		"anatomy_grafted_sentinel": {
			"survival_mode": &"vital_organ_or_pool",
			"vital_node_ids": [&"outer_graft", &"sentinel_neural_core", &"sentinel_circulatory"],
			"distributed_collapse_threshold": 0.30,
			"defeat_cause_template": "Graft neural core & circulatory link collapsed",
			"integrity_unit_label": "Hybrid Graft Integrity",
			"regions": {
				"sensor_eye": {"capability_weights": {"vision": 1.0, "neural": 0.5}, "durability_label": "Grafted Optic Integrity"},
				"outer_graft": {"capability_weights": {"posture": 0.9, "core": 0.9}, "durability_label": "Graft Sheath Durability"},
				"limb_rig": {"capability_weights": {"locomotion": 1.0, "arm_force": 0.5}, "durability_label": "Servo-Limb Integrity"},
			},
		},
		"anatomy_containment_brute": {
			"survival_mode": &"vital_organ_or_pool",
			"vital_node_ids": [&"structural_core", &"head", &"brute_core"],
			"distributed_collapse_threshold": 0.30,
			"defeat_cause_template": "Structural chest core crushed",
			"integrity_unit_label": "Dense Tissue Durability",
			"regions": {
				"head": {"capability_weights": {"vision": 1.0, "neural": 0.5}, "durability_label": "Cranial Node Durability"},
				"plated_shoulder": {"capability_weights": {"posture": 0.9}, "durability_label": "Shoulder Plate Durability"},
				"structural_core": {"capability_weights": {"core": 1.0, "posture": 0.8}, "durability_label": "Core Integrity"},
				"crushing_arms": {"capability_weights": {"arm_force": 1.0, "grip": 0.9}, "durability_label": "Crushing Arm Durability"},
				"heavy_legs": {"capability_weights": {"locomotion": 1.0}, "durability_label": "Pillar Leg Durability"},
			},
		},
		"anatomy_rooted_custodian": {
			"survival_mode": &"distributed_network",
			"vital_node_ids": [&"bark_shell", &"custodian_core", &"custodian_conduits"],
			"distributed_collapse_threshold": 0.25,
			"defeat_cause_template": "Rooted core & conductive network collapsed",
			"integrity_unit_label": "Vascular Bark / Conduit Integrity",
			"regions": {
				"canopy_crown": {"capability_weights": {"vision": 1.0, "neural": 0.6}, "durability_label": "Canopy Sensor Integrity"},
				"bark_shell": {"capability_weights": {"posture": 1.0, "core": 0.9}, "durability_label": "Bark Shell Durability"},
				"root_tendrils": {"capability_weights": {"locomotion": 0.8, "arm_force": 0.7}, "durability_label": "Root Tendril Integrity"},
			},
		},
	}

	var count := 0
	for aid: String in specs.keys():
		var path := "res://data/anatomies/%s.tres" % aid
		if not ResourceLoader.exists(path):
			continue
		var anat := ResourceLoader.load(path) as AnatomyDefinition
		if anat == null:
			continue
		var sp: Dictionary = specs[aid]
		anat.survival_mode = sp["survival_mode"]
		var tvn: Array[StringName] = []
		for vn in (sp["vital_node_ids"] as Array):
			tvn.append(StringName(vn))
		anat.vital_node_ids = tvn
		anat.distributed_collapse_threshold = float(sp["distributed_collapse_threshold"])
		anat.defeat_cause_template = String(sp["defeat_cause_template"])
		anat.integrity_unit_label = String(sp["integrity_unit_label"])
		var rmap: Dictionary = sp.get("regions", {})
		for reg: BodyRegionDefinition in anat.body_regions:
			if reg != null and rmap.has(String(reg.id)):
				var rp: Dictionary = rmap[String(reg.id)]
				for k: String in rp.keys():
					if k == "linked_capabilities":
						var tc: Array[StringName] = []
						for lc in (rp[k] as Array):
							tc.append(StringName(lc))
						reg.linked_capabilities = tc
					else:
						reg.set(k, rp[k])
		ResourceSaver.save(anat, path)
		count += 1
	print("Updated anatomies with v1.1 functional graphs & survival models: %d" % count)
	quit(0)
