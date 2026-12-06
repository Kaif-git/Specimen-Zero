extends Node

signal campaign_changed
signal sample_secured(item_id: String, quantity: int)
signal discovery_unlocked(discovery_id: String)
signal settings_changed
signal specimen_added(specimen_id: String, new_quantity: int)
signal specimen_surveyed(specimen_id: String)
signal specimen_characterized(specimen_id: String, revealed_properties: Array[String])
signal lab_equipment_unlocked(equipment_id: String)
signal protocol_unlocked(protocol_id: String)
signal experiment_committed(result_id: String, consumed_inputs: Dictionary)
signal experiment_observed(observation_id: String)
signal research_discovered(research_id: String)
signal blueprint_unlocked(blueprint_id: String)
signal craft_completed(output_id: String, quantity: int)
signal notebook_entry_added(entry_id: String)
signal headquarters_project_completed(project_id: String)
signal training_focus_changed(focus_id: String)
signal loadout_preset_saved(preset_index: int)
signal loadout_preset_applied(preset_index: int)
signal expedition_manifest_created(manifest: Dictionary)
signal field_order_progress_changed(order_id: String, current: int, target: int, completed: bool)
signal field_order_completed(order_id: String)
signal expedition_archive_updated
signal cargo_changed
signal live_specimen_secured(species_id: String)
signal level_up_available(new_level: int, unspent_points: int)
signal weapon_art_unlocked(weapon_id: String, art_id: String)

const SAVE_VERSION := 9
const LEGACY_REMOVED_IDS := [
	"service_pistol", "breach_shotgun", "field_implement", "resonance_implement",
	"light_round", "shotgun_shell", "arcane_pulse", "repulsor_burst", "overclock_strike",
]

var campaign_credits: int = 0
var expeditions_completed: int = 0
var player_strength: int = 5
var player_speed: int = 5
var player_stamina_attr: int = 5
var player_level: int = 1
var player_xp: int = 0
var unspent_attribute_points: int = 0

var secured_samples: Dictionary = {}       # item_id -> int
var secured_resources: Dictionary = {}     # item_id -> int (e.g. mechanical_salvage)
var unlocked_recipes: Array[String] = []
var tested_pairings: Array[Dictionary] = []
var specimen_knowledge: Dictionary = {}    # item_id -> {"state": String, "known_properties": Array[String]}
var unlocked_lab_equipment: Array[String] = ["basic_analyzer", "standard_mixing_station"]
var unlocked_protocols: Array[String] = ["standard_assay"]
var experiment_history: Array[Dictionary] = []
var discovered_observations: Array[String] = []
var crafted_counts: Dictionary = {}
var unlocked_mutations: Array[String] = []
var installed_mutation: String = ""
var crafted_items: Array[String] = ["arming_sword"]
var unlocked_blueprints: Array[String] = []
var owned_modules: Array[String] = []
var equipped_modules: Dictionary = {"head": "", "torso": "", "arm": "", "legs": ""}
var owned_protection: Array[String] = []
var equipped_protection: Dictionary = {"head": "", "body": "", "hands": "", "feet": ""}
var equipped_armor_durability: Dictionary = {} # slot -> int durability persisted in HQ between runs
var equipped_primary_weapon: String = "arming_sword"
var equipped_offhand: String = ""
var weapon_art_mastery: Dictionary = {} # weapon_family -> int uses
var unlocked_weapon_arts: Dictionary = {} # weapon_family -> Array[String]
var player_anatomy_dict: Dictionary = {} # Serialized AnatomyState across HQ/runs
var discovered_enemy_anatomy: Dictionary = {} # species_id -> highest tier
var persistent_world_dict: Dictionary = {} # v1.4 WorldPersistenceService authoritative state
var persistent_world_enabled: bool = true
var last_death_world_stamp: String = ""
var permanent_upgrades: Array[String] = []
var completed_headquarters_projects: Array[String] = []
var loadout_presets: Array[Dictionary] = [{}, {}]
var shop_purchases: Dictionary = {}
var discovered_entities: Array[String] = []
var knowledge_notes: Array[String] = []
var archive_tablets: Array[String] = []
var deciphered_tablets: Array[String] = []
var boss_defeated_ever: bool = false
var campaign_id: String = "specimen_zero_campaign_01"
var expedition_index: int = 0
var recent_manifest_signatures: Array[Dictionary] = []
var expedition_archive: Array[Dictionary] = []
var staged_manifest: Dictionary = {}
var fixed_debug_seed: int = -1
var tutorial_steps_completed: Array[String] = []
var captured_live_specimens: Dictionary = {} # species_id -> {"count": int, "observation_granted": bool}
var hq_pending_recovery: Array[Dictionary] = []
var hq_recovery_history: Array[Dictionary] = []

var hq_consumable_stock: Dictionary = {
	"field_medkit": 2,
	"hemostatic_bandage": 1,
	"armor_repair_kit": 1,
	"smoke_canister": 0,
	"spore_suppressant": 0,
}

var settings: Dictionary = {
	"ui_scale": 1.0,
	"text_scale": 1.0,
	"film_grain": true,
	"scanlines": false,
	"chromatic_aberration": true,
	"reduced_shake": false,
	"reduced_animation": false,
	"auto_target_fast_mode": false,
}

# Transient Run State (expedition pack - cleared on death/return)
var run_active: bool = false
var run_credits: int = 0
var run_enemies_defeated: int = 0
var run_boss_defeated: bool = false
var run_rooms_visited: Array[String] = []
var run_samples_gained: Dictionary = {}
var run_discoveries: Array[String] = []
var run_consumables: Dictionary = {}
var run_field_shop_purchases: Dictionary = {}
var run_equipped_primary_weapon: String = "arming_sword"
var run_equipped_offhand: String = ""
var run_equipped_protection: Dictionary = {}
var run_armor_durability: Dictionary = {}
var run_equipped_modules: Dictionary = {}
var run_equipped_modifications: Array[String] = []
var run_thrown_weapon_cell: Vector2i = Vector2i(-1, -1)
var run_thrown_weapon_id: String = ""
var run_player_stamina: int = 100
var run_telemetry: Dictionary = {}
var run_defeat_snapshots: Dictionary = {}
var last_run_summary: Dictionary = {}
var pending_notifications: Array[String] = []


func reset_to_new_campaign() -> void:
	campaign_credits = 0
	expeditions_completed = 0
	player_strength = 5
	player_speed = 5
	player_stamina_attr = 5
	player_level = 1
	player_xp = 0
	unspent_attribute_points = 0
	secured_samples.clear()
	secured_resources.clear()
	unlocked_recipes.clear()
	tested_pairings.clear()
	specimen_knowledge.clear()
	unlocked_lab_equipment = ["basic_analyzer", "standard_mixing_station"]
	unlocked_protocols = ["standard_assay"]
	experiment_history.clear()
	discovered_observations.clear()
	crafted_counts.clear()
	unlocked_mutations.clear()
	installed_mutation = ""
	crafted_items = ["arming_sword"]
	unlocked_blueprints.clear()
	owned_modules.clear()
	equipped_modules = {"head": "", "torso": "", "arm": "", "legs": ""}
	owned_protection.clear()
	equipped_protection = {"head": "", "body": "", "hands": "", "feet": ""}
	equipped_armor_durability.clear()
	equipped_primary_weapon = "arming_sword"
	equipped_offhand = ""
	weapon_art_mastery.clear()
	unlocked_weapon_arts.clear()
	player_anatomy_dict.clear()
	discovered_enemy_anatomy.clear()
	persistent_world_dict.clear()
	persistent_world_enabled = true
	last_death_world_stamp = ""
	permanent_upgrades.clear()
	completed_headquarters_projects.clear()
	loadout_presets = [{}, {}]
	shop_purchases.clear()
	discovered_entities.clear()
	knowledge_notes.clear()
	archive_tablets.clear()
	deciphered_tablets.clear()
	boss_defeated_ever = false
	campaign_id = "specimen_zero_campaign_01"
	expedition_index = 0
	recent_manifest_signatures.clear()
	expedition_archive.clear()
	staged_manifest.clear()
	fixed_debug_seed = -1
	tutorial_steps_completed.clear()
	captured_live_specimens.clear()
	hq_pending_recovery.clear()
	hq_recovery_history.clear()
	hq_consumable_stock = {"field_medkit": 2, "hemostatic_bandage": 1, "armor_repair_kit": 1, "smoke_canister": 0, "spore_suppressant": 0}
	pending_notifications.clear()
	reset_transient_run()
	campaign_changed.emit()


func reset_transient_run() -> void:
	run_active = false
	run_credits = 0
	run_enemies_defeated = 0
	run_boss_defeated = false
	run_rooms_visited.clear()
	run_samples_gained.clear()
	run_discoveries.clear()
	run_consumables.clear()
	run_field_shop_purchases.clear()
	run_equipped_primary_weapon = equipped_primary_weapon
	run_equipped_offhand = equipped_offhand
	run_equipped_protection = equipped_protection.duplicate(true)
	run_armor_durability = equipped_armor_durability.duplicate(true)
	for pslot in ["head", "body", "hands", "feet"]:
		var pid := String(run_equipped_protection.get(pslot, ""))
		if pid != "":
			var pd := ContentRegistry.get_protection(StringName(pid))
			if pd != null:
				var mx := maxi(1, pd.max_durability)
				var cur := int(run_armor_durability.get(pslot, mx)) if run_armor_durability.has(pslot) else mx
				run_armor_durability[pslot] = clampi(cur, 0, mx)
	run_equipped_modules = equipped_modules.duplicate()
	run_equipped_modifications.clear()
	for v in equipped_modules.values():
		if String(v) != "":
			run_equipped_modifications.append(String(v))
	run_thrown_weapon_cell = Vector2i(-1, -1)
	run_thrown_weapon_id = ""
	run_player_stamina = get_max_stamina()
	run_telemetry.clear()
	run_defeat_snapshots.clear()
	run_environment_snapshot.clear()
	run_manifest.clear()
	run_selected_branch = ""
	run_field_order_id = ""
	run_field_order_progress = 0
	run_field_order_completed = false
	run_field_order_device_ids.clear()
	run_item_pickups.clear()
	run_highlights.clear()
	run_defeated_by_archetype.clear()
	run_optional_rooms_entered.clear()
	run_carried_cargo.clear()
	run_dragged_remains = {}
	run_specimen_container_used = 0
	run_specimen_container_capacity = 6
	run_capture_tools = {"field_stasis_net": 2, "containment_capsule": 1}


var run_environment_snapshot: Dictionary = {}
var run_manifest: Dictionary = {}
var run_selected_branch: String = ""
var run_field_order_id: String = ""
var run_field_order_progress: int = 0
var run_field_order_completed: bool = false
var run_field_order_device_ids: Array[String] = []
var run_item_pickups: Dictionary = {}
var run_highlights: Array[String] = []
var run_defeated_by_archetype: Dictionary = {}
var run_optional_rooms_entered: Array[String] = []
var run_carried_cargo: Dictionary = {}
var run_dragged_remains: Dictionary = {}
var run_specimen_container_used: int = 0
var run_specimen_container_capacity: int = 6
var run_capture_tools: Dictionary = {"field_stasis_net": 2, "containment_capsule": 1}


