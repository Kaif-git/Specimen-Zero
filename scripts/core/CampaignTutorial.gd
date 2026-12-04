class_name CampaignTutorial
extends RefCounted

const DISMISS_KEY := "tut_dismissed"
const ALL_STEP_IDS: Array[String] = [
	"hq_arrival",
	"tut_hq_armory",
	"tut_hq_medical",
	"tut_hq_prepare",
	"tut_move",
	"tut_inspect",
	"tut_melee_target",
	"tut_remains_recover",
	"tut_extract",
	"tut_hq_lab",
	"tut_hq_survey_analyze",
	"tut_hq_invention",
	"tut_hq_unlocks",
]


static func is_dismissed() -> bool:
	return CampaignState.is_tutorial_step_done(DISMISS_KEY)


static func skip_all() -> void:
	CampaignState.complete_tutorial_step(DISMISS_KEY)


static func restart_all() -> void:
	for sid in ALL_STEP_IDS:
		CampaignState.tutorial_steps_completed.erase(sid)
	CampaignState.tutorial_steps_completed.erase(DISMISS_KEY)
	CampaignState.campaign_changed.emit()
	SaveManager.save_campaign()


static func is_tutorial_finished() -> bool:
	if is_dismissed():
		return true
	return CampaignState.is_tutorial_step_done("tut_hq_prepare") \
		and CampaignState.is_tutorial_step_done("tut_remains_recover") \
		and CampaignState.is_tutorial_step_done("tut_hq_unlocks")


static func get_hq_prompt(active_station: int = -1, active_lab_tab: int = -1) -> Dictionary:
	if is_dismissed() or is_tutorial_finished():
		return {"active": false, "title": "", "hint": ""}

	# Phase 1: Pre-Descent Preparation (Armory/Loadout -> Medical Bay -> Expedition Board)
	if CampaignState.expeditions_completed == 0:
		if not CampaignState.is_tutorial_step_done("tut_hq_armory"):
			var in_armory := (active_station == 3) # Headquarters.Station.ARMORY
			return {
				"active": true,
				"step_id": "tut_hq_armory",
				"title": "STARTER GUIDE 1/10 — ARMORY, WEAPONS & PROTECTION",
				"hint": "Inspect equipped Primary Weapon, Offhand Shield, Weapon Arts, and Protection Coverage before descending." if in_armory else "Walk SE to the Armory Rack [E] to equip Weapons, Shields, and Protection Gear.",
			}
		if not CampaignState.is_tutorial_step_done("tut_hq_medical"):
			var in_med := (active_station == 5) # Headquarters.Station.MEDICAL
			return {
				"active": true,
				"step_id": "tut_hq_medical",
				"title": "STARTER GUIDE 2/10 — MEDICAL BAY & ATTRIBUTES",
				"hint": "Review your Strength / Speed / Stamina attributes and anatomical status; treat any injuries here between runs." if in_med else "Walk North to the Medical & Conditioning Bay [E] to inspect your anatomy and stats.",
			}
		if not CampaignState.is_tutorial_step_done("tut_hq_prepare"):
			var in_prep := (active_station == 8) # Headquarters.Station.PREPARE_EXPEDITION
			return {
				"active": true,
				"step_id": "tut_hq_prepare",
				"title": "STARTER GUIDE 3/10 — PREPARE & DESCEND",
				"hint": "Review Readiness & optional Field Orders in the center, then click CONFIRM & DESCEND -> ANNEX." if in_prep else "Walk to the Expedition Board or South Gate [E] to check readiness and descend.",
			}
		return {"active": false, "title": "", "hint": ""}

	# Phase 3: Return to HQ -> Recovery -> Research -> Inventions -> Unlocks
	if not CampaignState.hq_pending_recovery.is_empty():
		var in_rec := (active_station == 2 and active_lab_tab == 5) # LabTab.RECOVERY_BAY
		return {
			"active": true,
			"step_id": "tut_hq_recovery",
			"title": "STARTER GUIDE 8/10 — RECOVERY & CONTAINMENT BAY",
			"hint": "Click Process -> HQ next to recovered cargo to transfer specimens and live captures." if in_rec else "Walk West to the Laboratory Recovery Bay [E] (tab 6) to process field cargo.",
		}
	if not CampaignState.is_tutorial_step_done("tut_hq_survey_analyze"):
		var in_an := (active_station == 2 and active_lab_tab == 1) # LabTab.ANALYSIS
		return {
			"active": true,
			"step_id": "tut_hq_survey_analyze",
			"title": "STARTER GUIDE 8/10 — SPECIMEN RESEARCH",
			"hint": "Click Survey (Free) and Characterize (Free) on a specimen to reveal its hidden properties." if in_an else "Walk West to the Laboratory Specimen Analyzer [E] (tab 2) to Survey & Characterize samples (Free).",
		}
	if not CampaignState.is_tutorial_step_done("tut_hq_invention"):
		var in_lab := (active_station == 2)
		var hint_txt := "Open Lab Bench (3) to test Specimen Pairings for Inventions, then Craft weapons/gear in Fabrication (4)." if not in_lab else (
			"Select 2 inputs, Evaluate Pairing, and Commit to unlock a new Blueprint/Invention — or craft in tab 4." if active_lab_tab != 3 else "Select an unlocked Blueprint on the left and Fabricate weapons, protection, or field gear."
		)
		return {
			"active": true,
			"step_id": "tut_hq_invention",
			"title": "STARTER GUIDE 9/10 — EXPERIMENTS & INVENTIONS",
			"hint": hint_txt,
		}
	if not CampaignState.is_tutorial_step_done("tut_hq_unlocks"):
		var hint_u := "Open Project Board (Central Ops) to unlock Sparring/Medical/Armory upgrades, or visit SW Augment Rack."
		if active_station == 1:
			hint_u = "Projects permanently expand Medical Recovery, Armory Sparring Racks, and Protection fabrication."
		elif active_station == 4:
			hint_u = "Augment Rack installs optional body modifications into Head, Torso, Arm, and Legs regions."
		return {
			"active": true,
			"step_id": "tut_hq_unlocks",
			"title": "STARTER GUIDE 10/10 — PROJECTS & BODY AUGMENTS",
			"hint": hint_u,
		}
	return {"active": false, "title": "", "hint": ""}