func begin_expedition() -> void:
	ContentRegistry.ensure_loaded()
	if staged_manifest.is_empty():
		prepare_expedition_briefing()
	var committed_manifest := staged_manifest.duplicate(true)
	staged_manifest.clear()
	reset_transient_run()
	run_active = true
	run_manifest = committed_manifest
	run_field_order_id = String(run_manifest.get("field_order_id", ""))
	expedition_manifest_created.emit(run_manifest)
	_mark_tutorial_silent("tut_hq_prepare")
	_mark_tutorial_silent("hq_arrival")
	run_equipped_primary_weapon = equipped_primary_weapon
	run_equipped_offhand = equipped_offhand
	run_equipped_protection = equipped_protection.duplicate(true)
	run_armor_durability = equipped_armor_durability.duplicate(true)
	for pslot in ["head", "body", "hands", "feet"]:
		var pid := String(run_equipped_protection.get(pslot, ""))
		if pid != "":
			var pd := ContentRegistry.get_protection(StringName(pid))
			if pd != null:
				var mx := maxi(1, pd.max_durability)
				var cur := int(run_armor_durability.get(pslot, mx)) if run_armor_durability.has(pslot) else mx
				run_armor_durability[pslot] = clampi(cur, 0, mx)
	run_equipped_modules = equipped_modules.duplicate()
	run_player_stamina = get_max_stamina()
	run_telemetry = {
		"arts_used": 0,
		"medkits_used": 0,
		"recover_actions": 0,
		"damage_dealt": 0,
		"damage_taken": 0,
	}

	# Transfer consumables (1 medkit if available in HQ stock, plus up to 1 smoke canister & suppressant)
	var take_med := mini(int(hq_consumable_stock.get("field_medkit", 0)), 1)
	hq_consumable_stock["field_medkit"] = int(hq_consumable_stock.get("field_medkit", 0)) - take_med
	run_consumables["field_medkit"] = take_med

	var take_hemo := mini(int(hq_consumable_stock.get("hemostatic_bandage", 0)), 1)
	hq_consumable_stock["hemostatic_bandage"] = int(hq_consumable_stock.get("hemostatic_bandage", 0)) - take_hemo
	run_consumables["hemostatic_bandage"] = take_hemo

	var take_rep := mini(int(hq_consumable_stock.get("armor_repair_kit", 0)), 1)
	hq_consumable_stock["armor_repair_kit"] = int(hq_consumable_stock.get("armor_repair_kit", 0)) - take_rep
	run_consumables["armor_repair_kit"] = take_rep

	var take_smoke := mini(int(hq_consumable_stock.get("smoke_canister", 0)), 1)
	hq_consumable_stock["smoke_canister"] = int(hq_consumable_stock.get("smoke_canister", 0)) - take_smoke
	run_consumables["smoke_canister"] = take_smoke

	var take_sup := mini(int(hq_consumable_stock.get("spore_suppressant", 0)), 1)
	hq_consumable_stock["spore_suppressant"] = int(hq_consumable_stock.get("spore_suppressant", 0)) - take_sup
	run_consumables["spore_suppressant"] = take_sup

	SaveManager.save_campaign()


func get_active_modules() -> Array[ModuleData]:
	ContentRegistry.ensure_loaded()
	var mods: Array[ModuleData] = []
	var src: Dictionary = run_equipped_modules if run_active else equipped_modules
	for slot_key in src.keys():
		var mid := String(src[slot_key])
		if mid != "":
			var m := ContentRegistry.get_module(StringName(mid))
			if m != null:
				mods.append(m)
	return mods


func get_attribute_curves() -> AttributeCurveData:
	return ContentRegistry.get_attribute_curves()


func get_max_hp() -> int:
	var curves := get_attribute_curves()
	var base := curves.get_max_hp(player_stamina_attr) if curves != null else (100 + maxi(0, player_stamina_attr - 5) * 4)
	for m in get_active_modules():
		base += m.max_hp_bonus * 3
	return base


func get_max_stamina() -> int:
	var curves := get_attribute_curves()
	var base := curves.get_max_stamina(player_stamina_attr) if curves != null else (100 + maxi(0, player_stamina_attr - 5) * 8)
	var src_mods: Array = run_equipped_modifications if run_active else []
	if not run_active:
		for v in equipped_modules.values():
			if String(v) != "":
				src_mods.append(String(v))
	if src_mods.has("core_resonator"):
		base = maxi(40, base - 5)
	return base


func get_primary_weapon() -> WeaponData:
	ContentRegistry.ensure_loaded()
	if run_active and run_thrown_weapon_id == run_equipped_primary_weapon and run_thrown_weapon_cell != Vector2i(-1, -1):
		return ContentRegistry.get_weapon(&"unarmed")
	var wid := run_equipped_primary_weapon if run_active else equipped_primary_weapon
	var w := ContentRegistry.get_weapon(StringName(wid))
	if w != null:
		return w
	return ContentRegistry.get_weapon(&"arming_sword")


func get_offhand_shield() -> WeaponData:
	ContentRegistry.ensure_loaded()
	var pw := get_primary_weapon()
	if pw != null and (pw.hand_requirement >= 2 or not pw.offhand_compatible):
		return null
	var sid := run_equipped_offhand if run_active else equipped_offhand
	if sid == "":
		return null
	var w := ContentRegistry.get_weapon(StringName(sid))
	return w


func get_melee_weapon() -> WeaponData:
	return get_primary_weapon()


func get_melee_damage() -> int:
	var w := get_primary_weapon()
	var dmg := w.damage if w != null else 7
	var curves := get_attribute_curves()
	if curves != null and w != null and w.mass_class in [&"medium", &"heavy"]:
		dmg += curves.get_heavy_impact_bonus(player_strength)
	for m in get_active_modules():
		dmg += m.melee_damage_bonus
	return dmg


func get_medkit_heal_bonus() -> int:
	return 0


func get_xp_for_next_level() -> int:
	var curves := get_attribute_curves()
	return curves.get_xp_for_next_level(player_level) if curves != null else (40 + (player_level - 1) * 25)


func award_xp(amount: int, reason: String = "") -> Dictionary:
	if amount <= 0:
		return {"leveled_up": false}
	player_xp += amount
	var leveled := false
	while player_xp >= get_xp_for_next_level():
		player_xp -= get_xp_for_next_level()
		player_level += 1
		unspent_attribute_points += 1
		leveled = true
		level_up_available.emit(player_level, unspent_attribute_points)
		pending_notifications.append("Level %d reached! Choose Strength, Speed, or Stamina." % player_level)
	if reason != "" and leveled:
		record_discovery_note_silent(reason)
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"leveled_up": leveled, "level": player_level, "points": unspent_attribute_points}


func record_discovery_note_silent(txt: String) -> void:
	if txt != "" and not pending_notifications.has(txt):
		pending_notifications.append(txt)


func spend_attribute_point(attr_name: String) -> Dictionary:
	if unspent_attribute_points <= 0:
		return {"ok": false, "reason": "No unspent attribute points."}
	match attr_name:
		"strength":
			player_strength += 1
		"speed":
			player_speed += 1
		"stamina":
			player_stamina_attr += 1
		_:
			return {"ok": false, "reason": "Unknown attribute."}
	unspent_attribute_points -= 1
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "attr": attr_name, "level": player_level, "points_left": unspent_attribute_points}


func is_weapon_test_unlocked(weapon_id: String) -> bool:
	if weapon_id == "unarmed":
		return true
	if FeatureFlags.unlock_all_weapons_for_test():
		return ContentRegistry.get_weapon(StringName(weapon_id)) != null
	return crafted_items.has(weapon_id)


func is_protection_test_unlocked(prot_id: String) -> bool:
	if FeatureFlags.unlock_all_weapons_for_test():
		return ContentRegistry.get_protection(StringName(prot_id)) != null
	return owned_protection.has(prot_id)


func get_unlocked_arts_for_weapon(weapon_id: String) -> Array[String]:
	ContentRegistry.ensure_loaded()
	var w := ContentRegistry.get_weapon(StringName(weapon_id))
	if w == null:
		return ["unarmed_quick_jab", "unarmed_palm_strike", "unarmed_clinch", "unarmed_trip", "unarmed_disengage_step"]
	if FeatureFlags.unlock_all_weapon_arts_for_test():
		var all_ids: Array[String] = []
		for aid in w.available_art_ids:
			all_ids.append(String(aid))
		return all_ids
	var fam := String(w.weapon_family)
	var out: Array[String] = []
	for sid in w.starter_art_ids:
		out.append(String(sid))
	for uid in (unlocked_weapon_arts.get(fam, []) as Array):
		var su := String(uid)
		if not out.has(su) and w.available_art_ids.has(StringName(su)):
			out.append(su)
	if out.is_empty():
		for aid in w.available_art_ids:
			out.append(String(aid))
	return out


func record_weapon_mastery_use(weapon_id: String) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var w := ContentRegistry.get_weapon(StringName(weapon_id))
	if w == null:
		return {"unlocked": ""}
	var fam := String(w.weapon_family)
	var uses := int(weapon_art_mastery.get(fam, 0)) + 1
	weapon_art_mastery[fam] = uses
	var div := 2 if has_hq_project("armory_sparring_rack") else 1
	var fam_unlocked: Array = unlocked_weapon_arts.get(fam, []).duplicate()
	var newly_unlocked := ""
	for aid in w.available_art_ids:
		var sa := String(aid)
		if w.starter_art_ids.has(aid) or fam_unlocked.has(sa):
			continue
		var art := ContentRegistry.get_weapon_art(aid)
		if art == null or art.starter_unlocked:
			continue
		var req := maxi(1, ceili(float(art.mastery_unlock_uses) / float(div)))
		if uses >= req:
			fam_unlocked.append(sa)
			newly_unlocked = art.display_name
			unlocked_weapon_arts[fam] = fam_unlocked
			weapon_art_unlocked.emit(weapon_id, sa)
			pending_notifications.append("Weapon Art Learned: %s (%s)" % [art.display_name, w.display_name])
			break
	return {"unlocked": newly_unlocked, "uses": uses}


func equip_primary_weapon(weapon_id: String) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var w := ContentRegistry.get_weapon(StringName(weapon_id))
	if w == null or w.item_slot == &"offhand_shield":
		return {"ok": false, "reason": "Not a primary weapon."}
	if not is_weapon_test_unlocked(weapon_id):
		return {"ok": false, "reason": "Weapon not owned."}
	equipped_primary_weapon = weapon_id
	if run_active:
		run_equipped_primary_weapon = weapon_id
	if w.hand_requirement >= 2 or not w.offhand_compatible:
		equipped_offhand = ""
		if run_active:
			run_equipped_offhand = ""
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "weapon_id": weapon_id}


func equip_offhand_shield(shield_id: String) -> Dictionary:
	ContentRegistry.ensure_loaded()
	if shield_id == "":
		equipped_offhand = ""
		if run_active:
			run_equipped_offhand = ""
		campaign_changed.emit()
		SaveManager.save_campaign()
		return {"ok": true, "shield_id": ""}
	var pw := get_primary_weapon()
	if pw != null and (pw.hand_requirement >= 2 or not pw.offhand_compatible):
		return {"ok": false, "reason": "%s occupies both hands (offhand unavailable)." % pw.display_name}
	var sh := ContentRegistry.get_weapon(StringName(shield_id))
	if sh == null or sh.item_slot != &"offhand_shield" or not is_weapon_test_unlocked(shield_id):
		return {"ok": false, "reason": "Shield not owned or invalid."}
	equipped_offhand = shield_id
	if run_active:
		run_equipped_offhand = shield_id
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "shield_id": shield_id}


func equip_protection_item(prot_id: String) -> Dictionary:
	ContentRegistry.ensure_loaded()
	if not is_protection_test_unlocked(prot_id):
		return {"ok": false, "reason": "Protection gear not owned."}
	var pd := ContentRegistry.get_protection(StringName(prot_id))
	if pd == null:
		return {"ok": false, "reason": "Unknown protection item."}
	var slot_k := pd.get_normalized_slot()
	equipped_protection[slot_k] = prot_id
	if not equipped_armor_durability.has(slot_k) or String(equipped_armor_durability.get("_id_" + slot_k, "")) != prot_id:
		equipped_armor_durability[slot_k] = maxi(1, pd.max_durability)
		equipped_armor_durability["_id_" + slot_k] = prot_id
	if run_active:
		run_equipped_protection[slot_k] = prot_id
		run_armor_durability[slot_k] = int(equipped_armor_durability[slot_k])
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true}


func unequip_protection_slot(slot_name: String) -> void:
	var sk := "body" if slot_name == "torso" else slot_name
	equipped_protection[sk] = ""
	if run_active:
		run_equipped_protection[sk] = ""
	campaign_changed.emit()
	SaveManager.save_campaign()


func repair_armor_slot_at_hq(slot_name: String, free_setup: bool = false) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var sk := "body" if slot_name == "torso" else slot_name
	var pid := String(equipped_protection.get(sk, ""))
	if pid == "":
		return {"ok": false, "reason": "No armor equipped in %s slot." % sk}
	var pd := ContentRegistry.get_protection(StringName(pid))
	if pd == null:
		return {"ok": false, "reason": "Unknown armor piece."}
	var mx := maxi(1, pd.max_durability)
	var cur := int(equipped_armor_durability.get(sk, mx)) if equipped_armor_durability.has(sk) else mx
	if cur >= mx:
		return {"ok": false, "reason": "%s is already at full durability (%d/%d)." % [pd.display_name, cur, mx]}
	if not free_setup:
		var salv := int(secured_resources.get("mechanical_salvage", 0))
		if salv >= pd.repair_salvage_cost and pd.repair_salvage_cost > 0:
			secured_resources["mechanical_salvage"] = salv - pd.repair_salvage_cost
		elif campaign_credits >= pd.repair_credit_cost:
			campaign_credits -= pd.repair_credit_cost
		else:
			return {"ok": false, "reason": "Need %d Salvage or %d Cr to repair %s." % [pd.repair_salvage_cost, pd.repair_credit_cost, pd.display_name]}
	equipped_armor_durability[sk] = mx
	equipped_armor_durability["_id_" + sk] = pid
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "msg": "Repaired %s (%d -> %d/%d)." % [pd.display_name, cur, mx, mx]}


func repair_all_armor_at_hq(free_setup: bool = false) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var repaired_names: Array[String] = []
	for sk in ["head", "body", "hands", "feet"]:
		var r := repair_armor_slot_at_hq(sk, free_setup)
		if bool(r.get("ok", false)):
			repaired_names.append(String(r.get("msg", sk)))
	if repaired_names.is_empty():
		return {"ok": false, "reason": "All equipped armor is intact or resources insufficient."}
	return {"ok": true, "repaired": repaired_names}


func get_character_build_summary() -> Dictionary:
	ContentRegistry.ensure_loaded()
	var mod_map: Dictionary = {}
	for slot_name in ["head", "torso", "arm", "legs"]:
		var mid := String(equipped_modules.get(slot_name, ""))
		var m := ContentRegistry.get_module(StringName(mid)) if mid != "" else null
		mod_map[slot_name] = m.display_name if m != null else "(Empty)"

	var armor_slots := ProtectionResolver.get_player_armor_slots()
	var prot_map: Dictionary = {}
	for pslot in ["head", "body", "hands", "feet"]:
		var pid := String(equipped_protection.get(pslot, ""))
		var pd := ContentRegistry.get_protection(StringName(pid)) if pid != "" else null
		if pd != null and armor_slots.has(pslot):
			var sl_e: Dictionary = armor_slots[pslot]
			prot_map[pslot] = "%s (%d/%d)" % [pd.display_name, int(sl_e["durability"]), int(sl_e["max_durability"])]
		else:
			prot_map[pslot] = "Unarmored"

	var body_st := AnatomyState.from_dict(player_anatomy_dict) if not player_anatomy_dict.is_empty() else AnatomyState.create_from_definition(ContentRegistry.get_anatomy(&"anatomy_humanoid"))
	var body_summary := body_st.get_overall_body_status(ContentRegistry.get_anatomy(&"anatomy_humanoid"))

	var pw := get_primary_weapon()
	var sh := get_offhand_shield()
	var med := ContentRegistry.get_medical_item(&"field_medkit")
	var base_med: int = 24
	if med != null:
		for eff in med.effects:
			if eff != null and eff.effect_type == &"heal_actor":
				base_med = maxi(24, eff.amount * 3)
				break

	var curves := get_attribute_curves()
	var delay_pct := roundi((curves.get_action_delay_factor(player_speed) if curves != null else 1.0) * 100.0 + ProtectionResolver.get_total_armor_delay_pct() * 100.0)
	return {
		"body_status_label": String(body_summary.get("label", "Operational")),
		"body_status_tier": String(body_summary.get("tier", "operational")),
		"armor_weight": ProtectionResolver.get_total_armor_weight(),
		"armor_delay_pct": roundi(ProtectionResolver.get_total_armor_delay_pct() * 100.0),
		"armor_slots": armor_slots,
		"hq_max_hp": get_max_hp(),
		"next_run_max_hp": get_max_hp(),
		"max_stamina": get_max_stamina(),
		"strength": player_strength,
		"speed": player_speed,
		"stamina_attr": player_stamina_attr,
		"level": player_level,
		"xp": player_xp,
		"xp_next": get_xp_for_next_level(),
		"unspent_points": unspent_attribute_points,
		"action_delay_pct": delay_pct,
		"hp_parts": ["Base 100", "Stamina +%d" % maxi(0, (player_stamina_attr - 5) * 4)],
		"hq_melee_damage": get_melee_damage(),
		"next_run_melee_damage": get_melee_damage(),
		"melee_parts": ["%s %d" % [pw.display_name if pw != null else "Unarmed", pw.damage if pw != null else 7]],
		"melee_weapon_name": pw.display_name if pw != null else "Arming Sword",
		"weapon_family": String(pw.weapon_family) if pw != null else "sword",
		"offhand_name": sh.display_name if sh != null else ("Occupied (2H)" if (pw != null and pw.hand_requirement >= 2) else "(None)"),
		"next_run_medkit_heal": base_med,
		"mutation_name": "Conductive Graft" if has_mutation("conductive_graft") else "None Installed",
		"modules": mod_map,
		"protection": prot_map,
		"completed_projects": completed_headquarters_projects.duplicate(),
	}


func get_status_duration_reduction(status_id: String) -> int:
	var red := 0
	for m in get_active_modules():
		red += int(m.status_duration_reduction.get(status_id, 0))
	return red


func get_physical_melee_damage_taken_mod() -> int:
	var mod_val := 0
	for m in get_active_modules():
		mod_val += m.physical_melee_damage_taken_mod
	return mod_val


func get_electrical_damage_taken_mod() -> int:
	var mod_val := 0
	for m in get_active_modules():
		mod_val += m.electrical_damage_taken_mod
	return mod_val


func get_player_granted_tags() -> Array[StringName]:
	var tags: Array[StringName] = []
	if has_mutation("conductive_graft"):
		tags.append(&"conductive")
		tags.append(&"applies_charged_on_melee")
	for m in get_active_modules():
		for t in m.granted_tags:
			if not tags.has(t):
				tags.append(t)
	return tags


func has_mutation(mut_id: String) -> bool:
	return installed_mutation == mut_id


func secure_item(item_id: String, qty: int = 1) -> void:
	if qty <= 0:
		return
	ContentRegistry.ensure_loaded()
	if item_id in LEGACY_REMOVED_IDS:
		return
	if item_id == "credits":
		run_credits += qty
		campaign_changed.emit()
		return
	if item_id in ["field_medkit", "hemostatic_bandage", "armor_repair_kit", "smoke_canister", "spore_suppressant"]:
		var med := ContentRegistry.get_medical_item(StringName(item_id))
		var cap := med.stack_limit if med != null else 3
		run_consumables[item_id] = mini(cap, int(run_consumables.get(item_id, 0)) + qty)
		campaign_changed.emit()
		return
	var w_pick := ContentRegistry.get_weapon(StringName(item_id))
	if w_pick != null:
		if not crafted_items.has(item_id):
			crafted_items.append(item_id)
			run_discoveries.append(w_pick.display_name)
			pending_notifications.append("Acquired Weapon: %s" % w_pick.display_name)
		campaign_changed.emit()
		return
	var p_pick := ContentRegistry.get_protection(StringName(item_id))
	if p_pick != null:
		if not owned_protection.has(item_id):
			owned_protection.append(item_id)
			run_discoveries.append(p_pick.display_name)
			pending_notifications.append("Acquired Protection: %s" % p_pick.display_name)
		campaign_changed.emit()
		return

	var item := ContentRegistry.get_item(StringName(item_id))
	if item == null:
		return
	if item_id == "archive_tablet":
		if not archive_tablets.has("archive_tablet"):
			archive_tablets.append("archive_tablet")
			run_discoveries.append("Archive Tablet secured")
			pending_notifications.append("Archive Tablet ready to decipher in Library")
		sample_secured.emit(item_id, qty)
		campaign_changed.emit()
		return
	if item.category == &"sample":
		secured_samples[item_id] = int(secured_samples.get(item_id, 0)) + qty
		run_samples_gained[item_id] = int(run_samples_gained.get(item_id, 0)) + qty
		_ensure_specimen_entry(item_id)
		specimen_added.emit(item_id, int(secured_samples[item_id]))
		sample_secured.emit(item_id, qty)
	elif item.category == &"salvage" or item.category == &"resource":
		secured_resources[item_id] = int(secured_resources.get(item_id, 0)) + qty
		run_samples_gained[item_id] = int(run_samples_gained.get(item_id, 0)) + qty
		_ensure_specimen_entry(item_id)
		specimen_added.emit(item_id, int(secured_resources[item_id]))
		sample_secured.emit(item_id, qty)
	if run_active:
		record_pickup_for_order(item_id, qty)
	campaign_changed.emit()


func record_entity_discovered(def_id: String) -> void:
	if def_id != "" and not discovered_entities.has(def_id):
		discovered_entities.append(def_id)
		campaign_changed.emit()


func record_knowledge_note(note_id: String) -> void:
	if note_id != "" and not knowledge_notes.has(note_id):
		knowledge_notes.append(note_id)
		var note := ContentRegistry.get_knowledge(note_id)
		if not note.is_empty():
			run_discoveries.append(String(note.get("title", note_id)))
		campaign_changed.emit()


func record_room_visited(room_id: String) -> void:
	if room_id != "" and not run_rooms_visited.has(room_id):
		run_rooms_visited.append(room_id)