static func get_dungeon_prompt(has_seen_remains: bool, enemy_nearby: bool, in_entry: bool) -> Dictionary:
	if is_dismissed() or is_tutorial_finished():
		return {"active": false, "text": ""}

	if has_seen_remains and not CampaignState.is_tutorial_step_done("tut_remains_recover"):
		return {
			"active": true,
			"text": "Guide 7/10 (Specimen): Inspect remains (0t) to review anatomy & Recover a Sample into your Case.",
		}
	if (enemy_nearby or not in_entry) and not CampaignState.is_tutorial_step_done("tut_melee_target"):
		return {
			"active": true,
			"text": "Guide 6/10 (Combat): Pick a Weapon Art [1-6] or Bump to Strike. Press [R] to Recover Stamina; [B] checks your Body.",
		}
	if not CampaignState.is_tutorial_step_done("tut_move"):
		return {
			"active": true,
			"text": "Guide 4/10 (Explore): Move with WASD / Arrow keys. Check the glowing Intake Terminal nearby.",
		}
	if not CampaignState.is_tutorial_step_done("tut_inspect"):
		return {
			"active": true,
			"text": "Guide 5/10 (Inspect): Click an enemy or terminal to Inspect anatomy/clues (0t), or [E] when adjacent.",
		}
	if CampaignState.is_tutorial_step_done("tut_remains_recover") and not CampaignState.is_tutorial_step_done("tut_extract"):
		return {
			"active": true,
			"text": "Guide 7/10 Complete: Sample sealed! Explore further or reach Extraction [E] to return to HQ for Research.",
		}
	return {"active": false, "text": ""}