func complete_expedition(extracted: bool, player_died: bool = false) -> Dictionary:
	expeditions_completed += 1
	if not owned_modules.has("targeting_optic") and not unlocked_blueprints.has("targeting_optic_available"):
		unlocked_blueprints.append("targeting_optic_available")
		pending_notifications.append("HQ Armory: Targeting Optic module now in stock")

	var order_payout := 0
	var fo_name := "None"
	if run_field_order_id != "":
		var fo := ContentRegistry.get_field_order(StringName(run_field_order_id))
		fo_name = fo.display_name if fo != null else run_field_order_id
		if extracted and run_field_order_completed and fo != null:
			order_payout = fo.reward_credits

	var banked := 0
	var lost := 0
	var cargo_recovered: Array[String] = []
	var cargo_lost: Array[String] = []
	if extracted:
		banked = run_credits
		campaign_credits += banked + order_payout
		# Thrown weapon safely returns on extraction
		run_thrown_weapon_cell = Vector2i(-1, -1)
		run_thrown_weapon_id = ""
		for cid in run_consumables.keys():
			hq_consumable_stock[cid] = int(hq_consumable_stock.get(cid, 0)) + int(run_consumables[cid])
		# Persist armor durability wear across expedition boundaries (armor repairs remain separate from biological healing!)
		for pslot in ["head", "body", "hands", "feet"]:
			if run_armor_durability.has(pslot):
				equipped_armor_durability[pslot] = int(run_armor_durability[pslot])
		# Between-expedition biological injury recovery at HQ (Sec 5.2)
		if not player_anatomy_dict.is_empty():
			var rec_ratio := 0.95 if has_hq_project("hq_medical_recovery") else 0.65
			var bst := AnatomyState.from_dict(player_anatomy_dict)
			var rec_res := bst.recover_between_expeditions(rec_ratio)
			player_anatomy_dict = bst.to_dict()
			if int(rec_res.get("regions_recovered", 0)) > 0:
				pending_notifications.append("HQ Recovery: Bodily injuries healed naturally (%s)." % ("Medical Bay active" if has_hq_project("hq_medical_recovery") else "Rest cycle"))
		# Transfer carried/dragged expedition cargo to HQ Recovery Bay
		for pslot in ["head", "body", "hands", "feet"]:
			if run_armor_durability.has(pslot):
				equipped_armor_durability[pslot] = int(run_armor_durability[pslot])
		# Stabilize acute bleeding on extraction/rescue while preserving non-lethal recovery semantics
		if not player_anatomy_dict.is_empty():
			var bst_d := AnatomyState.from_dict(player_anatomy_dict)
			bst_d.recover_between_expeditions(0.85)
			player_anatomy_dict = bst_d.to_dict()
		for c_entry: Dictionary in [run_carried_cargo, run_dragged_remains]:
			if not c_entry.is_empty():
				hq_pending_recovery.append(c_entry.duplicate(true))
				cargo_recovered.append(String(c_entry.get("display_name", c_entry.get("species_id", "Cargo"))))
	else:
		lost = run_credits
		# On death, consumables and unsecured cargo are lost; owned weapons & sealed samples remain safe
		run_thrown_weapon_cell = Vector2i(-1, -1)
		run_thrown_weapon_id = ""
		for pslot in ["head", "body", "hands", "feet"]:
			if run_armor_durability.has(pslot):
				equipped_armor_durability[pslot] = int(run_armor_durability[pslot])
		# Stabilize acute bleeding on extraction/rescue while preserving non-lethal recovery semantics
		if not player_anatomy_dict.is_empty():
			var bst_d := AnatomyState.from_dict(player_anatomy_dict)
			bst_d.recover_between_expeditions(0.85)
			player_anatomy_dict = bst_d.to_dict()
		for c_entry: Dictionary in [run_carried_cargo, run_dragged_remains]:
			if not c_entry.is_empty():
				cargo_lost.append(String(c_entry.get("display_name", c_entry.get("species_id", "Cargo"))))

	var world_adv_summary: Dictionary = {}
	if not extracted and player_died and persistent_world_enabled:
		var death_stamp := "%s:%d" % [campaign_id, expedition_index]
		if last_death_world_stamp != death_stamp:
			last_death_world_stamp = death_stamp
			var world := WorldPersistenceService.ensure_initialized()
			world["active_room_ids"] = []
			var adv := EcosystemSimulationService.advance_world_days(30, "player_death")
			world_adv_summary = adv.get("summary", {})

	var inc_id := String(run_manifest.get("incident_id", "incident_routine_operations"))
	var inc_res := ContentRegistry.get_incident(StringName(inc_id))
	var inc_name := inc_res.display_name if inc_res != null else "Routine Operations"
	var topo_id := String(run_manifest.get("topology_id", "topology_split_branch"))
	var topo_name := String(run_manifest.get("topology_name", "Split Branch"))
	var run_num := expedition_index + 1

	last_run_summary = {
		"outcome": "extracted" if extracted else "died",
		"expedition_number": run_num,
		"run_seed": int(run_manifest.get("run_seed", 0)),
		"generation_version": int(run_manifest.get("generation_version", RunGenerationService.GENERATION_VERSION)),
		"topology_id": topo_id,
		"topology_name": topo_name,
		"selected_branch": run_selected_branch if run_selected_branch != "" else "Standard Corridor",
		"boss_arena_variant_id": String(run_manifest.get("boss_arena_variant_id", "arena_conduit_floor")),
		"incident_id": inc_id,
		"incident_name": inc_name,
		"field_order_id": run_field_order_id,
		"field_order_name": fo_name,
		"field_order_completed": run_field_order_completed,
		"field_order_payout": order_payout,
		"rooms_visited": run_rooms_visited.duplicate(),
		"total_rooms_in_run": (run_manifest.get("room_sequence", []) as Array).size(),
		"optional_rooms_entered": run_optional_rooms_entered.duplicate(),
		"enemies_defeated": run_enemies_defeated,
		"defeated_by_archetype": run_defeated_by_archetype.duplicate(true),
		"boss_defeated": run_boss_defeated,
		"samples_secured": run_samples_gained.duplicate(),
		"cargo_recovered": cargo_recovered,
		"cargo_lost": cargo_lost,
		"credits_banked": banked,
		"credits_lost": lost,
		"discoveries": run_discoveries.duplicate(),
		"highlights": run_highlights.duplicate(),
		"telemetry": run_telemetry.duplicate(),
		"world_advance_summary": world_adv_summary,
	}

	# Record anti-repeat signature (last 3) & Expedition Archive entry (last 10)
	if not run_manifest.is_empty():
		recent_manifest_signatures.append({
			"topology_id": topo_id,
			"incident_id": inc_id,
			"primary_optional_role": String(run_manifest.get("primary_optional_role", "")),
			"boss_arena_template_id": String(run_manifest.get("boss_arena_template_id", "")),
			"field_order_id": run_field_order_id,
		})
		while recent_manifest_signatures.size() > 3:
			recent_manifest_signatures.remove_at(0)

	expedition_archive.push_front(last_run_summary.duplicate(true))
	while expedition_archive.size() > 10:
		expedition_archive.pop_back()
	expedition_archive_updated.emit()

	expedition_index += 1
	_mark_tutorial_silent("tut_extract")
	reset_transient_run()
	campaign_changed.emit()
	SaveManager.save_campaign()
	return last_run_summary


# === v0.6 BRIEFING, FIELD ORDERS & ARCHIVE HELPERS ===

func prepare_expedition_briefing(force_regen: bool = false) -> Dictionary:
	ContentRegistry.ensure_loaded()
	if not force_regen and not staged_manifest.is_empty() and int(staged_manifest.get("expedition_index", -1)) == expedition_index:
		if fixed_debug_seed < 0 or int(staged_manifest.get("run_seed", -1)) == fixed_debug_seed:
			return staged_manifest
	staged_manifest = RunGenerationService.generate_manifest(
		campaign_id,
		expedition_index,
		recent_manifest_signatures,
		fixed_debug_seed,
		String(staged_manifest.get("field_order_id", ""))
	)
	return staged_manifest


func select_briefing_field_order(order_id: String) -> Dictionary:
	if staged_manifest.is_empty():
		prepare_expedition_briefing()
	if order_id == "":
		staged_manifest["field_order_id"] = ""
		campaign_changed.emit()
		return {"ok": true, "order_id": ""}
	var offered: Array = staged_manifest.get("offered_order_ids", [])
	if not offered.has(order_id):
		return {"ok": false, "reason": "Field Order not in current briefing offers."}
	staged_manifest["field_order_id"] = order_id
	campaign_changed.emit()
	return {"ok": true, "order_id": order_id}


func record_pickup_for_order(item_id: String, qty: int) -> void:
	if not run_active or qty <= 0:
		return
	run_item_pickups[item_id] = int(run_item_pickups.get(item_id, 0)) + qty
	if run_field_order_id == "" or run_field_order_completed:
		return
	var fo := ContentRegistry.get_field_order(StringName(run_field_order_id))
	if fo == null:
		return
	if fo.objective_type == &"collect_items":
		var bio_total := int(run_item_pickups.get("fungal_tissue", 0)) + int(run_item_pickups.get("spore_sac", 0)) + int(run_item_pickups.get("dense_tissue", 0))
		run_field_order_progress = mini(fo.target_count, bio_total)
		var done := bio_total >= fo.target_count
		field_order_progress_changed.emit(run_field_order_id, run_field_order_progress, fo.target_count, done)
		if done:
			_complete_active_field_order(fo)
	elif fo.objective_type == &"collect_pair":
		var dp := mini(2, int(run_item_pickups.get("drone_processor", 0)))
		var ms := mini(3, int(run_item_pickups.get("mechanical_salvage", 0)))
		run_field_order_progress = dp + ms
		var done := dp >= 2 and ms >= 3
		field_order_progress_changed.emit(run_field_order_id, run_field_order_progress, 5, done)
		if done:
			_complete_active_field_order(fo)


func record_interaction_for_order(entity_id: String, def_id: String, verb: String, room_role: String) -> void:
	if not run_active or run_field_order_id == "" or run_field_order_completed:
		return
	var fo := ContentRegistry.get_field_order(StringName(run_field_order_id))
	if fo == null:
		return
	var matched := false
	match fo.objective_type:
		&"activate_devices":
			if def_id == "relay_console" and verb == "enable" and not run_field_order_device_ids.has(entity_id):
				run_field_order_device_ids.append(entity_id)
				matched = true
		&"disable_sources":
			if def_id == "spore_vent" and verb == "disable" and not run_field_order_device_ids.has(entity_id):
				run_field_order_device_ids.append(entity_id)
				matched = true
		&"search_room_container":
			if room_role == String(fo.target_room_role) and def_id == String(fo.required_device_id) and verb == "search" and not run_field_order_device_ids.has(entity_id):
				run_field_order_device_ids.append(entity_id)
				matched = true
		&"search_terminals":
			if def_id in ["security_console", "research_terminal", "intake_terminal", "archive_desk"] and verb in ["search", "read"] and not run_field_order_device_ids.has(entity_id):
				run_field_order_device_ids.append(entity_id)
				matched = true
	if matched:
		run_field_order_progress = run_field_order_device_ids.size()
		var done := run_field_order_progress >= fo.target_count
		field_order_progress_changed.emit(run_field_order_id, run_field_order_progress, fo.target_count, done)
		if done:
			_complete_active_field_order(fo)


func get_total_samples() -> int:
	var total := 0
	for v in secured_samples.values():
		total += int(v)
	return total


func _mark_tutorial_silent(step_id: String) -> void:
	if step_id != "" and not tutorial_steps_completed.has(step_id):
		tutorial_steps_completed.append(step_id)


func is_tutorial_step_done(step_id: String) -> bool:
	return tutorial_steps_completed.has(step_id)


func complete_tutorial_step(step_id: String) -> void:
	if step_id == "" or tutorial_steps_completed.has(step_id):
		return
	tutorial_steps_completed.append(step_id)
	SaveManager.save_campaign()


func process_hq_recovery_item(index: int) -> Dictionary:
	if index < 0 or index >= hq_pending_recovery.size():
		return {"ok": false, "reason": "No cargo item at slot."}
	var item: Dictionary = hq_pending_recovery[index]
	hq_pending_recovery.remove_at(index)
	var kind := String(item.get("cargo_kind", "remains"))
	var sp_id := String(item.get("species_id", ""))
	var dname := String(item.get("display_name", sp_id))
	var gained: Array[String] = []

	if kind == "live_capture":
		var rec: Dictionary = captured_live_specimens.get(sp_id, {"count": 0, "observation_granted": false})
		rec["count"] = int(rec.get("count", 0)) + 1
		var cp := ContentRegistry.get_capture_profile(StringName("capture_" + sp_id))
		if cp != null and not bool(rec.get("observation_granted", false)):
			rec["observation_granted"] = true
			if cp.live_observation_id != "" and not discovered_observations.has(cp.live_observation_id):
				discovered_observations.append(cp.live_observation_id)
				gained.append("Live Observation: %s" % cp.live_specimen_title)
		captured_live_specimens[sp_id] = rec
		live_specimen_secured.emit(sp_id)
		hq_recovery_history.append({"kind": "live_capture", "species_id": sp_id, "name": dname})
	else:
		var outputs: Array = item.get("whole_outputs", [])
		for out_entry in outputs:
			var iid := String(out_entry.get("item_id", ""))
			var qty := int(out_entry.get("qty", 1))
			if iid != "":
				secure_item(iid, qty)
				gained.append("%dx %s" % [qty, iid.replace("_", " ").capitalize()])
		hq_recovery_history.append({"kind": "whole_remains", "species_id": sp_id, "name": dname, "outputs": outputs})

	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "name": dname, "gained": gained}


func _complete_active_field_order(fo: FieldOrderData) -> void:
	if run_field_order_completed:
		return
	run_field_order_completed = true
	field_order_completed.emit(String(fo.id))
	record_highlight("Completed Field Order: %s (+%d Cr on extraction)" % [fo.display_name, fo.reward_credits])


func record_highlight(text: String) -> void:
	if text != "" and not run_highlights.has(text) and run_highlights.size() < 5:
		run_highlights.append(text)


func record_enemy_defeated(archetype_id: String) -> void:
	run_enemies_defeated += 1
	if archetype_id != "":
		run_defeated_by_archetype[archetype_id] = int(run_defeated_by_archetype.get(archetype_id, 0)) + 1


func get_field_order_status_text() -> String:
	if run_field_order_id == "":
		return "Field Order: None Active"
	var fo := ContentRegistry.get_field_order(StringName(run_field_order_id))
	if fo == null:
		return "Field Order: Active"
	if run_field_order_completed:
		return "%s: COMPLETE — Extract to receive payout (+%d Cr)" % [fo.display_name, fo.reward_credits]
	var target := fo.target_count
	if fo.objective_type == &"collect_pair":
		target = 5
	return "%s: %d/%d" % [fo.display_name, run_field_order_progress, target]


# --- Weapon / Protection / Anatomy Helpers ---

func repair_player_anatomy_at_hq() -> Dictionary:
	var had_conds := not (player_anatomy_dict.get("active_conditions", []) as Array).is_empty()
	if not player_anatomy_dict.is_empty():
		var st := AnatomyState.from_dict(player_anatomy_dict)
		st.repair_all_conditions()
		player_anatomy_dict = st.to_dict()
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "repaired": had_conds}


func buy_hq_protection(prot_id: String) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var pd := ContentRegistry.get_protection(StringName(prot_id))
	if pd == null or owned_protection.has(prot_id) or campaign_credits < pd.credit_price:
		return {"ok": false, "reason": "Cannot acquire protection gear."}
	campaign_credits -= pd.credit_price
	owned_protection.append(prot_id)
	equip_protection_item(prot_id)
	return {"ok": true, "msg": "Equipped %s." % pd.display_name}


func record_enemy_anatomy_discovery(species_id: String, tier: String) -> void:
	if species_id == "":
		return
	var order := {"uninspected": 0, "observed": 1, "characterized": 2, "studied": 3}
	var cur := int(order.get(String(discovered_enemy_anatomy.get(species_id, "uninspected")), 0))
	var nxt := int(order.get(tier, 1))
	if nxt > cur:
		discovered_enemy_anatomy[species_id] = tier
		award_xp(6 if nxt == 1 else 10, "Anatomical discovery: %s" % species_id.replace("_", " ").capitalize())


# --- Specimen Knowledge, Equipment & v0.3 Research Service ---

func _ensure_specimen_entry(item_id: String) -> void:
	if item_id == "" or specimen_knowledge.has(item_id):
		return
	specimen_knowledge[item_id] = {
		"state": "collected",
		"known_properties": [],
	}


func get_specimen_stage(item_id: String) -> String:
	if specimen_knowledge.has(item_id):
		return String(specimen_knowledge[item_id].get("state", "collected"))
	if get_secured_quantity(item_id) > 0 or archive_tablets.has(item_id):
		return "collected"
	return "unknown"


func get_specimen_known_properties(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if not specimen_knowledge.has(item_id):
		return out
	for p in specimen_knowledge[item_id].get("known_properties", []):
		out.append(String(p))
	return out


func get_secured_quantity(item_id: String) -> int:
	if secured_samples.has(item_id):
		return int(secured_samples.get(item_id, 0))
	return int(secured_resources.get(item_id, 0))


func has_lab_equipment(eq_id: String) -> bool:
	return unlocked_lab_equipment.has(eq_id)


func has_protocol(proto_id: String) -> bool:
	return unlocked_protocols.has(proto_id)


func survey_specimen(item_id: String) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var item := ContentRegistry.get_item(StringName(item_id))
	if item == null:
		return {"ok": false, "reason": "Unknown specimen."}
	if get_specimen_stage(item_id) == "unknown":
		return {"ok": false, "reason": "Specimen not yet collected."}
	_ensure_specimen_entry(item_id)
	var entry: Dictionary = specimen_knowledge[item_id]
	var cur_state := String(entry.get("state", "collected"))
	if cur_state == "surveyed" or cur_state == "characterized":
		return {"ok": true, "already_done": true, "revealed": get_specimen_known_properties(item_id)}

	var known: Array = entry.get("known_properties", [])
	var newly_revealed: Array[String] = []
	for t in item.known_after_survey:
		var ts := String(t)
		if not known.has(ts):
			known.append(ts)
			newly_revealed.append(ts)
	entry["known_properties"] = known
	entry["state"] = "surveyed"
	specimen_surveyed.emit(item_id)
	evaluate_lab_unlocks()
	notebook_entry_added.emit("survey_" + item_id)
	_mark_tutorial_silent("tut_hq_survey_analyze")
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "already_done": false, "revealed": newly_revealed}


func characterize_specimen(item_id: String) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var item := ContentRegistry.get_item(StringName(item_id))
	if item == null:
		return {"ok": false, "reason": "Unknown specimen."}
	var stage := get_specimen_stage(item_id)
	if stage == "unknown" or stage == "collected":
		return {"ok": false, "reason": "Perform Survey first."}
	if stage == "characterized":
		return {"ok": true, "already_done": true, "revealed": get_specimen_known_properties(item_id)}
	if not has_lab_equipment("basic_analyzer"):
		return {"ok": false, "reason": "Basic Analyzer required."}

	var entry: Dictionary = specimen_knowledge[item_id]
	var known: Array = entry.get("known_properties", [])
	var newly_revealed: Array[String] = []
	for t in item.known_after_characterization:
		var ts := String(t)
		if not known.has(ts):
			known.append(ts)
			newly_revealed.append(ts)
	entry["known_properties"] = known
	entry["state"] = "characterized"
	specimen_characterized.emit(item_id, newly_revealed)
	evaluate_lab_unlocks()
	notebook_entry_added.emit("char_" + item_id)
	_mark_tutorial_silent("tut_hq_survey_analyze")
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "already_done": false, "revealed": newly_revealed}


func evaluate_lab_unlocks() -> void:
	ContentRegistry.ensure_loaded()
	for eq: LaboratoryEquipmentData in ContentRegistry.get_all_lab_equipment():
		var eq_id := String(eq.id)
		if eq.starting_unlocked:
			if not unlocked_lab_equipment.has(eq_id):
				unlocked_lab_equipment.append(eq_id)
			for pid in eq.supported_protocol_ids:
				var ps := String(pid)
				if not unlocked_protocols.has(ps):
					unlocked_protocols.append(ps)
			continue

		if unlocked_lab_equipment.has(eq_id):
			for pid in eq.supported_protocol_ids:
				var ps := String(pid)
				if not unlocked_protocols.has(ps):
					unlocked_protocols.append(ps)
			continue

		if eq.unlocked_by_specimen_id == &"":
			continue
		if not _stage_meets(get_specimen_stage(String(eq.unlocked_by_specimen_id)), String(eq.unlocked_by_stage)):
			continue
		if eq.unlocked_by_secondary_specimen_id != &"" and not _stage_meets(get_specimen_stage(String(eq.unlocked_by_secondary_specimen_id)), String(eq.unlocked_by_stage)):
			continue

		unlocked_lab_equipment.append(eq_id)
		lab_equipment_unlocked.emit(eq_id)
		pending_notifications.append("Lab Equipment unlocked: %s" % eq.display_name)
		for pid in eq.supported_protocol_ids:
			var ps := String(pid)
			if not unlocked_protocols.has(ps):
				unlocked_protocols.append(ps)
				protocol_unlocked.emit(ps)
				var pr := ContentRegistry.get_protocol(pid)
				if pr != null:
					pending_notifications.append("Lab Protocol unlocked: %s" % pr.display_name)


static func _stage_meets(actual: String, required: String) -> bool:
	var rank := {"unknown": 0, "collected": 1, "surveyed": 2, "characterized": 3}
	return int(rank.get(actual, 0)) >= int(rank.get(required, 2))


# --- Experimentation Service (v0.3 + v0.2 compatible) ---

func evaluate_experiment_v3(id_a: String, qty_a: int, id_b: String, qty_b: int, protocol_id: String = "standard_assay") -> Dictionary:
	return ExperimentResolver.evaluate(id_a, qty_a, id_b, qty_b, StringName(protocol_id), self)


func commit_experiment_v3(id_a: String, qty_a: int, id_b: String, qty_b: int, protocol_id: String = "standard_assay") -> Dictionary:
	var eval := evaluate_experiment_v3(id_a, qty_a, id_b, qty_b, protocol_id)
	var outcome := String(eval.get("outcome", "INVALID"))

	if outcome == "INVALID" or outcome == "ALREADY_KNOWN":
		return eval

	var norm_key := String(eval.get("key", ""))
	if outcome == "OBSERVATION" or outcome == "NO_STABLE_RESULT":
		var msg := String(eval.get("message", "No stable result recorded. Samples returned."))
		_record_history_entry(norm_key, id_a, qty_a, id_b, qty_b, protocol_id, outcome, msg)
		_record_tested_pairing(id_a, id_b, msg)
		if outcome == "OBSERVATION":
			var oid := String(eval.get("observation_id", ""))
			if oid != "" and not discovered_observations.has(oid):
				discovered_observations.append(oid)
				experiment_observed.emit(oid)
				notebook_entry_added.emit(oid)
		campaign_changed.emit()
		SaveManager.save_campaign()
		return eval

	if outcome != "DISCOVERY":
		return eval

	# Atomic transaction validation before any mutation
	var rule: ExperimentRuleData = eval["rule"]
	var rid := String(rule.id)
	if unlocked_recipes.has(rid):
		return {
			"outcome": "ALREADY_KNOWN",
			"status": "already_discovered",
			"rule": rule,
			"recipe": rule,
			"message": "This result is already in the Research Notebook.",
		}
	if rule.consume_inputs_on_success:
		for req_id in rule.inputs.keys():
			var need := int(rule.inputs[req_id])
			if get_secured_quantity(String(req_id)) < need:
				return {"outcome": "INVALID", "status": "insufficient", "message": "Not enough secured material."}

	# Apply input consumption + discovery unlock atomically
	var consumed: Dictionary = {}
	if rule.consume_inputs_on_success:
		for req_id in rule.inputs.keys():
			var need := int(rule.inputs[req_id])
			_consume_secured_item(String(req_id), need)
			consumed[String(req_id)] = need

	unlocked_recipes.append(rid)
	_record_history_entry(norm_key, id_a, qty_a, id_b, qty_b, protocol_id, "DISCOVERY", rule.display_name, rid)
	_record_tested_pairing(id_a, id_b, rule.display_name)

	var unlock_id := String(rule.result_unlock_id)
	if rule.result_type == &"mutation":
		if not unlocked_mutations.has(unlock_id):
			unlocked_mutations.append(unlock_id)
	elif rule.result_type == &"blueprint":
		if not unlocked_blueprints.has(unlock_id):
			unlocked_blueprints.append(unlock_id)
			blueprint_unlocked.emit(unlock_id)
	elif rule.result_type == &"module":
		if not owned_modules.has(unlock_id):
			owned_modules.append(unlock_id)
	elif rule.result_type == &"protocol":
		if not unlocked_protocols.has(unlock_id):
			unlocked_protocols.append(unlock_id)
			protocol_unlocked.emit(unlock_id)

	if rule.unlock_notification != "":
		pending_notifications.append(rule.unlock_notification)
	experiment_committed.emit(rid, consumed)
	research_discovered.emit(rid)
	discovery_unlocked.emit(unlock_id)
	notebook_entry_added.emit(rid)
	_mark_tutorial_silent("tut_hq_invention")
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {
		"outcome": "DISCOVERY",
		"status": "unlocked",
		"rule": rule,
		"recipe": rule,
		"unlock_id": unlock_id,
		"consumed": consumed,
		"message": rule.discovery_message,
	}


func _consume_secured_item(item_id: String, qty: int) -> void:
	if qty <= 0:
		return
	if secured_samples.has(item_id):
		var left := maxi(0, int(secured_samples.get(item_id, 0)) - qty)
		if left <= 0:
			secured_samples.erase(item_id)
		else:
			secured_samples[item_id] = left
		return
	if secured_resources.has(item_id):
		var left := maxi(0, int(secured_resources.get(item_id, 0)) - qty)
		if left <= 0:
			secured_resources.erase(item_id)
		else:
			secured_resources[item_id] = left


func _record_history_entry(norm_key: String, id_a: String, qty_a: int, id_b: String, qty_b: int, protocol_id: String, outcome: String, result_text: String, rule_id: String = "") -> void:
	if norm_key == "":
		norm_key = ExperimentResolver.normalize_key(ExperimentResolver.build_inputs_map(id_a, qty_a, id_b, qty_b), StringName(protocol_id))
	for entry in experiment_history:
		if String(entry.get("key", "")) == norm_key:
			# Update observation note while preserving original discovery history
			if String(entry.get("outcome", "")) != "DISCOVERY":
				entry["outcome"] = outcome
				entry["result"] = result_text
				if rule_id != "":
					entry["rule_id"] = rule_id
			return
	experiment_history.append({
		"key": norm_key,
		"a": id_a,
		"qty_a": qty_a,
		"b": id_b,
		"qty_b": qty_b,
		"protocol": protocol_id,
		"outcome": outcome,
		"result": result_text,
		"rule_id": rule_id,
		"run_index": expeditions_completed,
	})
	notebook_entry_added.emit(norm_key)


func evaluate_experiment(id_a: String, id_b: String) -> Dictionary:
	return evaluate_experiment_v3(id_a, 1, id_b, 1, "standard_assay")


func confirm_experiment(id_a: String, id_b: String) -> Dictionary:
	return commit_experiment_v3(id_a, 1, id_b, 1, "standard_assay")


func _record_tested_pairing(id_a: String, id_b: String, result_text: String) -> void:
	var pair := [id_a, id_b]
	pair.sort()
	for entry in tested_pairings:
		if entry.get("a") == pair[0] and entry.get("b") == pair[1]:
			entry["result"] = result_text
			return
	tested_pairings.append({"a": pair[0], "b": pair[1], "result": result_text})


func install_mutation(mut_id: String) -> bool:
	if not unlocked_mutations.has(mut_id):
		return false
	installed_mutation = mut_id
	campaign_changed.emit()
	SaveManager.save_campaign()
	return true


func equip_module_to_slot(mod_id: String, target_slot: String) -> bool:
	if mod_id == "" or not owned_modules.has(mod_id):
		return false
	var mod := ContentRegistry.get_module(StringName(mod_id))
	if mod == null or String(mod.slot) != target_slot:
		return false
	if not equipped_modules.has(target_slot):
		return false
	equipped_modules[target_slot] = mod_id
	_mark_tutorial_silent("tut_hq_unlocks")
	campaign_changed.emit()
	SaveManager.save_campaign()
	return true


func equip_module(mod_id: String) -> bool:
	if mod_id == "":
		return false
	var mod := ContentRegistry.get_module(StringName(mod_id))
	if mod == null:
		return false
	return equip_module_to_slot(mod_id, String(mod.slot))


func unequip_module_slot(slot: String) -> bool:
	if not equipped_modules.has(slot):
		return false
	equipped_modules[slot] = ""
	campaign_changed.emit()
	SaveManager.save_campaign()
	return true


func is_blueprint_unlocked(bp_id: String) -> bool:
	if bp_id == "":
		return true
	if unlocked_blueprints.has(bp_id):
		return true
	# Backward-compatible check for legacy v0.2 saves storing recipe ID without blueprint entry
	if bp_id == "resonance_implement" and unlocked_recipes.has("recipe_resonance_implement"):
		return true
	if bp_id == "reinforced_armature" and unlocked_recipes.has("recipe_reinforced_armature"):
		return true
	return false


func get_crafting_status(craft_id: String) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var cr := ContentRegistry.get_crafting_recipe(StringName(craft_id))
	if cr == null:
		return {"ok": false, "reason": "Unknown crafting recipe."}
	if cr.required_blueprint_id != &"" and not is_blueprint_unlocked(String(cr.required_blueprint_id)):
		return {"ok": false, "reason": "Blueprint not yet discovered."}
	if cr.required_equipment_id != &"" and not has_lab_equipment(String(cr.required_equipment_id)):
		return {"ok": false, "reason": "This laboratory method has not been developed."}
	if cr.required_project_id != &"" and not has_hq_project(String(cr.required_project_id)):
		var prj := ContentRegistry.get_hq_project(cr.required_project_id)
		var pname := prj.display_name if prj != null else String(cr.required_project_id)
		return {"ok": false, "reason": "Requires project: %s." % pname}
	if cr.requires_crafted_item != &"" and not crafted_items.has(String(cr.requires_crafted_item)):
		return {"ok": false, "reason": "Requires firearm ownership first."}
	var out_id := String(cr.output_id)
	if cr.output_kind == &"weapon" and crafted_items.has(out_id):
		return {"ok": false, "reason": "Already crafted."}
	if cr.output_kind == &"module" and owned_modules.has(out_id):
		return {"ok": false, "reason": "Already owned."}
	if cr.output_kind == &"consumable" and cr.max_owned > 0:
		var cur_st := int(hq_consumable_stock.get(out_id, 0))
		if cur_st + cr.output_quantity > cr.max_owned:
			return {"ok": false, "reason": "HQ stock full (%d/%d)." % [cur_st, cr.max_owned]}
	for in_id in cr.inputs.keys():
		var need := int(cr.inputs[in_id])
		if get_secured_quantity(String(in_id)) < need:
			return {"ok": false, "reason": "Insufficient materials."}
	if campaign_credits < cr.credit_cost:
		return {"ok": false, "reason": "Insufficient banked credits."}
	return {"ok": true, "recipe": cr}


func can_craft_recipe(craft_id: String) -> bool:
	return bool(get_crafting_status(craft_id).get("ok", false))


func craft_recipe(craft_id: String) -> Dictionary:
	var st := get_crafting_status(craft_id)
	if not bool(st.get("ok", false)):
		return {"ok": false, "reason": String(st.get("reason", "Cannot craft."))}
	var cr: CraftingRecipeData = st["recipe"]
	# Double-validate all inputs & credits before mutating (atomic commit)
	for in_id in cr.inputs.keys():
		if get_secured_quantity(String(in_id)) < int(cr.inputs[in_id]):
			return {"ok": false, "reason": "Insufficient materials."}
	if campaign_credits < cr.credit_cost:
		return {"ok": false, "reason": "Insufficient banked credits."}

	for in_id in cr.inputs.keys():
		_consume_secured_item(String(in_id), int(cr.inputs[in_id]))
	campaign_credits -= cr.credit_cost

	var out_id := String(cr.output_id)
	if cr.output_kind == &"weapon":
		if not crafted_items.has(out_id):
			crafted_items.append(out_id)
	elif cr.output_kind == &"module":
		if not owned_modules.has(out_id):
			owned_modules.append(out_id)
	elif cr.output_kind == &"consumable":
		hq_consumable_stock[out_id] = int(hq_consumable_stock.get(out_id, 0)) + cr.output_quantity

	crafted_counts[out_id] = int(crafted_counts.get(out_id, 0)) + cr.output_quantity
	craft_completed.emit(out_id, cr.output_quantity)
	pending_notifications.append("Manufactured: %s" % cr.display_name)
	_mark_tutorial_silent("tut_hq_invention")
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "output_id": out_id, "quantity": cr.output_quantity, "message": "Manufacturing complete."}


func equip_melee(item_id: String) -> bool:
	return bool(equip_primary_weapon(item_id).get("ok", false))


# === v0.5 HQ PROJECTS, PRESETS & READINESS ===

func has_hq_project(project_id: String) -> bool:
	return completed_headquarters_projects.has(project_id)


func get_hq_project_status(project_id: String) -> Dictionary:
	ContentRegistry.ensure_loaded()
	var prj := ContentRegistry.get_hq_project(StringName(project_id))
	if prj == null:
		return {"ok": false, "reason": "Unknown headquarters project."}
	if has_hq_project(project_id):
		return {"ok": false, "reason": "Project already completed."}
	for pre_pid in prj.prerequisite_project_ids:
		if not has_hq_project(String(pre_pid)):
			var pre := ContentRegistry.get_hq_project(pre_pid)
			var pre_name := pre.display_name if pre != null else String(pre_pid)
			return {"ok": false, "reason": "Requires project: %s." % pre_name}
	for res_id in prj.prerequisite_research_ids:
		var rstr := String(res_id)
		if not unlocked_recipes.has(rstr):
			return {"ok": false, "reason": "Requires laboratory research: %s." % rstr}
	if prj.prerequisite_min_expeditions > 0 and expeditions_completed < prj.prerequisite_min_expeditions:
		return {"ok": false, "reason": "Complete at least %d expedition(s) first." % prj.prerequisite_min_expeditions}
	if prj.prerequisite_tablet_deciphered and not deciphered_tablets.has("archive_tablet"):
		return {"ok": false, "reason": "Decipher the Archive Tablet in the Library first."}
	if prj.prerequisite_requires_shotgun_or_2_modules and not crafted_items.has("breach_shotgun") and owned_modules.size() < 2:
		return {"ok": false, "reason": "Requires Breach Shotgun or 2 owned modules."}
	if prj.prerequisite_requires_mechanical_study:
		var mech_ok := (
			unlocked_recipes.has("recipe_reinforced_armature")
			or unlocked_recipes.has("recipe_resonance_implement")
			or unlocked_recipes.has("recipe_bioelectric_interface")
			or String(specimen_knowledge.get("drone_processor", {}).get("state", "")) in ["surveyed", "characterized"]
			or String(specimen_knowledge.get("mechanical_salvage", {}).get("state", "")) in ["surveyed", "characterized"]
		)
		if not mech_ok:
			return {"ok": false, "reason": "Requires mechanical specimen study in the Laboratory."}
	if prj.prerequisite_requires_medkit_known:
		var med_ok := expeditions_completed >= 1 or int(run_telemetry.get("medkits_used", 0)) >= 1 or int(hq_consumable_stock.get("field_medkit", 0)) >= 1 or unlocked_recipes.has("recipe_spore_filtration")
		if not med_ok:
			return {"ok": false, "reason": "Requires Field Medkit experience or expedition record."}
	if campaign_credits < prj.credit_cost:
		return {"ok": false, "reason": "Insufficient banked credits (%d/%d)." % [campaign_credits, prj.credit_cost]}
	for req_id in prj.material_costs.keys():
		var need := int(prj.material_costs[req_id])
		if get_secured_quantity(String(req_id)) < need:
			var it := ContentRegistry.get_item(StringName(req_id))
			var iname := it.display_name if it != null else String(req_id)
			return {"ok": false, "reason": "Requires %d x %s." % [need, iname]}
	return {"ok": true, "project": prj}


func can_purchase_hq_project(project_id: String) -> bool:
	return bool(get_hq_project_status(project_id).get("ok", false))


func purchase_hq_project(project_id: String) -> Dictionary:
	var st := get_hq_project_status(project_id)
	if not bool(st.get("ok", false)):
		return {"ok": false, "reason": String(st.get("reason", "Cannot fund project."))}
	var prj: HeadquartersProjectData = st["project"]
	# Atomic re-validation
	if campaign_credits < prj.credit_cost:
		return {"ok": false, "reason": "Insufficient banked credits."}
	for req_id in prj.material_costs.keys():
		if get_secured_quantity(String(req_id)) < int(prj.material_costs[req_id]):
			return {"ok": false, "reason": "Insufficient secured specimens/resources."}

	campaign_credits -= prj.credit_cost
	for req_id in prj.material_costs.keys():
		_consume_secured_item(String(req_id), int(prj.material_costs[req_id]))

	if not completed_headquarters_projects.has(project_id):
		completed_headquarters_projects.append(project_id)

	headquarters_project_completed.emit(project_id)
	pending_notifications.append("Project Completed: %s" % prj.display_name)
	_mark_tutorial_silent("tut_hq_unlocks")
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "project_id": project_id, "message": "Completed: %s" % prj.display_name}


func can_use_loadout_presets() -> bool:
	return has_hq_project("armory_loadout_rack")


func validate_loadout_preset(preset: Dictionary) -> Dictionary:
	ContentRegistry.ensure_loaded()
	if preset.is_empty():
		return {"ok": false, "reason": "Empty preset slot."}
	var mw := String(preset.get("primary_weapon", "arming_sword"))
	if not crafted_items.has(mw):
		return {"ok": false, "reason": "Weapon no longer available: %s" % mw}
	var sh := String(preset.get("offhand", ""))
	if sh != "" and not crafted_items.has(sh):
		return {"ok": false, "reason": "Offhand no longer available: %s" % sh}
	return {"ok": true}


func save_loadout_preset(slot_index: int, preset_name: String = "") -> Dictionary:
	if not can_use_loadout_presets():
		return {"ok": false, "reason": "Complete Armory Loadout Rack project first."}
	if slot_index < 0 or slot_index > 1:
		return {"ok": false, "reason": "Invalid preset slot."}
	while loadout_presets.size() < 2:
		loadout_presets.append({})
	var clean_name := preset_name.strip_edges()
	if clean_name == "":
		clean_name = "Preset %d" % (slot_index + 1)
	loadout_presets[slot_index] = {
		"name": clean_name,
		"primary_weapon": equipped_primary_weapon,
		"offhand": equipped_offhand,
		"protection": equipped_protection.duplicate(true),
		"modules": equipped_modules.duplicate(),
	}
	loadout_preset_saved.emit(slot_index)
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "message": "Saved %s." % clean_name}


func apply_loadout_preset(slot_index: int) -> Dictionary:
	if not can_use_loadout_presets():
		return {"ok": false, "reason": "Complete Armory Loadout Rack project first."}
	if slot_index < 0 or slot_index >= loadout_presets.size():
		return {"ok": false, "reason": "Invalid preset slot."}
	var preset: Dictionary = loadout_presets[slot_index]
	var chk := validate_loadout_preset(preset)
	if not bool(chk.get("ok", false)):
		return chk
	equip_primary_weapon(String(preset.get("primary_weapon", "arming_sword")))
	equip_offhand_shield(String(preset.get("offhand", "")))
	var prots: Dictionary = preset.get("protection", {})
	for pk in ["head", "body", "hands", "feet"]:
		var pid := String(prots.get(pk, ""))
		if pid == "" or owned_protection.has(pid):
			equipped_protection[pk] = pid
	var mods: Dictionary = preset.get("modules", {})
	for slot_name in ["head", "torso", "arm", "legs"]:
		var mid := String(mods.get(slot_name, ""))
		if mid == "" or owned_modules.has(mid):
			equipped_modules[slot_name] = mid
	loadout_preset_applied.emit(slot_index)
	campaign_changed.emit()
	SaveManager.save_campaign()
	return {"ok": true, "message": "Applied %s." % String(preset.get("name", "Preset"))}


func delete_loadout_preset(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= loadout_presets.size():
		return false
	loadout_presets[slot_index] = {}
	campaign_changed.emit()
	SaveManager.save_campaign()
	return true


func validate_expedition_readiness() -> Dictionary:
	ContentRegistry.ensure_loaded()
	var errors: Array[String] = []
	var warnings: Array[String] = []

	if not crafted_items.has(equipped_primary_weapon) or ContentRegistry.get_weapon(StringName(equipped_primary_weapon)) == null:
		errors.append("Equipped weapon '%s' is invalid or unowned." % equipped_primary_weapon)
	var pw := get_primary_weapon()
	if equipped_offhand != "" and pw != null and (pw.hand_requirement >= 2 or not pw.offhand_compatible):
		errors.append("Two-handed weapon cannot equip an offhand shield.")
	if pw != null and player_strength < pw.handling_requirement:
		warnings.append("%s handling requires Strength %d (yours: %d); damage penalty applies." % [pw.display_name, pw.handling_requirement, player_strength])

	if int(hq_consumable_stock.get("field_medkit", 0)) <= 0:
		warnings.append("Zero Field Medkits in HQ stock.")

	var active_conds: Array = player_anatomy_dict.get("active_conditions", [])
	if not active_conds.is_empty():
		warnings.append("%d persistent anatomical impairment(s) — stabilize at Medical Recovery Bay." % active_conds.size())

	if unspent_attribute_points > 0:
		warnings.append("%d unspent attribute point(s) waiting to be assigned!" % unspent_attribute_points)

	if archive_tablets.has("archive_tablet") and not deciphered_tablets.has("archive_tablet"):
		warnings.append("Recovered Archive Tablet awaits deciphering in the Library.")

	var pending_ana := 0
	for it: ItemData in ContentRegistry.items.values():
		if it.id != &"credits" and get_specimen_stage(String(it.id)) in ["collected", "surveyed"]:
			pending_ana += 1
	if pending_ana > 0:
		warnings.append("%d unanalyzed specimen(s) waiting in the Laboratory." % pending_ana)

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"warnings": warnings,
		"summary": get_character_build_summary(),
	}


func get_salvage_pack_count() -> int:
	return int(shop_purchases.get("salvage_pack", 0))


func can_buy_salvage_pack() -> bool:
	return get_salvage_pack_count() < 3 and campaign_credits >= 10


func buy_salvage_pack() -> bool:
	if not can_buy_salvage_pack():
		return false
	campaign_credits -= 10
	shop_purchases["salvage_pack"] = get_salvage_pack_count() + 1
	secured_resources["mechanical_salvage"] = int(secured_resources.get("mechanical_salvage", 0)) + 2
	campaign_changed.emit()
	SaveManager.save_campaign()
	return true


func buy_hq_medkit() -> bool:
	var med := ContentRegistry.get_medical_item(&"field_medkit")
	if med == null or campaign_credits < med.hq_price:
		return false
	campaign_credits -= med.hq_price
	hq_consumable_stock["field_medkit"] = int(hq_consumable_stock.get("field_medkit", 0)) + 1
	campaign_changed.emit()
	SaveManager.save_campaign()
	return true


func buy_hq_module(mod_id: String) -> bool:
	var mod := ContentRegistry.get_module(StringName(mod_id))
	if mod == null or owned_modules.has(mod_id) or campaign_credits < mod.hq_price:
		return false
	campaign_credits -= mod.hq_price
	owned_modules.append(mod_id)
	equip_module(mod_id)
	return true


func buy_hq_weapon(weapon_id: String) -> bool:
	var w := ContentRegistry.get_weapon(StringName(weapon_id))
	if w == null or crafted_items.has(weapon_id) or campaign_credits < w.credit_price:
		return false
	campaign_credits -= w.credit_price
	crafted_items.append(weapon_id)
	if w.item_slot == &"offhand_shield":
		equip_offhand_shield(weapon_id)
	else:
		equip_primary_weapon(weapon_id)
	return true


# Field Requisition Terminal (uses run_credits, safe room only)
func buy_field_offer(offer_id: String) -> Dictionary:
	var bought := int(run_field_shop_purchases.get(offer_id, 0))
	match offer_id:
		"field_medkit":
			if bought >= 2: return {"ok": false, "reason": "Out of stock."}
			if int(run_consumables.get("field_medkit", 0)) >= 3: return {"ok": false, "reason": "Medkit stack full (3/3)."}
			if run_credits < 12: return {"ok": false, "reason": "Insufficient run credits."}
			run_credits -= 12
			run_field_shop_purchases[offer_id] = bought + 1
			secure_item("field_medkit", 1)
			return {"ok": true, "msg": "Purchased Field Medkit."}
		"hemostatic_bandage":
			if bought >= 2: return {"ok": false, "reason": "Out of stock."}
			if int(run_consumables.get("hemostatic_bandage", 0)) >= 3: return {"ok": false, "reason": "Bandage stack full (3/3)."}
			if run_credits < 8: return {"ok": false, "reason": "Insufficient run credits."}
			run_credits -= 8
			run_field_shop_purchases[offer_id] = bought + 1
			secure_item("hemostatic_bandage", 1)
			return {"ok": true, "msg": "Purchased Hemostatic Bandage."}
		"armor_repair_kit":
			if bought >= 2: return {"ok": false, "reason": "Out of stock."}
			if int(run_consumables.get("armor_repair_kit", 0)) >= 3: return {"ok": false, "reason": "Patch kit stack full (3/3)."}
			if run_credits < 10: return {"ok": false, "reason": "Insufficient run credits."}
			run_credits -= 10
			run_field_shop_purchases[offer_id] = bought + 1
			secure_item("armor_repair_kit", 1)
			return {"ok": true, "msg": "Purchased Armor Patch Kit."}
		"spore_suppressant":
			if bought >= 2: return {"ok": false, "reason": "Out of stock."}
			if int(run_consumables.get("spore_suppressant", 0)) >= 3: return {"ok": false, "reason": "Suppressant stack full (3/3)."}
			if run_credits < 10: return {"ok": false, "reason": "Insufficient run credits."}
			run_credits -= 10
			run_field_shop_purchases[offer_id] = bought + 1
			secure_item("spore_suppressant", 1)
			return {"ok": true, "msg": "Purchased Spore Suppressant."}
		"smoke_canister":
			if bought >= 1: return {"ok": false, "reason": "Out of stock."}
			if int(run_consumables.get("smoke_canister", 0)) >= 2: return {"ok": false, "reason": "Smoke stack full (2/2)."}
			if run_credits < 10: return {"ok": false, "reason": "Insufficient run credits."}
			run_credits -= 10
			run_field_shop_purchases[offer_id] = bought + 1
			secure_item("smoke_canister", 1)
			return {"ok": true, "msg": "Purchased Smoke Canister."}
		"mechanical_salvage":
			if bought >= 2: return {"ok": false, "reason": "Out of stock."}
			if run_credits < 8: return {"ok": false, "reason": "Insufficient run credits."}
			run_credits -= 8
			run_field_shop_purchases[offer_id] = bought + 1
			secure_item("mechanical_salvage", 1)
			return {"ok": true, "msg": "Purchased 1 Mechanical Salvage."}
		"basic_respirator":
			if owned_protection.has("basic_respirator"): return {"ok": false, "reason": "Already owned."}
			if run_credits < 18: return {"ok": false, "reason": "Insufficient run credits."}
			run_credits -= 18
			run_field_shop_purchases[offer_id] = bought + 1
			owned_protection.append("basic_respirator")
			equip_protection_item("basic_respirator")
			return {"ok": true, "msg": "Equipped Basic Respirator."}
		"buckler_shield":
			if crafted_items.has("buckler_shield"): return {"ok": false, "reason": "Already owned."}
			if run_credits < 22: return {"ok": false, "reason": "Insufficient run credits."}
			run_credits -= 22
			run_field_shop_purchases[offer_id] = bought + 1
			crafted_items.append("buckler_shield")
			equip_offhand_shield("buckler_shield")
			return {"ok": true, "msg": "Acquired Compact Buckler."}
	return {"ok": false, "reason": "Unknown offer."}


func can_decipher_tablet(tablet_id: String = "archive_tablet") -> bool:
	return archive_tablets.has(tablet_id) and not deciphered_tablets.has(tablet_id)


func decipher_tablet(tablet_id: String = "archive_tablet") -> bool:
	if not can_decipher_tablet(tablet_id):
		return false
	deciphered_tablets.append(tablet_id)
	award_xp(25, "Deciphered Annex Archive Tablet (+25 XP)")
	discovery_unlocked.emit("archive_deciphered")
	campaign_changed.emit()
	SaveManager.save_campaign()
	return true


func update_setting(key: String, value: Variant) -> void:
	settings[key] = value
	settings_changed.emit()
	SaveManager.save_campaign()


func to_save_dict() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"campaign_credits": campaign_credits,
		"expeditions_completed": expeditions_completed,
		"player_strength": player_strength,
		"player_speed": player_speed,
		"player_stamina_attr": player_stamina_attr,
		"player_level": player_level,
		"player_xp": player_xp,
		"unspent_attribute_points": unspent_attribute_points,
		"secured_samples": secured_samples.duplicate(true),
		"secured_resources": secured_resources.duplicate(true),
		"unlocked_recipes": unlocked_recipes.duplicate(),
		"tested_pairings": tested_pairings.duplicate(true),
		"specimen_knowledge": specimen_knowledge.duplicate(true),
		"unlocked_lab_equipment": unlocked_lab_equipment.duplicate(),
		"unlocked_protocols": unlocked_protocols.duplicate(),
		"experiment_history": experiment_history.duplicate(true),
		"discovered_observations": discovered_observations.duplicate(),
		"crafted_counts": crafted_counts.duplicate(true),
		"unlocked_mutations": unlocked_mutations.duplicate(),
		"installed_mutation": installed_mutation,
		"crafted_items": crafted_items.duplicate(),
		"equipped_primary_weapon": equipped_primary_weapon,
		"equipped_offhand": equipped_offhand,
		"owned_protection": owned_protection.duplicate(),
		"equipped_protection": equipped_protection.duplicate(true),
		"equipped_armor_durability": equipped_armor_durability.duplicate(true),
		"run_armor_durability": run_armor_durability.duplicate(true) if run_active else {},
		"weapon_art_mastery": weapon_art_mastery.duplicate(true),
		"unlocked_weapon_arts": unlocked_weapon_arts.duplicate(true),
		"player_anatomy_dict": player_anatomy_dict.duplicate(true),
		"discovered_enemy_anatomy": discovered_enemy_anatomy.duplicate(true),
		"persistent_world_dict": persistent_world_dict.duplicate(true),
		"persistent_world_enabled": persistent_world_enabled,
		"last_death_world_stamp": last_death_world_stamp,
		"unlocked_blueprints": unlocked_blueprints.duplicate(),
		"owned_modules": owned_modules.duplicate(),
		"equipped_modules": equipped_modules.duplicate(true),
		"permanent_upgrades": permanent_upgrades.duplicate(),
		"completed_headquarters_projects": completed_headquarters_projects.duplicate(),
		"loadout_presets": _to_dict_array(loadout_presets),
		"shop_purchases": shop_purchases.duplicate(true),
		"discovered_entities": discovered_entities.duplicate(),
		"knowledge_notes": knowledge_notes.duplicate(),
		"archive_tablets": archive_tablets.duplicate(),
		"deciphered_tablets": deciphered_tablets.duplicate(),
		"boss_defeated_ever": boss_defeated_ever,
		"campaign_id": campaign_id,
		"expedition_index": expedition_index,
		"tutorial_steps_completed": tutorial_steps_completed.duplicate(),
		"captured_live_specimens": captured_live_specimens.duplicate(true),
		"hq_pending_recovery": _to_dict_array(hq_pending_recovery),
		"hq_recovery_history": _to_dict_array(hq_recovery_history),
		"recent_manifest_signatures": _to_dict_array(recent_manifest_signatures),
		"expedition_archive": _to_dict_array(expedition_archive),
		"run_active": run_active,
		"run_player_stamina": run_player_stamina,
		"run_manifest": run_manifest.duplicate(true) if run_active else {},
		"run_selected_branch": run_selected_branch if run_active else "",
		"run_field_order_id": run_field_order_id if run_active else "",
		"run_field_order_progress": run_field_order_progress if run_active else 0,
		"run_field_order_completed": run_field_order_completed if run_active else false,
		"run_field_order_device_ids": run_field_order_device_ids.duplicate() if run_active else [],
		"run_item_pickups": run_item_pickups.duplicate(true) if run_active else {},
		"run_carried_cargo": run_carried_cargo.duplicate(true) if run_active else {},
		"run_dragged_remains": run_dragged_remains.duplicate(true) if run_active else {},
		"run_specimen_container_used": run_specimen_container_used if run_active else 0,
		"run_specimen_container_capacity": run_specimen_container_capacity,
		"run_capture_tools": run_capture_tools.duplicate(true) if run_active else {"field_stasis_net": 2, "containment_capsule": 1},
		"run_defeat_snapshots": run_defeat_snapshots.duplicate(true) if run_active else {},
		"hq_consumable_stock": hq_consumable_stock.duplicate(true),
		"run_environment_snapshot": run_environment_snapshot.duplicate(true),
		"settings": settings.duplicate(true),
	}


func _migrate_strip_legacy_items(arr: Array[String]) -> Array[String]:
	var cleaned: Array[String] = []
	for entry in arr:
		if not LEGACY_REMOVED_IDS.has(entry):
			cleaned.append(entry)
	return cleaned


func from_save_dict(data: Dictionary) -> void:
	reset_to_new_campaign()
	ContentRegistry.ensure_loaded()
	var ver := int(data.get("save_version", 2))
	campaign_credits = int(data.get("campaign_credits", 0))
	expeditions_completed = int(data.get("expeditions_completed", 0))
	secured_samples = data.get("secured_samples", {}).duplicate(true)
	secured_resources = data.get("secured_resources", {}).duplicate(true)
	unlocked_recipes = _to_string_array(data.get("unlocked_recipes", []))
	tested_pairings = _to_dict_array(data.get("tested_pairings", []))

	# v0.8 attributes & leveling (safe defaults when migrating pre-v0.8 saves)
	player_strength = maxi(1, int(data.get("player_strength", 5)))
	player_speed = maxi(1, int(data.get("player_speed", 5)))
	player_stamina_attr = maxi(1, int(data.get("player_stamina_attr", 5)))
	player_level = maxi(1, int(data.get("player_level", 1)))
	player_xp = maxi(0, int(data.get("player_xp", 0)))
	unspent_attribute_points = maxi(0, int(data.get("unspent_attribute_points", 0)))

	unlocked_mutations = _to_string_array(data.get("unlocked_mutations", []))
	installed_mutation = String(data.get("installed_mutation", ""))

	var raw_crafted := _migrate_strip_legacy_items(_to_string_array(data.get("crafted_items", [])))
	if not raw_crafted.has("arming_sword"):
		raw_crafted.append("arming_sword")
	crafted_items = raw_crafted

	var eq_pw := String(data.get("equipped_primary_weapon", "arming_sword"))
	if LEGACY_REMOVED_IDS.has(eq_pw) or (not is_weapon_test_unlocked(eq_pw) and not crafted_items.has(eq_pw)):
		eq_pw = "arming_sword"
	equipped_primary_weapon = eq_pw

	var eq_oh := String(data.get("equipped_offhand", ""))
	if LEGACY_REMOVED_IDS.has(eq_oh) or (eq_oh != "" and not is_weapon_test_unlocked(eq_oh) and not crafted_items.has(eq_oh)):
		eq_oh = ""
	equipped_offhand = eq_oh

	owned_protection = _to_string_array(data.get("owned_protection", []))
	var raw_prot: Dictionary = data.get("equipped_protection", {})
	for pk in ["head", "body", "hands", "feet"]:
		var pid := String(raw_prot.get(pk, ""))
		if pid != "" and (owned_protection.has(pid) or is_protection_test_unlocked(pid)) and ContentRegistry.get_protection(StringName(pid)) != null:
			equipped_protection[pk] = pid
	var raw_durs: Dictionary = data.get("equipped_armor_durability", {})
	if not raw_durs.is_empty():
		equipped_armor_durability = raw_durs.duplicate(true)

	weapon_art_mastery = (data.get("weapon_art_mastery", {}) as Dictionary).duplicate(true)
	unlocked_weapon_arts = (data.get("unlocked_weapon_arts", {}) as Dictionary).duplicate(true)
	player_anatomy_dict = (data.get("player_anatomy_dict", {}) as Dictionary).duplicate(true)
	discovered_enemy_anatomy = (data.get("discovered_enemy_anatomy", {}) as Dictionary).duplicate(true)
	persistent_world_enabled = bool(data.get("persistent_world_enabled", true))
	last_death_world_stamp = String(data.get("last_death_world_stamp", ""))
	var raw_pw: Dictionary = data.get("persistent_world_dict", {})
	if not raw_pw.is_empty():
		persistent_world_dict = raw_pw.duplicate(true)
		WorldPersistenceService.ensure_initialized()
	else:
		persistent_world_dict.clear()

	unlocked_blueprints = _migrate_strip_legacy_items(_to_string_array(data.get("unlocked_blueprints", [])))
	owned_modules = _to_string_array(data.get("owned_modules", []))
	var eq_mods: Dictionary = data.get("equipped_modules", {})
	for slot_k in ["head", "torso", "arm", "legs"]:
		equipped_modules[slot_k] = String(eq_mods.get(slot_k, ""))

	permanent_upgrades = _to_string_array(data.get("permanent_upgrades", []))
	shop_purchases = data.get("shop_purchases", {}).duplicate(true)
	discovered_entities = _to_string_array(data.get("discovered_entities", []))
	knowledge_notes = _to_string_array(data.get("knowledge_notes", []))
	archive_tablets = _to_string_array(data.get("archive_tablets", []))
	deciphered_tablets = _to_string_array(data.get("deciphered_tablets", []))
	boss_defeated_ever = bool(data.get("boss_defeated_ever", false))

	var con_st: Dictionary = data.get("hq_consumable_stock", {})
	if not con_st.is_empty():
		hq_consumable_stock = con_st.duplicate(true)

	var loaded_settings: Dictionary = data.get("settings", {})
	for k in loaded_settings.keys():
		settings[k] = loaded_settings[k]

	specimen_knowledge = data.get("specimen_knowledge", {}).duplicate(true)
	for sid in secured_samples.keys():
		_ensure_specimen_entry(String(sid))
	for rid_res in secured_resources.keys():
		_ensure_specimen_entry(String(rid_res))

	var loaded_eq := _to_string_array(data.get("unlocked_lab_equipment", []))
	for base_eq in ["basic_analyzer", "standard_mixing_station"]:
		if not loaded_eq.has(base_eq):
			loaded_eq.append(base_eq)
	unlocked_lab_equipment = loaded_eq

	var loaded_pr := _to_string_array(data.get("unlocked_protocols", []))
	if not loaded_pr.has("standard_assay"):
		loaded_pr.append("standard_assay")
	unlocked_protocols = loaded_pr

	experiment_history = _to_dict_array(data.get("experiment_history", []))
	discovered_observations = _to_string_array(data.get("discovered_observations", []))
	crafted_counts = data.get("crafted_counts", {}).duplicate(true)

	var raw_projs := _to_string_array(data.get("completed_headquarters_projects", []))
	for prj_id in raw_projs:
		if not prj_id in ["armory_ammunition_press", "conditioning_1", "conditioning_2", "gym_focus_close_quarters", "gym_focus_field_medicine", "library_arcane_annotation"]:
			completed_headquarters_projects.append(prj_id)

	var raw_presets := _to_dict_array(data.get("loadout_presets", [{}, {}]))
	while raw_presets.size() < 2:
		raw_presets.append({})
	if raw_presets.size() > 2:
		raw_presets = raw_presets.slice(0, 2)
	loadout_presets = raw_presets

	for slot_k in ["head", "torso", "arm", "legs"]:
		var eq_id := String(equipped_modules.get(slot_k, ""))
		if eq_id != "":
			var md := ContentRegistry.get_module(StringName(eq_id))
			if not owned_modules.has(eq_id) or md == null or String(md.slot) != slot_k:
				equipped_modules[slot_k] = ""

	campaign_id = String(data.get("campaign_id", "specimen_zero_campaign_01"))
	expedition_index = int(data.get("expedition_index", expeditions_completed))
	tutorial_steps_completed = _to_string_array(data.get("tutorial_steps_completed", []))
	captured_live_specimens = (data.get("captured_live_specimens", {}) as Dictionary).duplicate(true)
	hq_pending_recovery = _to_dict_array(data.get("hq_pending_recovery", []))
	hq_recovery_history = _to_dict_array(data.get("hq_recovery_history", []))
	recent_manifest_signatures = _to_dict_array(data.get("recent_manifest_signatures", []))
	while recent_manifest_signatures.size() > 3:
		recent_manifest_signatures.remove_at(0)
	expedition_archive = _to_dict_array(data.get("expedition_archive", []))
	while expedition_archive.size() > 10:
		expedition_archive.pop_back()
	if ver < 8:
		run_active = false
		pending_notifications.append("Campaign migrated to v0.8 (Weapon Arts & Modular Anatomy).")
	elif bool(data.get("run_active", false)):
		run_active = true
		if ver < SAVE_VERSION:
			pending_notifications.append("Campaign migrated to v1.5 (Systems Integrity, AI Motives & Robot Retrieval).")
		run_player_stamina = int(data.get("run_player_stamina", get_max_stamina()))
		run_manifest = (data.get("run_manifest", {}) as Dictionary).duplicate(true)
		run_selected_branch = String(data.get("run_selected_branch", ""))
		run_field_order_id = String(data.get("run_field_order_id", ""))
		run_field_order_progress = int(data.get("run_field_order_progress", 0))
		run_field_order_completed = bool(data.get("run_field_order_completed", false))
		run_field_order_device_ids = _to_string_array(data.get("run_field_order_device_ids", []))
		run_item_pickups = (data.get("run_item_pickups", {}) as Dictionary).duplicate(true)
		run_carried_cargo = (data.get("run_carried_cargo", {}) as Dictionary).duplicate(true)
		run_dragged_remains = (data.get("run_dragged_remains", {}) as Dictionary).duplicate(true)
		run_specimen_container_used = int(data.get("run_specimen_container_used", 0))
		run_specimen_container_capacity = int(data.get("run_specimen_container_capacity", 6))
		var rct: Dictionary = data.get("run_capture_tools", {})
		if not rct.is_empty():
			run_capture_tools = rct.duplicate(true)
		run_defeat_snapshots = (data.get("run_defeat_snapshots", {}) as Dictionary).duplicate(true)

	evaluate_lab_unlocks()
	campaign_changed.emit()
	settings_changed.emit()


static func _to_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for v in raw:
			out.append(String(v))
	return out


static func _to_dict_array(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for v in raw:
			if v is Dictionary:
				out.append(v.duplicate(true))
	return out
