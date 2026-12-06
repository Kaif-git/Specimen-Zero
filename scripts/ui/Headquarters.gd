class_name Headquarters
extends Control

const InjuryProse := preload("res://scripts/systems/InjuryProseService.gd")

enum Station {
	HUB,
	PROJECT_BOARD,
	LABORATORY,
	ARMORY,
	AUGMENT_RACK,
	MEDICAL,
	LIBRARY,
	ARCHIVE,
	PREPARE_EXPEDITION,
}

enum LabTab {
	CATALOGUE,
	ANALYSIS,
	BENCH,
	FABRICATION,
	NOTEBOOK,
	RECOVERY_BAY,
}

enum ArmoryTab {
	STOCK,
	SPARRING,
	PRESETS,
}

signal panel_visibility_changed(is_open: bool)

var world_mode: bool = false
var _panel_open: bool = false
var _bg_rect: ColorRect
var _nav_row: HBoxContainer
var _close_overlay_btn: Button
var _fallback_btn: Button
var _controls_modal: PanelContainer
var _tut_panel: PanelContainer
var _tut_lbl: Label

var _current_station: Station = Station.HUB
var _current_lab_tab: LabTab = LabTab.CATALOGUE
var _current_armory_tab: ArmoryTab = ArmoryTab.STOCK
var _credits_lbl: Label
var _samples_lbl: Label
var _hp_lbl: Label
var _loadout_lbl: Label
var _notif_lbl: Label

var _station_container: Control
var _selected_catalogue_id: String = "fungal_tissue"
var _catalogue_family_filter: String = "all"
var _slot_a: String = ""
var _qty_a: int = 1
var _slot_b: String = ""
var _qty_b: int = 1
var _selected_protocol: String = "standard_assay"
var _pending_eval: Dictionary = {}
var _lab_feedback: String = ""
var _analysis_feedback: String = ""
var _craft_feedback: String = ""
var _selected_craft_id: String = ""
var _show_locked_crafts: bool = false
var _notebook_filter_result: String = "all"
var _notebook_filter_proto: String = "all"
var _project_feedback: String = ""
var _armory_feedback: String = ""
var _medical_feedback: String = ""
var _library_feedback: String = ""
var _inspect_module_id: String = ""
var _preset_name_edits: Array[LineEdit] = []
var _selected_archive_idx: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ContentRegistry.ensure_loaded()
	theme = UIThemeHelper.build_theme()
	CampaignState.campaign_changed.connect(_refresh_all)
	CampaignState.settings_changed.connect(func() -> void: theme = UIThemeHelper.build_theme())
	_build_layout()
	_refresh_all()
	if world_mode:
		close_station_overlay()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).is_action_pressed("cancel"):
			if is_instance_valid(_controls_modal) and _controls_modal.visible:
				_close_controls_modal()
				get_viewport().set_input_as_handled()
				return
			if world_mode and _panel_open:
				close_station_overlay()
				get_viewport().set_input_as_handled()


func _open_controls_modal() -> void:
	if is_instance_valid(_controls_modal):
		_controls_modal.visible = true
		if world_mode:
			mouse_filter = Control.MOUSE_FILTER_STOP
			panel_visibility_changed.emit(true)


func _close_controls_modal() -> void:
	if is_instance_valid(_controls_modal):
		_controls_modal.visible = false
		if world_mode:
			_sync_world_overlay_visibility()
			panel_visibility_changed.emit(_panel_open)


func open_station_overlay(station_idx: int, subtab_idx: int = 0) -> void:
	_current_station = station_idx as Station
	if _current_station == Station.LABORATORY:
		_current_lab_tab = subtab_idx as LabTab
	elif _current_station == Station.ARMORY:
		_current_armory_tab = subtab_idx as ArmoryTab
	_panel_open = true
	_sync_world_overlay_visibility()
	_rebuild_station()
	panel_visibility_changed.emit(true)


func close_station_overlay() -> void:
	if _current_station == Station.LABORATORY:
		_clear_bench_state()
	_current_station = Station.HUB
	_panel_open = false
	_sync_world_overlay_visibility()
	panel_visibility_changed.emit(false)


func _sync_world_overlay_visibility() -> void:
	if not world_mode:
		return
	mouse_filter = Control.MOUSE_FILTER_STOP if _panel_open else Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(_bg_rect):
		_bg_rect.visible = _panel_open
		_bg_rect.color = Color(0.02, 0.03, 0.04, 0.90)
	if is_instance_valid(_nav_row):
		_nav_row.visible = _panel_open
	if is_instance_valid(_station_container):
		_station_container.visible = _panel_open
	if is_instance_valid(_close_overlay_btn):
		_close_overlay_btn.visible = _panel_open
	if is_instance_valid(_notif_lbl):
		_notif_lbl.visible = _panel_open
	_refresh_tutorial_banner()


func _refresh_tutorial_banner() -> void:
	if not is_instance_valid(_tut_panel) or not is_instance_valid(_tut_lbl):
		return
	if world_mode and not _panel_open:
		_tut_panel.visible = false
		return
	var tut := CampaignTutorial.get_hq_prompt(int(_current_station), int(_current_lab_tab))
	if not bool(tut.get("active", false)):
		_tut_panel.visible = false
		return
	_tut_lbl.text = "%s: %s" % [String(tut.get("title", "STARTER GUIDE")), String(tut.get("hint", ""))]
	_tut_panel.visible = true


func _build_layout() -> void:
	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = Color(0.04, 0.048, 0.065, 1.0)
	add_child(_bg_rect)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(root_vbox)

	# Top Bar
	var top_panel := PanelContainer.new()
	root_vbox.add_child(top_panel)
	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 3)
	top_panel.add_child(top_vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	top_vbox.add_child(top_row)

	var title := Label.new()
	title.text = "HQ" if world_mode else "HEADQUARTERS"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	top_row.add_child(title)

	_credits_lbl = Label.new()
	top_row.add_child(_credits_lbl)

	_samples_lbl = Label.new()
	top_row.add_child(_samples_lbl)

	_hp_lbl = Label.new()
	_hp_lbl.clip_text = true
	_hp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_hp_lbl)

	_fallback_btn = Button.new()
	_fallback_btn.text = "Stations"
	_fallback_btn.focus_mode = Control.FOCUS_NONE
	_fallback_btn.visible = world_mode
	_fallback_btn.pressed.connect(func() -> void:
		if _panel_open:
			close_station_overlay()
		else:
			open_station_overlay(Station.HUB, 0)
	)
	top_row.add_child(_fallback_btn)

	_close_overlay_btn = Button.new()
	_close_overlay_btn.text = "HQ Room [Esc]"
	_close_overlay_btn.focus_mode = Control.FOCUS_NONE
	_close_overlay_btn.visible = false
	_close_overlay_btn.pressed.connect(close_station_overlay)
	top_row.add_child(_close_overlay_btn)

	var ctrl_btn := Button.new()
	ctrl_btn.text = "Controls"
	ctrl_btn.focus_mode = Control.FOCUS_NONE
	ctrl_btn.pressed.connect(_open_controls_modal)
	top_row.add_child(ctrl_btn)

	var set_btn := Button.new()
	set_btn.text = "Settings"
	set_btn.focus_mode = Control.FOCUS_NONE
	set_btn.pressed.connect(func() -> void: SceneRouter.show_settings("hq"))
	top_row.add_child(set_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Menu"
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.pressed.connect(func() -> void: SceneRouter.go_to_main_menu())
	top_row.add_child(menu_btn)

	_controls_modal = UIThemeHelper.build_controls_help_modal(self, _close_controls_modal, func() -> void:
		CampaignTutorial.restart_all()
		_close_controls_modal()
		_refresh_tutorial_banner()
	)

	_loadout_lbl = Label.new()
	_loadout_lbl.clip_text = true
	_loadout_lbl.add_theme_font_size_override("font_size", 11)
	_loadout_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
	top_vbox.add_child(_loadout_lbl)

	_notif_lbl = Label.new()
	_notif_lbl.clip_text = true
	_notif_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	root_vbox.add_child(_notif_lbl)

	_tut_panel = PanelContainer.new()
	_tut_panel.visible = false
	_tut_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.11, 0.09, 0.05, 0.96), UIThemeHelper.COL_ACCENT_AMBER, 5))
	root_vbox.add_child(_tut_panel)
	var tut_row := HBoxContainer.new()
	tut_row.add_theme_constant_override("separation", 8)
	_tut_panel.add_child(tut_row)
	_tut_lbl = Label.new()
	_tut_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tut_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_lbl.add_theme_font_size_override("font_size", 11)
	_tut_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	tut_row.add_child(_tut_lbl)
	var tut_skip := Button.new()
	tut_skip.text = "Skip Guide"
	tut_skip.focus_mode = Control.FOCUS_NONE
	tut_skip.pressed.connect(func() -> void:
		CampaignTutorial.skip_all()
		_refresh_tutorial_banner()
	)
	tut_row.add_child(tut_skip)

	_nav_row = HBoxContainer.new()
	_nav_row.add_theme_constant_override("separation", 4)
	root_vbox.add_child(_nav_row)

	var stations := [
		["Ops", Station.HUB],
		["Projects", Station.PROJECT_BOARD],
		["Lab", Station.LABORATORY],
		["Armory", Station.ARMORY],
		["Augments", Station.AUGMENT_RACK],
		["Medical", Station.MEDICAL],
		["Library", Station.LIBRARY],
		["Archive", Station.ARCHIVE],
	]
	for st in stations:
		var b := Button.new()
		b.text = String(st[0])
		b.focus_mode = Control.FOCUS_NONE
		var captured: Station = st[1]
		b.pressed.connect(func() -> void:
			if _current_station == Station.LABORATORY and captured != Station.LABORATORY:
				_clear_bench_state()
			_current_station = captured
			_rebuild_station()
		)
		_nav_row.add_child(b)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nav_row.add_child(spacer)

	var descend_btn := Button.new()
	descend_btn.text = "PREPARE & DESCEND"
	descend_btn.focus_mode = Control.FOCUS_NONE
	descend_btn.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.14, 0.24, 0.22), UIThemeHelper.COL_ACCENT_CYAN, 6))
	descend_btn.pressed.connect(func() -> void:
		if _current_station == Station.LABORATORY:
			_clear_bench_state()
		_current_station = Station.PREPARE_EXPEDITION
		_rebuild_station()
	)
	_nav_row.add_child(descend_btn)

	_station_container = PanelContainer.new()
	_station_container.clip_contents = true
	_station_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_station_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_station_container)


func _refresh_all() -> void:
	if not is_instance_valid(_credits_lbl):
		return
	_credits_lbl.text = "Credits: %d" % CampaignState.campaign_credits
	var sample_total := 0
	for q in CampaignState.secured_samples.values():
		sample_total += int(q)
	var salvage := int(CampaignState.secured_resources.get("mechanical_salvage", 0))
	_samples_lbl.text = "Samples: %d | Salvage: %d" % [sample_total, salvage]
	var b_sum := CampaignState.get_character_build_summary()
	_hp_lbl.text = "Body: %s | STM: %d | Armor: %.1f kg | Lvl %d" % [
		String(b_sum.get("body_status_label", "Operational")),
		CampaignState.get_max_stamina(),
		float(b_sum.get("armor_weight", 0.0)),
		CampaignState.player_level
	]

	var pw := CampaignState.get_primary_weapon()
	var sh := CampaignState.get_offhand_shield()
	var med_q := int(CampaignState.hq_consumable_stock.get("field_medkit", 0))
	var mut_str := "Conductive Graft" if CampaignState.has_mutation("conductive_graft") else "No Mutation"
	_loadout_lbl.text = "Weapon: %s%s | STR %d SPD %d STM %d | Medkits: %d | %s" % [
		pw.display_name if pw != null else "Unarmed",
		(" + " + sh.display_name) if (sh != null and pw != null and pw.offhand_compatible) else "",
		CampaignState.player_strength, CampaignState.player_speed, CampaignState.player_stamina_attr,
		med_q, mut_str
	]

	if CampaignState.pending_notifications.is_empty():
		_notif_lbl.text = "HQ Rest active: body injuries heal between expeditions; armor wear must be repaired separately at the Armory."
	else:
		_notif_lbl.text = "NEW: " + "  |  ".join(CampaignState.pending_notifications)

	_rebuild_station()


func _rebuild_station() -> void:
	if world_mode and not _panel_open and _current_station != Station.HUB:
		_panel_open = true
		_sync_world_overlay_visibility()
		panel_visibility_changed.emit(true)
	for c in _station_container.get_children():
		c.queue_free()

	match _current_station:
		Station.HUB:
			_build_hub_view()
		Station.PROJECT_BOARD:
			_build_project_board_view()
		Station.LABORATORY:
			_build_lab_view()
		Station.ARMORY:
			_build_armory_view()
		Station.AUGMENT_RACK:
			_build_augment_rack_view()
		Station.MEDICAL:
			_build_medical_view()
		Station.LIBRARY:
			_build_library_view()
		Station.ARCHIVE:
			_build_archive_view()
		Station.PREPARE_EXPEDITION:
			_build_prepare_expedition_view()
	if _panel_open:
		if _current_station == Station.ARMORY:
			CampaignState._mark_tutorial_silent("tut_hq_armory")
		elif _current_station == Station.MEDICAL:
			CampaignState._mark_tutorial_silent("tut_hq_medical")
		elif _current_station in [Station.PROJECT_BOARD, Station.AUGMENT_RACK, Station.LIBRARY]:
			if CampaignState.expeditions_completed > 0 and CampaignState.is_tutorial_step_done("tut_hq_invention"):
				CampaignState._mark_tutorial_silent("tut_hq_unlocks")
	_refresh_tutorial_banner()


func _build_hub_view() -> void:
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_container.add_child(cols)

	# 1. LEFT: Character Build Summary with explicit stat breakdowns
	var left_p := PanelContainer.new()
	left_p.custom_minimum_size = Vector2(270, 0)
	left_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_p.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(left_p)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	left_p.add_child(lv)

	var lhdr := Label.new()
	lhdr.text = "OPERATIVE BUILD PROFILE"
	lhdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	lv.add_child(lhdr)

	var lscroll := ScrollContainer.new()
	lscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(lscroll)

	var summary := CampaignState.get_character_build_summary()
	var mods: Dictionary = summary.get("modules", {})
	var prots: Dictionary = summary.get("protection", {})
	var hp_line := "Body: %s | Max Stamina: %d\nArmor Load: %.1f kg | Tempo: %d%% delay" % [
		String(summary.get("body_status_label", "Operational")),
		int(summary.get("max_stamina", 100)),
		float(summary.get("armor_weight", 0.0)),
		int(summary.get("action_delay_pct", 100)),
	]
	var attr_line := "Level %d (XP %d/%d)\nSTR %d | SPD %d | STM %d%s" % [
		int(summary.get("level", 1)),
		int(summary.get("xp", 0)),
		int(summary.get("xp_next", 35)),
		int(summary.get("strength", 5)),
		int(summary.get("speed", 5)),
		int(summary.get("stamina_attr", 5)),
		("  [+%d Unspent Pt]" % int(summary.get("unspent_points", 0))) if int(summary.get("unspent_points", 0)) > 0 else "",
	]
	var arm_line := "Primary: %s (%d base dmg)\nOffhand: %s" % [
		String(summary.get("melee_weapon_name", "Arming Sword")),
		int(summary.get("next_run_melee_damage", 10)),
		String(summary.get("offhand_name", "(None)")),
	]
	var prot_line := "Protection: Head=%s | Body=%s\n  Hands=%s | Feet=%s" % [
		String(prots.get("head", "(None)")),
		String(prots.get("body", "(None)")),
		String(prots.get("hands", "(None)")),
		String(prots.get("feet", "(None)")),
	]
	var anat_conds: Array = CampaignState.player_anatomy_dict.get("active_conditions", [])
	var anat_status := "Anatomy: Healthy" if anat_conds.is_empty() else "Anatomy: %d Impairment(s)!" % anat_conds.size()

	var profile_lbl := Label.new()
	profile_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	profile_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_lbl.add_theme_font_size_override("font_size", 11)
	profile_lbl.text = "%s\n\n%s\n\n%s\n%s\n%s\n\nPermanent Mutation:\n  %s\n\nAugment Slots:\n  Head: %s\n  Torso: %s\n  Arm: %s\n  Legs: %s" % [
		attr_line,
		hp_line,
		arm_line,
		prot_line,
		anat_status,
		String(summary.get("mutation_name", "None Installed")),
		String(mods.get("head", "(Empty)")),
		String(mods.get("torso", "(Empty)")),
		String(mods.get("arm", "(Empty)")),
		String(mods.get("legs", "(Empty)")),
	]
	lscroll.add_child(profile_lbl)

	# 2. MIDDLE: Discovery & Action Queue
	var mid_p := PanelContainer.new()
	mid_p.custom_minimum_size = Vector2(215, 0)
	mid_p.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(mid_p)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 6)
	mid_p.add_child(mv)

	var mhdr := Label.new()
	mhdr.text = "ACTION & DISCOVERY QUEUE"
	mhdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	mv.add_child(mhdr)

	var unanalyzed := 0
	for it: ItemData in ContentRegistry.items.values():
		if it.id != &"credits" and CampaignState.get_specimen_stage(String(it.id)) in ["collected", "surveyed"]:
			unanalyzed += 1
	if unanalyzed > 0:
		var abtn := Button.new()
		abtn.text = "%d Specimen(s) Ready for Analysis" % unanalyzed
		abtn.pressed.connect(func() -> void:
			_current_station = Station.LABORATORY
			_current_lab_tab = LabTab.ANALYSIS
			_rebuild_station()
		)
		mv.add_child(abtn)

	if CampaignState.archive_tablets.has("archive_tablet") and not CampaignState.deciphered_tablets.has("archive_tablet"):
		var tbtn := Button.new()
		tbtn.text = "Decipher Recovered Archive Tablet"
		tbtn.pressed.connect(func() -> void:
			_current_station = Station.LIBRARY
			_rebuild_station()
		)
		mv.add_child(tbtn)

	var hub_anat_conds: Array = CampaignState.player_anatomy_dict.get("active_conditions", [])
	if CampaignState.unspent_attribute_points > 0 or not hub_anat_conds.is_empty():
		var fbtn := Button.new()
		fbtn.text = "Allocate Level Point / Treat Anatomy (Medical)" if CampaignState.unspent_attribute_points > 0 else "Treat Anatomical Injury (Medical Bay)"
		fbtn.pressed.connect(func() -> void:
			_current_station = Station.MEDICAL
			_rebuild_station()
		)
		mv.add_child(fbtn)

	var fundable := 0
	for prj: HeadquartersProjectData in ContentRegistry.get_all_hq_projects():
		if CampaignState.can_purchase_hq_project(String(prj.id)):
			fundable += 1
	if fundable > 0:
		var pbtn := Button.new()
		pbtn.text = "%d Facility Project(s) Ready to Fund" % fundable
		pbtn.pressed.connect(func() -> void:
			_current_station = Station.PROJECT_BOARD
			_rebuild_station()
		)
		mv.add_child(pbtn)

	var prep_btn := Button.new()
	prep_btn.text = "Open Expedition Readiness Check"
	prep_btn.pressed.connect(func() -> void:
		_current_station = Station.PREPARE_EXPEDITION
		_rebuild_station()
	)
	mv.add_child(prep_btn)

	var completed_lbl := Label.new()
	completed_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	completed_lbl.add_theme_font_size_override("font_size", 11)
	completed_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
	completed_lbl.text = "\nExpeditions Completed: %d\nCompleted HQ Projects: %d / %d" % [
		CampaignState.expeditions_completed,
		CampaignState.completed_headquarters_projects.size(),
		ContentRegistry.get_all_hq_projects().size(),
	]
	mv.add_child(completed_lbl)

	# 3. RIGHT: Facility Cards Grid with Live Project Badges
	var grid_box := GridContainer.new()
	grid_box.columns = 2
	grid_box.add_theme_constant_override("h_separation", 8)
	grid_box.add_theme_constant_override("v_separation", 8)
	grid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(grid_box)

	grid_box.add_child(_make_station_card(
		"PROJECT BOARD",
		"Invest credits & salvage into permanent HQ upgrades: Medical Recovery Bay, Sparring Rack, Loadout Rack.",
		"Open Project Board",
		func() -> void:
			_current_station = Station.PROJECT_BOARD
			_rebuild_station()
	))

	grid_box.add_child(_make_station_card(
		"LABORATORY",
		"Analyze secured specimens, run deterministic assays, fabricate weapons/modules/consumables, and inspect notes.",
		"Open Laboratory",
		func() -> void:
			_current_station = Station.LABORATORY
			_rebuild_station()
	))

	var armory_badges: Array[String] = []
	if CampaignState.has_hq_project("armory_sparring_rack"):
		armory_badges.append("[Sparring Rack]")
	if CampaignState.has_hq_project("armory_loadout_rack"):
		armory_badges.append("[Loadout Rack]")
	var armory_btext := " ".join(armory_badges) if not armory_badges.is_empty() else "Base Arsenal"
	grid_box.add_child(_make_station_card(
		"ARMORY  •  %s" % armory_btext,
		"Equip Weapons, Offhand Shields & Coverage Protection; inspect Weapon Arts, Mastery, and Loadout Presets.",
		"Open Armory",
		func() -> void:
			_current_station = Station.ARMORY
			_rebuild_station()
	))

	grid_box.add_child(_make_station_card(
		"AUGMENT RACK",
		"Configure optional body modifications (Head/Torso/Arm/Legs) and Mutations.",
		"Open Augment Rack",
		func() -> void:
			_current_station = Station.AUGMENT_RACK
			_rebuild_station()
	))

	var med_status := "Healthy" if hub_anat_conds.is_empty() else "%d Condition(s)" % hub_anat_conds.size()
	grid_box.add_child(_make_station_card(
		"MEDICAL BAY  •  %s" % med_status,
		"Treat anatomical impairments between runs, allocate Level-Up Attribute points (STR/SPD/STM), and inspect protection.",
		"Open Medical Bay",
		func() -> void:
			_current_station = Station.MEDICAL
			_rebuild_station()
	))

	var tab_status := "No tablets recovered"
	if CampaignState.deciphered_tablets.has("archive_tablet"):
		tab_status = "Archive Deciphered • %d Species Studied" % CampaignState.discovered_enemy_anatomy.size()
	elif CampaignState.archive_tablets.has("archive_tablet"):
		tab_status = "Archive Tablet ready to decipher!"
	grid_box.add_child(_make_station_card(
		"LIBRARY",
		"Decipher recovered texts and review Anatomical Field Dossiers.\nStatus: %s" % tab_status,
		"Open Library",
		func() -> void:
			_current_station = Station.LIBRARY
			_rebuild_station()
	))


func _build_project_board_view() -> void:
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_container.add_child(outer)

	var hdr_row := HBoxContainer.new()
	outer.add_child(hdr_row)
	var hdr := Label.new()
	hdr.text = "HEADQUARTERS FACILITY PROJECT BOARD"
	hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(hdr)
	var back := Button.new()
	back.text = "Back to Overview"
	back.pressed.connect(func() -> void:
		_current_station = Station.HUB
		_rebuild_station()
	)
	hdr_row.add_child(back)

	if _project_feedback != "":
		var fb := Label.new()
		fb.text = _project_feedback
		fb.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
		outer.add_child(fb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var list := GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("h_separation", 10)
	list.add_theme_constant_override("v_separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	for prj: HeadquartersProjectData in ContentRegistry.get_all_hq_projects():
		var pid := String(prj.id)
		var completed := CampaignState.has_hq_project(pid)
		var st := CampaignState.get_hq_project_status(pid)
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_ACCENT_GREEN if completed else UIThemeHelper.COL_BORDER, 10))
		list.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		p.add_child(v)

		var t := Label.new()
		t.text = "[%s] %s%s" % [String(prj.facility_id).capitalize(), prj.display_name, " [COMPLETED]" if completed else ""]
		t.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN if completed else UIThemeHelper.COL_ACCENT_CYAN)
		v.add_child(t)

		var cost_parts: Array[String] = ["%d Credits" % prj.credit_cost]
		for req_id in prj.material_costs.keys():
			var it := ContentRegistry.get_item(StringName(req_id))
			cost_parts.append("%d x %s" % [int(prj.material_costs[req_id]), it.display_name if it != null else String(req_id)])
		var d := Label.new()
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_font_size_override("font_size", 11)
		d.text = "%s\nEffect: %s\nCost: %s" % [prj.description, prj.result_summary, ", ".join(cost_parts)]
		v.add_child(d)

		var btn := Button.new()
		if completed:
			btn.text = "Completed"
			btn.disabled = true
		elif bool(st.get("ok", false)):
			btn.text = "Fund Project (%s)" % ", ".join(cost_parts)
			var cap_pid: String = pid
			btn.pressed.connect(func() -> void:
				var res := CampaignState.purchase_hq_project(cap_pid)
				_project_feedback = String(res.get("message", res.get("reason", "")))
				_rebuild_station()
			)
		else:
			btn.text = String(st.get("reason", "Unavailable"))
			btn.disabled = true
		v.add_child(btn)


func _make_station_card(title_text: String, desc_text: String, btn_text: String, cb: Callable) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var t := Label.new()
	t.text = title_text
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	v.add_child(t)
	var d := Label.new()
	d.text = desc_text
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(d)
	var b := Button.new()
	b.text = btn_text
	b.pressed.connect(cb)
	v.add_child(b)
	return p


func _build_armory_view() -> void:
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_container.add_child(outer)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 6)
	outer.add_child(nav)
	for tb in [["Weapons & Protection", ArmoryTab.STOCK], ["Sparring & Mastery", ArmoryTab.SPARRING], ["Loadout Presets", ArmoryTab.PRESETS]]:
		var b := Button.new()
		b.text = String(tb[0])
		var cap_tab: ArmoryTab = tb[1]
		if _current_armory_tab == cap_tab:
			b.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
		b.pressed.connect(func() -> void:
			_current_armory_tab = cap_tab
			_rebuild_station()
		)
		nav.add_child(b)

	var rack_btn := Button.new()
	rack_btn.text = "Open Augment Rack (Body Mods)"
	rack_btn.pressed.connect(func() -> void:
		_current_station = Station.AUGMENT_RACK
		_rebuild_station()
	)
	nav.add_child(rack_btn)

	if _armory_feedback != "":
		var fb := Label.new()
		fb.text = _armory_feedback
		fb.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
		outer.add_child(fb)

	var body := Control.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)

	match _current_armory_tab:
		ArmoryTab.STOCK:
			_build_armory_stock_tab(body)
		ArmoryTab.SPARRING:
			_build_armory_sparring_tab(body)
		ArmoryTab.PRESETS:
			_build_armory_presets_tab(body)


func _build_armory_stock_tab(parent: Control) -> void:
	var cols := HBoxContainer.new()
	cols.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 10)
	parent.add_child(cols)

	# LEFT: Weapons, Offhand Shields, Protection Coverage & HQ Supplies
	var left_p := PanelContainer.new()
	left_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_p.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(left_p)
	var lscroll := ScrollContainer.new()
	lscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_p.add_child(lscroll)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 5)
	lscroll.add_child(lv)

	var lhdr := Label.new()
	lhdr.text = "ARSENAL, SHIELDS & PROTECTION GEAR"
	lhdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	lv.add_child(lhdr)

	var stock_lbl := Label.new()
	stock_lbl.text = "HQ Supplies: %d Med | %d Bandage | %d Patch | %d Supp | Salvage: %d | Cr: %d" % [
		int(CampaignState.hq_consumable_stock.get("field_medkit", 0)),
		int(CampaignState.hq_consumable_stock.get("hemostatic_bandage", 0)),
		int(CampaignState.hq_consumable_stock.get("armor_repair_kit", 0)),
		int(CampaignState.hq_consumable_stock.get("spore_suppressant", 0)),
		CampaignState.get_secured_quantity("mechanical_salvage"),
		CampaignState.campaign_credits,
	]
	stock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stock_lbl.add_theme_font_size_override("font_size", 11)
	lv.add_child(stock_lbl)

	var sup_row := HBoxContainer.new()
	sup_row.add_theme_constant_override("separation", 6)
	lv.add_child(sup_row)
	var b_med := Button.new()
	b_med.text = "Buy Medkit (18 Cr)"
	b_med.icon = AssetRegistry.resolve_texture("pickup_medkit")
	b_med.expand_icon = true
	b_med.disabled = (CampaignState.campaign_credits < 18)
	b_med.pressed.connect(func() -> void: CampaignState.buy_hq_medkit())
	sup_row.add_child(b_med)

	var pack_cnt := CampaignState.get_salvage_pack_count()
	var b_sal := Button.new()
	b_sal.text = "Buy Salvage +2 (10 Cr) [%d/3]" % pack_cnt
	b_sal.icon = AssetRegistry.resolve_texture("pickup_salvage")
	b_sal.expand_icon = true
	b_sal.disabled = not CampaignState.can_buy_salvage_pack()
	b_sal.pressed.connect(func() -> void: CampaignState.buy_salvage_pack())
	sup_row.add_child(b_sal)

	lv.add_child(HSeparator.new())
	var w_hdr := Label.new()
	w_hdr.text = "PRIMARY WEAPONS"
	w_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	lv.add_child(w_hdr)

	for wid in ["arming_sword", "field_axe", "breach_spear", "heavy_maul", "utility_dagger", "greatsword"]:
		var w := ContentRegistry.get_weapon(StringName(wid))
		if w == null:
			continue
		var owned: bool = CampaignState.crafted_items.has(wid)
		var equipped: bool = (CampaignState.equipped_primary_weapon == wid)
		var b := Button.new()
		b.icon = AssetRegistry.resolve_texture(w.icon_id if w.icon_id != "" else String(w.id))
		b.expand_icon = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 26)
		b.tooltip_text = "%s\nFamily: %s | %dH | DMG %d | Req STR %d" % [
			w.description, String(w.weapon_family).capitalize(), w.hand_requirement, w.damage, w.handling_requirement
		]
		if owned:
			b.text = "%s (%dH, %d DMG)%s" % [w.display_name, w.hand_requirement, w.damage, " [Equipped]" if equipped else " [Equip]"]
			b.disabled = equipped
			var cap_w: String = wid
			b.pressed.connect(func() -> void:
				var res := CampaignState.equip_primary_weapon(cap_w)
				_armory_feedback = String(res.get("msg", res.get("reason", "Equipped weapon.")))
				_rebuild_station()
			)
		elif w.credit_price > 0:
			b.text = "Buy %s (%dH, %d DMG) — %d Cr" % [w.display_name, w.hand_requirement, w.damage, w.credit_price]
			b.disabled = (CampaignState.campaign_credits < w.credit_price)
			var cap_bw: String = wid
			b.pressed.connect(func() -> void:
				CampaignState.buy_hq_weapon(cap_bw)
				CampaignState.equip_primary_weapon(cap_bw)
				_armory_feedback = "Acquired & equipped %s." % w.display_name
				_rebuild_station()
			)
		else:
			b.text = "%s — Fabricate in Lab" % w.display_name
			b.disabled = true
		lv.add_child(b)

	lv.add_child(HSeparator.new())
	var sh_hdr := Label.new()
	sh_hdr.text = "OFFHAND SHIELDS (Requires 1H Weapon)"
	sh_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	lv.add_child(sh_hdr)

	var pw_cur := CampaignState.get_primary_weapon()
	var can_offhand := (pw_cur != null and pw_cur.hand_requirement == 1 and pw_cur.offhand_compatible)
	if CampaignState.equipped_offhand != "":
		var un_sh := Button.new()
		un_sh.text = "Unequip Shield"
		un_sh.pressed.connect(func() -> void:
			CampaignState.equip_offhand_shield("")
			_armory_feedback = "Unequipped offhand shield."
			_rebuild_station()
		)
		lv.add_child(un_sh)
	for sid in ["buckler_shield", "riot_shield"]:
		var sw := ContentRegistry.get_weapon(StringName(sid))
		if sw == null:
			continue
		var s_owned: bool = CampaignState.crafted_items.has(sid)
		var s_eq: bool = (CampaignState.equipped_offhand == sid)
		var sb := Button.new()
		sb.icon = AssetRegistry.resolve_texture(sw.icon_id if sw.icon_id != "" else String(sw.id))
		sb.expand_icon = true
		sb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sb.custom_minimum_size = Vector2(0, 26)
		sb.tooltip_text = sw.description
		if s_owned:
			sb.text = "%s%s" % [sw.display_name, " [Equipped]" if s_eq else (" [Equip]" if can_offhand else " [Needs 1H Primary]")]
			sb.disabled = s_eq or not can_offhand
			var cap_s: String = sid
			sb.pressed.connect(func() -> void:
				var res := CampaignState.equip_offhand_shield(cap_s)
				_armory_feedback = String(res.get("msg", res.get("reason", "")))
				_rebuild_station()
			)
		else:
			sb.text = "Buy %s — %d Cr" % [sw.display_name, sw.credit_price]
			sb.disabled = (CampaignState.campaign_credits < sw.credit_price)
			var cap_bs: String = sid
			sb.pressed.connect(func() -> void:
				if CampaignState.buy_hq_weapon(cap_bs):
					CampaignState.equip_offhand_shield(cap_bs)
					_armory_feedback = "Acquired %s." % sw.display_name
					_rebuild_station()
			)
		lv.add_child(sb)

	lv.add_child(HSeparator.new())
	var pr_hdr := Label.new()
	pr_hdr.text = "PROTECTIVE COVERAGE GEAR"
	pr_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	lv.add_child(pr_hdr)

	var hq_prot := ContentRegistry.get_all_protection()
	var hq_slot_rank := {"head": 0, "body": 1, "hands": 2, "feet": 3}
	hq_prot.sort_custom(func(a: ProtectionData, b: ProtectionData) -> bool:
		var ra := int(hq_slot_rank.get(a.get_normalized_slot(), 9))
		var rb := int(hq_slot_rank.get(b.get_normalized_slot(), 9))
		if ra != rb:
			return ra < rb
		return a.armor_weight < b.armor_weight
	)
	for pd: ProtectionData in hq_prot:
		var pid := String(pd.id)
		var slot := pd.get_normalized_slot()
		var p_owned: bool = CampaignState.owned_protection.has(pid)
		var p_eq: bool = (String(CampaignState.equipped_protection.get(slot, "")) == pid)
		var pb := Button.new()
		pb.icon = AssetRegistry.resolve_texture(pd.icon_id if pd.icon_id != "" else pid)
		pb.expand_icon = true
		pb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pb.custom_minimum_size = Vector2(0, 26)
		pb.tooltip_text = "%s\nCut %d · Pierce %d · Blunt %d | PenRes %d | %.1f kg | Max Dur %d" % [
			pd.description, pd.get_channel_protection(&"cut"), pd.get_channel_protection(&"pierce"),
			pd.get_channel_protection(&"blunt"), pd.penetration_resistance, pd.armor_weight, pd.max_durability
		]
		if p_owned:
			pb.text = "[%s] %s (%s, %d/%d)%s" % [slot.capitalize(), pd.display_name, String(pd.weight_class).capitalize(), int(CampaignState.equipped_armor_durability.get(slot, pd.max_durability)) if p_eq else pd.max_durability, pd.max_durability, " [On]" if p_eq else ""]
			pb.disabled = p_eq
			var cap_p: String = pid
			pb.pressed.connect(func() -> void:
				CampaignState.equip_protection_item(cap_p)
				_armory_feedback = "Equipped %s." % pd.display_name
				_rebuild_station()
			)
		else:
			pb.text = "Buy [%s] %s (%s) — %d Cr" % [slot.capitalize(), pd.display_name, String(pd.weight_class).capitalize(), pd.credit_price]
			pb.disabled = (CampaignState.campaign_credits < pd.credit_price)
			var cap_bp: String = pid
			pb.pressed.connect(func() -> void:
				var res := CampaignState.buy_hq_protection(cap_bp)
				_armory_feedback = String(res.get("msg", res.get("reason", "")))
				_rebuild_station()
			)
		lv.add_child(pb)

	var arm_rep_btn := Button.new()
	arm_rep_btn.text = "Repair Equipped Armor (Separate from Medical)"
	arm_rep_btn.pressed.connect(func() -> void:
		var r := CampaignState.repair_all_armor_at_hq(false)
		_armory_feedback = "Repaired: " + ", ".join(r.get("repaired", [])) if bool(r.get("ok", false)) else String(r.get("reason", ""))
		_rebuild_station()
	)
	lv.add_child(arm_rep_btn)

	# RIGHT: Active Weapon Arts & Coverage Preview
	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_p.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(right_p)
	var rscroll := ScrollContainer.new()
	rscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_p.add_child(rscroll)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 6)
	rscroll.add_child(rv)

	var rhdr := Label.new()
	rhdr.text = "ACTIVE WEAPON ARTS & PROTECTION COVERAGE"
	rhdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	rv.add_child(rhdr)

	if pw_cur != null:
		var fam := String(pw_cur.weapon_family)
		var m_uses := int(CampaignState.weapon_art_mastery.get(fam, 0))
		var info_l := Label.new()
		info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_l.text = "%s (%s Family, Mastery Uses: %d)\nBase DMG: %d | Min STR: %d" % [
			pw_cur.display_name, fam.capitalize(), m_uses, pw_cur.damage, pw_cur.handling_requirement
		]
		rv.add_child(info_l)

		for aid in CampaignState.get_unlocked_arts_for_weapon(String(pw_cur.id)):
			var art := ContentRegistry.get_weapon_art(StringName(aid))
			if art == null:
				continue
			var spd := "Fast" if art.time_cost < 90 else ("Slow" if art.time_cost > 115 else "Std")
			var al := Label.new()
			al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			al.add_theme_font_size_override("font_size", 11)
			al.text = "• %s [%s, %d Stm, x%.1f DMG] — %s" % [art.display_name, spd, art.stamina_cost, art.damage_multiplier, art.description]
			rv.add_child(al)

	var sh_cur := CampaignState.get_offhand_shield()
	if sh_cur != null and can_offhand:
		rv.add_child(HSeparator.new())
		var sl := Label.new()
		sl.text = "Offhand Shield Arts (%s):" % sh_cur.display_name
		sl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
		rv.add_child(sl)
		for sid_a in sh_cur.available_art_ids:
			var sart := ContentRegistry.get_weapon_art(sid_a)
			if sart != null:
				var sal := Label.new()
				sal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				sal.add_theme_font_size_override("font_size", 11)
				sal.text = "• %s [%d Stm] — %s" % [sart.display_name, sart.stamina_cost, sart.description]
				rv.add_child(sal)

	rv.add_child(HSeparator.new())
	var cov_hdr := Label.new()
	cov_hdr.text = "REGIONAL PROTECTION & HAZARD MITIGATION"
	cov_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
	rv.add_child(cov_hdr)
	var cov := ProtectionResolver.get_covered_regions_summary()
	var cov_lbl := Label.new()
	cov_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cov_lbl.add_theme_font_size_override("font_size", 11)
	var h_cov := ", ".join(cov.get("head", [])) if not (cov.get("head", []) as Array).is_empty() else "None"
	var t_cov := ", ".join(cov.get("torso", [])) if not (cov.get("torso", []) as Array).is_empty() else "None"
	var a_cov := ", ".join(cov.get("arms", cov.get("left_arm", []))) if not (cov.get("arms", cov.get("left_arm", [])) as Array).is_empty() else "None"
	var l_cov := ", ".join(cov.get("legs", cov.get("left_leg", []))) if not (cov.get("legs", cov.get("left_leg", [])) as Array).is_empty() else "None"
	cov_lbl.text = "Head: %s | Torso: %s\nArms: %s | Legs: %s\nHazard Reduction -> Spore: %d%% | Electrical: %d%% | Acid: %d%%" % [
		h_cov, t_cov, a_cov, l_cov,
		roundi(float(ProtectionResolver.get_hazard_mitigation(&"spore").get("reduction_ratio", 0.0)) * 100.0),
		roundi(float(ProtectionResolver.get_hazard_mitigation(&"electrical").get("reduction_ratio", 0.0)) * 100.0),
		roundi(float(ProtectionResolver.get_hazard_mitigation(&"acid").get("reduction_ratio", 0.0)) * 100.0),
	]
	rv.add_child(cov_lbl)


func _build_armory_sparring_tab(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	parent.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	scroll.add_child(v)

	var hdr := Label.new()
	hdr.text = "WEAPON MASTERY & SPARRING PROGRESSION"
	hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	v.add_child(hdr)

	var rack_done := CampaignState.has_hq_project("armory_sparring_rack")
	var sub := Label.new()
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.text = "Weapon Arts unlock permanently through combat mastery uses (or accelerated 2x via Armory Sparring Rack: %s)." % ("ACTIVE" if rack_done else "Locked on Project Board")
	sub.add_theme_font_size_override("font_size", 11)
	v.add_child(sub)

	for wid in ["arming_sword", "field_axe", "breach_spear", "heavy_maul", "utility_dagger", "greatsword"]:
		var w := ContentRegistry.get_weapon(StringName(wid))
		if w == null:
			continue
		var fam := String(w.weapon_family)
		var uses := int(CampaignState.weapon_art_mastery.get(fam, 0))
		var unlocked := CampaignState.get_unlocked_arts_for_weapon(wid)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_DARK, UIThemeHelper.COL_BORDER, 8))
		v.add_child(card)
		var cv := VBoxContainer.new()
		card.add_child(cv)
		var tl := Label.new()
		tl.text = "%s (%s Family) — %d Uses" % [w.display_name, fam.capitalize(), uses]
		tl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
		cv.add_child(tl)
		var art_strs: Array[String] = []
		for aid_n in w.available_art_ids:
			var aid := String(aid_n)
			var art := ContentRegistry.get_weapon_art(aid_n)
			var aname := art.display_name if art != null else aid
			var req_u: int = art.mastery_threshold if art != null else 0
			var is_on := unlocked.has(aid)
			art_strs.append("%s (%s)" % [aname, "Unlocked" if is_on else "Unlock %d uses" % req_u])
		var dl := Label.new()
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_font_size_override("font_size", 10)
		dl.text = " | ".join(art_strs)
		cv.add_child(dl)


func _build_armory_presets_tab(parent: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var hdr := Label.new()
	hdr.text = "EXPEDITION LOADOUT PRESETS (2 NAMED SLOTS)"
	hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	v.add_child(hdr)

	if not CampaignState.can_use_loadout_presets():
		var lock_lbl := Label.new()
		lock_lbl.text = "LOCKED: Complete 'Armory Loadout Rack' on the Project Board (20 Cr + 1 Mechanical Salvage) to save and swap full weapons + augment + focus presets."
		lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		v.add_child(lock_lbl)
		var go_btn := Button.new()
		go_btn.text = "Go to Project Board"
		go_btn.pressed.connect(func() -> void:
			_current_station = Station.PROJECT_BOARD
			_rebuild_station()
		)
		v.add_child(go_btn)
		return

	_preset_name_edits.clear()
	for idx in range(2):
		var preset: Dictionary = CampaignState.loadout_presets[idx] if idx < CampaignState.loadout_presets.size() else {}
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_DARK, UIThemeHelper.COL_BORDER, 8))
		v.add_child(row)
		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", 4)
		row.add_child(rv)

		var top_r := HBoxContainer.new()
		rv.add_child(top_r)
		var name_ed := LineEdit.new()
		name_ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_ed.placeholder_text = "Preset %d Name" % (idx + 1)
		name_ed.text = String(preset.get("name", "Preset %d" % (idx + 1)))
		_preset_name_edits.append(name_ed)
		top_r.add_child(name_ed)

		var save_b := Button.new()
		save_b.text = "Save Current"
		var cap_i: int = idx
		var cap_ed: LineEdit = name_ed
		save_b.pressed.connect(func() -> void:
			var res := CampaignState.save_loadout_preset(cap_i, cap_ed.text)
			_armory_feedback = String(res.get("message", res.get("reason", "")))
			_rebuild_station()
		)
		top_r.add_child(save_b)

		var desc := Label.new()
		desc.add_theme_font_size_override("font_size", 11)
		if preset.is_empty():
			desc.text = "Empty Slot — saves Primary Weapon, Offhand Shield, Protection Coverage, and 4 Augment slots."
			desc.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		else:
			var chk := CampaignState.validate_loadout_preset(preset)
			var mods_p: Dictionary = preset.get("modules", {})
			var prots_p: Dictionary = preset.get("protection", {})
			desc.text = "Weapon: %s | Offhand: %s | Protection: %d/4 | Modules: H=%s T=%s A=%s L=%s%s" % [
				String(preset.get("primary_weapon", "arming_sword")),
				String(preset.get("offhand", "None")) if String(preset.get("offhand", "")) != "" else "None",
				prots_p.values().filter(func(v: Variant) -> bool: return String(v) != "").size(),
				String(mods_p.get("head", "-")),
				String(mods_p.get("torso", "-")),
				String(mods_p.get("arm", "-")),
				String(mods_p.get("legs", "-")),
				"" if bool(chk.get("ok", false)) else "\nWARNING: %s" % String(chk.get("reason", "Invalid")),
			]
		rv.add_child(desc)

		var act_r := HBoxContainer.new()
		rv.add_child(act_r)
		var app_b := Button.new()
		app_b.text = "Apply Preset"
		app_b.disabled = preset.is_empty() or not bool(CampaignState.validate_loadout_preset(preset).get("ok", false))
		app_b.pressed.connect(func() -> void:
			var res := CampaignState.apply_loadout_preset(cap_i)
			_armory_feedback = String(res.get("message", res.get("reason", "")))
			_rebuild_station()
		)
		act_r.add_child(app_b)

		var del_b := Button.new()
		del_b.text = "Clear"
		del_b.disabled = preset.is_empty()
		del_b.pressed.connect(func() -> void:
			CampaignState.delete_loadout_preset(cap_i)
			_armory_feedback = "Cleared Preset %d." % (cap_i + 1)
			_rebuild_station()
		)
		act_r.add_child(del_b)


func _build_augment_rack_view() -> void:
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_container.add_child(cols)

	# LEFT: 4 Body Module Slots + Before/After Comparison Preview
	var left_p := PanelContainer.new()
	left_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_p.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(left_p)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	left_p.add_child(lv)

	var lhdr := Label.new()
	lhdr.text = "BODY AUGMENT SLOTS (HEAD / TORSO / ARM / LEGS)"
	lhdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	lv.add_child(lhdr)

	for slot_name in ["head", "torso", "arm", "legs"]:
		var eq_id := String(CampaignState.equipped_modules.get(slot_name, ""))
		var eq_mod := ContentRegistry.get_module(StringName(eq_id)) if eq_id != "" else null
		var srow := HBoxContainer.new()
		lv.add_child(srow)
		var slbl := Label.new()
		slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slbl.text = "%s: %s" % [slot_name.capitalize(), eq_mod.display_name if eq_mod != null else "(Empty)"]
		srow.add_child(slbl)
		if eq_mod != null:
			var ib := Button.new()
			ib.text = "Preview"
			var cap_id: String = eq_id
			ib.pressed.connect(func() -> void:
				_inspect_module_id = cap_id
				_rebuild_station()
			)
			srow.add_child(ib)
			var ub := Button.new()
			ub.text = "Unequip"
			var cap_s: String = slot_name
			ub.pressed.connect(func() -> void:
				CampaignState.unequip_module_slot(cap_s)
			)
			srow.add_child(ub)

	lv.add_child(HSeparator.new())
	var prev_hdr := Label.new()
	prev_hdr.text = "BEFORE -> AFTER STAT PREVIEW"
	prev_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	lv.add_child(prev_hdr)

	var prev_lbl := Label.new()
	prev_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prev_lbl.add_theme_font_size_override("font_size", 11)
	if _inspect_module_id == "":
		prev_lbl.text = "Select 'Inspect' or 'Equip' on a module to preview slot deltas against currently equipped hardware."
	else:
		var cand := ContentRegistry.get_module(StringName(_inspect_module_id))
		if cand == null:
			prev_lbl.text = "Module unavailable."
		else:
			var cur_id := String(CampaignState.equipped_modules.get(String(cand.slot), ""))
			var cur := ContentRegistry.get_module(StringName(cur_id)) if cur_id != "" else null
			var cur_hp := cur.max_hp_bonus if cur != null else 0
			var cur_mel := cur.melee_damage_bonus if cur != null else 0
			var cur_phys := cur.physical_melee_damage_taken_mod if cur != null else 0
			var base_hp := CampaignState.get_max_hp()
			var new_hp := base_hp - cur_hp + cand.max_hp_bonus
			var base_mel := CampaignState.get_melee_damage()
			var new_mel := base_mel - cur_mel + cand.melee_damage_bonus
			prev_lbl.text = "Inspecting: %s [%s Slot]\nReplacing: %s\n\nMax HP: %d -> %d (%+d)\nStrike Damage Mod: %d -> %d (%+d)\nPhysical Melee Taken Mod: %d -> %d\nEffect: %s" % [
				cand.display_name,
				String(cand.slot).capitalize(),
				cur.display_name if cur != null else "Empty",
				base_hp, new_hp, new_hp - base_hp,
				base_mel, new_mel, new_mel - base_mel,
				cur_phys, cand.physical_melee_damage_taken_mod,
				cand.description,
			]
	lv.add_child(prev_lbl)

	# RIGHT: Owned/Available Modules + Dedicated Permanent Mutation Bay
	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(right_p)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right_p.add_child(rv)

	var rhdr := Label.new()
	rhdr.text = "AUGMENT INVENTORY & ACQUISITION"
	rhdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	rv.add_child(rhdr)

	for mod: ModuleData in ContentRegistry.get_all_modules():
		var mid := String(mod.id)
		var owned := CampaignState.owned_modules.has(mid)
		var equipped := (String(CampaignState.equipped_modules.get(String(mod.slot), "")) == mid)
		var mrow := HBoxContainer.new()
		rv.add_child(mrow)

		var insp := Button.new()
		insp.text = "Inspect"
		var cap_id2: String = mid
		insp.pressed.connect(func() -> void:
			_inspect_module_id = cap_id2
			_rebuild_station()
		)
		mrow.add_child(insp)

		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if owned:
			b.text = "[%s] %s — %s" % [String(mod.slot).capitalize(), mod.display_name, "Equipped" if equipped else "Equip"]
			b.disabled = equipped
			b.pressed.connect(func() -> void:
				_inspect_module_id = cap_id2
				CampaignState.equip_module(cap_id2)
			)
		elif mod.id == &"targeting_optic":
			b.text = "[Head] Targeting Optic (+1 Gun Range) — Buy 15 Cr"
			b.disabled = (CampaignState.campaign_credits < mod.hq_price)
			b.pressed.connect(func() -> void: CampaignState.buy_hq_module("targeting_optic"))
		else:
			var bp_ok := mod.unlock_condition_id == &"" or CampaignState.is_blueprint_unlocked(String(mod.unlock_condition_id))
			b.text = "[%s] %s — %s" % [String(mod.slot).capitalize(), mod.display_name, "Fabricate in Lab" if bp_ok else "Discover in Lab"]
			b.disabled = true
		mrow.add_child(b)

	rv.add_child(HSeparator.new())
	var mut_panel := PanelContainer.new()
	mut_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_DARK, UIThemeHelper.COL_ACCENT_CYAN, 8))
	rv.add_child(mut_panel)
	var mv := VBoxContainer.new()
	mut_panel.add_child(mv)
	var mhdr := Label.new()
	mhdr.text = "PERMANENT BIOLOGICAL MUTATION (SEPARATE FROM 4 AUGMENT SLOTS)"
	mhdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	mv.add_child(mhdr)
	var mbody := Label.new()
	mbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if CampaignState.has_mutation("conductive_graft"):
		mbody.text = "Installed: Conductive Graft (Permanent Biological)\nPassive: Melee attacks conduct bioelectric charge (+1 turn Charged on hit). Occupies no hardware module slot."
	else:
		mbody.text = "None Installed. Synthesize Conductive Graft via Laboratory Research (does not consume Head/Torso/Arm/Legs module slots)."
	mv.add_child(mbody)


func _clear_bench_state() -> void:
	_slot_a = ""
	_qty_a = 1
	_slot_b = ""
	_qty_b = 1
	_pending_eval.clear()
	_lab_feedback = ""


func _build_lab_view() -> void:
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_container.add_child(outer)

	# Laboratory Sub-Header & 5 Navigation Tabs (Sec 10.1)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 6)
	outer.add_child(nav)

	var unanalyzed := 0
	for it: ItemData in ContentRegistry.items.values():
		if it.id != &"credits" and CampaignState.get_specimen_stage(String(it.id)) in ["collected", "surveyed"]:
			unanalyzed += 1

	var pend_cargo := CampaignState.hq_pending_recovery.size()
	var tabs := [
		["1. Catalogue", LabTab.CATALOGUE],
		["2. Analysis (%d)" % unanalyzed if unanalyzed > 0 else "2. Analysis", LabTab.ANALYSIS],
		["3. Bench", LabTab.BENCH],
		["4. Craft", LabTab.FABRICATION],
		["5. Notebook", LabTab.NOTEBOOK],
		["6. Recovery (%d)" % pend_cargo if pend_cargo > 0 else "6. Recovery", LabTab.RECOVERY_BAY],
	]
	for tb in tabs:
		var tbtn := Button.new()
		tbtn.text = String(tb[0])
		var target_tab: LabTab = tb[1]
		if _current_lab_tab == target_tab:
			tbtn.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
		tbtn.pressed.connect(func() -> void:
			_current_lab_tab = target_tab
			_pending_eval.clear()
			_lab_feedback = ""
			_rebuild_station()
		)
		nav.add_child(tbtn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_child(sp)

	var close_btn := Button.new()
	close_btn.text = "Hub"
	close_btn.pressed.connect(func() -> void:
		_clear_bench_state()
		_current_station = Station.HUB
		_rebuild_station()
	)
	nav.add_child(close_btn)

	var body := Control.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)

	match _current_lab_tab:
		LabTab.CATALOGUE:
			_build_lab_catalogue_tab(body)
		LabTab.ANALYSIS:
			_build_lab_analysis_tab(body)
		LabTab.BENCH:
			_build_lab_bench_tab(body)
		LabTab.FABRICATION:
			_build_lab_fabrication_tab(body)
		LabTab.NOTEBOOK:
			_build_lab_notebook_tab(body)
		LabTab.RECOVERY_BAY:
			_build_lab_recovery_bay_tab(body)


func _build_lab_recovery_bay_tab(parent: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 8)
	parent.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "LABORATORY RECOVERY & CONTAINMENT BAY"
	hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	vbox.add_child(hdr)

	var sub := Label.new()
	sub.text = "Deposit recovered whole remains and live captured specimens returned from the Annex."
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
	vbox.add_child(sub)

	if CampaignState.hq_pending_recovery.is_empty():
		var empty_l := Label.new()
		empty_l.text = "No unprocessed live captives awaiting bay transfer."
		empty_l.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		vbox.add_child(empty_l)
	else:
		for i in range(CampaignState.hq_pending_recovery.size()):
			var entry: Dictionary = CampaignState.hq_pending_recovery[i]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			vbox.add_child(row)
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.text = "%s [%s]" % [String(entry.get("display_name", "Cargo")), String(entry.get("cargo_kind", "remains")).replace("_", " ").capitalize()]
			row.add_child(lbl)
			var btn := Button.new()
			btn.text = "Process -> HQ"
			btn.focus_mode = Control.FOCUS_NONE
			var cap_idx := i
			btn.pressed.connect(func() -> void:
				var res := CampaignState.process_hq_recovery_item(cap_idx)
				if bool(res.get("ok", false)):
					var gained: Array = res.get("gained", [])
					_lab_feedback = "Processed %s%s." % [String(res.get("name", "Cargo")), (" -> " + ", ".join(gained)) if not gained.is_empty() else ""]
				_rebuild_station()
			)
			row.add_child(btn)

	vbox.add_child(HSeparator.new())
	var world := WorldPersistenceService.get_world_state()
	RobotRetrievalService.ensure_retrieval_state(world)
	var log_hdr := Label.new()
	log_hdr.text = "AUTONOMOUS ROBOT RETRIEVAL QUEUE & STORAGE CAPACITY"
	log_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	vbox.add_child(log_hdr)

	var fac_lines: Array[String] = []
	var facs: Dictionary = world.get("facilities", {})
	for fk in ["bio_holding", "general_storage", "containment_bay"]:
		if facs.has(fk):
			var fd: Dictionary = facs[fk]
			if not bool(fd.get("built", true)):
				fac_lines.append("%s: unavailable (not built)" % String(fd.get("display_name", fk)))
			else:
				fac_lines.append("%s: %d / %d capacity" % [String(fd.get("display_name", fk)), int(fd.get("used", 0)), int(fd.get("capacity", 0))])
	var bot_lines: Array[String] = []
	var bots: Dictionary = world.get("robots", {})
	for bk in bots.keys():
		var b: Dictionary = bots[bk]
		var task_s := String(b.get("assigned_request_id", ""))
		bot_lines.append("%s (%s · Load %d/%d)%s" % [
			String(b.get("display_name", bk)), String(b.get("state", "operational")),
			int(b.get("current_load", 0)), int(b.get("carry_capacity", 0)),
			" -> %s" % task_s if task_s != "" else " [Idle]"
		])

	var status_lbl := RichTextLabel.new()
	status_lbl.bbcode_enabled = true
	status_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	status_lbl.add_theme_font_size_override("normal_font_size", 11)
	var rl_lines: Array[String] = [
		"[b]Storage Bays:[/b] " + " | ".join(fac_lines),
		"[b]Retrieval Fleet:[/b] " + " | ".join(bot_lines),
		"",
		"[b]Recovery Requests:[/b]",
	]
	var reqs: Dictionary = world.get("recovery_requests", {})
	if reqs.is_empty():
		rl_lines.append("  No active or historical recovery requests. Inspect remains in the Annex to Tag for Recovery.")
	else:
		var rkeys := reqs.keys()
		rkeys.sort()
		for rkid in rkeys:
			var rq: Dictionary = reqs[rkid]
			rl_lines.append("  • [b]%s[/b] %s [%s] -> %s (%s)%s" % [
				rkid, String(rq.get("display_name", "Remains")),
				String(rq.get("status", "")).to_upper(),
				String(rq.get("destination_id", "")),
				String(rq.get("assigned_robot_id", "Unassigned")) if String(rq.get("assigned_robot_id", "")) != "" else "Waiting",
				(" — " + String(rq.get("last_status_reason", ""))) if String(rq.get("last_status_reason", "")) != "" else ""
			])
	var deliv: Array = world.get("delivered_specimens", [])
	if not deliv.is_empty():
		rl_lines.append("")
		rl_lines.append("[color=#5cd68f][b]Delivered Specimens (%d):[/b][/color]" % deliv.size())
		for sp in deliv:
			var spd := sp as Dictionary
			rl_lines.append("  • %s (%s) — Cause: %s | Stage: %s" % [
				String(spd.get("display_name", "")), String(spd.get("individual_id", "")),
				String(spd.get("death_cause", "Unknown")), String(spd.get("decay_stage", "fresh"))
			])
	status_lbl.text = "\n".join(rl_lines)
	vbox.add_child(status_lbl)

	if _lab_feedback != "":
		var fb := Label.new()
		fb.text = _lab_feedback
		fb.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
		vbox.add_child(fb)

	vbox.add_child(HSeparator.new())
	var chdr := Label.new()
	chdr.text = "SECURED LIVE SPECIMEN CONTAINMENT RECORDS"
	chdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	vbox.add_child(chdr)

	if CampaignState.captured_live_specimens.is_empty():
		var none_c := Label.new()
		none_c.text = "No live specimens captured yet. Use Field Stasis Net + Containment Capsule in the Annex."
		none_c.add_theme_font_size_override("font_size", 11)
		none_c.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		vbox.add_child(none_c)
	else:
		for sp_id in CampaignState.captured_live_specimens.keys():
			var rec: Dictionary = CampaignState.captured_live_specimens[sp_id]
			var cp := ContentRegistry.get_capture_profile(StringName("capture_" + String(sp_id)))
			var title := cp.live_specimen_title if cp != null else String(sp_id).capitalize()
			var obs := cp.live_observation_text if cp != null else "Contained alive in HQ bay."
			var lrec := Label.new()
			lrec.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lrec.text = "• %s (Captured x%d): %s" % [title, int(rec.get("count", 1)), obs]
			vbox.add_child(lrec)


func _build_lab_catalogue_tab(parent: Control) -> void:
	var cols := HBoxContainer.new()
	cols.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 8)
	parent.add_child(cols)

	# Left: Family filter + specimen list
	var lp := PanelContainer.new()
	lp.custom_minimum_size = Vector2(235, 0)
	lp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	lp.add_child(lv)

	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 3)
	lv.add_child(frow)
	for fspec in [["All", "all"], ["Bio", "biological"], ["Mech", "mechanical"], ["Hyb", "hybrid"]]:
		var fb := Button.new()
		fb.text = String(fspec[0])
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fval: String = fspec[1]
		if _catalogue_family_filter == fval:
			fb.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
		fb.pressed.connect(func() -> void:
			_catalogue_family_filter = fval
			_rebuild_station()
		)
		frow.add_child(fb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(scroll)
	var slist := VBoxContainer.new()
	slist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slist.add_theme_constant_override("separation", 4)
	scroll.add_child(slist)

	var cat_items: Array[ItemData] = []
	for it: ItemData in ContentRegistry.items.values():
		if it.id == &"credits":
			continue
		if _catalogue_family_filter != "all" and String(it.sample_family) != _catalogue_family_filter:
			continue
		cat_items.append(it)
	cat_items.sort_custom(func(a: ItemData, b: ItemData) -> bool: return String(a.id) < String(b.id))

	if not cat_items.is_empty() and (_selected_catalogue_id == "" or not ContentRegistry.items.has(StringName(_selected_catalogue_id))):
		_selected_catalogue_id = String(cat_items[0].id)

	for it in cat_items:
		var sid := String(it.id)
		var stage := CampaignState.get_specimen_stage(sid)
		var qty := CampaignState.get_secured_quantity(sid)
		var badge := "[UNKNOWN]"
		if stage == "collected":
			badge = "[COLLECTED]"
		elif stage == "surveyed":
			badge = "[SURVEYED]"
		elif stage == "characterized":
			badge = "[CHAR]"
		var b := Button.new()
		b.text = "%s %s (%d)" % [badge, it.display_name if stage != "unknown" else "Uncollected Specimen", qty]
		if _selected_catalogue_id == sid:
			b.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
		b.pressed.connect(func() -> void:
			_selected_catalogue_id = sid
			_rebuild_station()
		)
		slist.add_child(b)

	# Center: Selected item sprite, name, source, quantity
	var cp := PanelContainer.new()
	cp.custom_minimum_size = Vector2(230, 0)
	cp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(cp)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	cp.add_child(cv)

	var sel := ContentRegistry.get_item(StringName(_selected_catalogue_id))
	var sel_stage := CampaignState.get_specimen_stage(_selected_catalogue_id) if sel != null else "unknown"
	var chdr := Label.new()
	chdr.text = sel.display_name if (sel != null and sel_stage != "unknown") else "Uncollected Specimen"
	chdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	cv.add_child(chdr)

	if sel != null:
		var tex_id := "pickup_salvage"
		if sel.id == &"archive_tablet":
			tex_id = "pickup_tablet"
		elif sel.category == &"sample":
			tex_id = "pickup_sample"
		var icon_rect := TextureRect.new()
		icon_rect.texture = PixelSprites.get_sprite(tex_id)
		icon_rect.custom_minimum_size = Vector2(48, 48)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cv.add_child(icon_rect)

		var cmeta := Label.new()
		cmeta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if sel_stage == "unknown":
			cmeta.text = "Status: UNKNOWN\nCollect a specimen from The Mycelium Annex to catalogue its family and properties."
		else:
			var srcs: Array[String] = []
			for st in sel.source_tags:
				srcs.append(String(st).replace("_", " ").capitalize())
			cmeta.text = "Family: %s\nStage: %s\nSecured Qty: %d\nSources: %s\n\n%s" % [
				String(sel.sample_family if sel.sample_family != &"" else sel.category).capitalize(),
				sel_stage.to_upper(),
				CampaignState.get_secured_quantity(String(sel.id)),
				", ".join(srcs) if not srcs.is_empty() else "Annex sector drops",
				sel.description
			]
		cv.add_child(cmeta)

	# Right: Known vs Unknown properties + Research Clue
	var rp := PanelContainer.new()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rp.add_child(rv)

	var rhdr := Label.new()
	rhdr.text = "PROPERTIES & KNOWLEDGE STATE"
	rhdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	rv.add_child(rhdr)

	if sel != null and sel_stage != "unknown":
		var known_props := CampaignState.get_specimen_known_properties(String(sel.id))
		for real_tag in sel.simulation_tags:
			var ts := String(real_tag)
			var is_known := known_props.has(ts)
			var row := Label.new()
			row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if is_known:
				row.text = "[KNOWN] %s" % ts.replace("_", " ").capitalize()
				row.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
			else:
				row.text = "[?] Unknown property"
				row.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
			rv.add_child(row)

		rv.add_child(HSeparator.new())
		var notes_lbl := Label.new()
		notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var note_parts: Array[String] = []
		if sel_stage in ["surveyed", "characterized"] and sel.analysis_text != "":
			note_parts.append("Survey Note: " + sel.analysis_text)
		if sel_stage == "characterized" and sel.characterization_text != "":
			note_parts.append("Characterization Note: " + sel.characterization_text)
		if note_parts.is_empty():
			note_parts.append("Perform Survey in the Analysis tab to inspect basic traits (0 samples, 0 credits).")
		notes_lbl.text = "\n\n".join(note_parts)
		rv.add_child(notes_lbl)

		if sel_stage == "collected":
			var qb := Button.new()
			qb.text = "Survey %s (Free)" % sel.display_name
			var cid := String(sel.id)
			qb.pressed.connect(func() -> void: CampaignState.survey_specimen(cid))
			rv.add_child(qb)
		elif sel_stage == "surveyed":
			var cb := Button.new()
			cb.text = "Characterize %s (Free)" % sel.display_name
			var cid := String(sel.id)
			cb.pressed.connect(func() -> void: CampaignState.characterize_specimen(cid))
			rv.add_child(cb)


func _build_lab_analysis_tab(parent: Control) -> void:
	var cols := HBoxContainer.new()
	cols.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 10)
	parent.add_child(cols)

	# Left: Laboratory Apparatus status
	var lp := PanelContainer.new()
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	lp.add_child(lv)
	var lh := Label.new()
	lh.text = "LABORATORY APPARATUS"
	lh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	lv.add_child(lh)

	for eq: LaboratoryEquipmentData in ContentRegistry.get_all_lab_equipment():
		var unlocked := CampaignState.has_lab_equipment(String(eq.id))
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if unlocked:
			lbl.text = "[ONLINE] %s — %s" % [eq.display_name, eq.description]
			lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
		else:
			lbl.text = "[LOCKED] %s — Study %s (%s) to unlock." % [
				eq.display_name,
				String(eq.unlocked_by_specimen_id).replace("_", " ").capitalize(),
				String(eq.unlocked_by_stage)
			]
			lbl.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		lv.add_child(lbl)

	# Right: Specimen Survey / Characterization Queue
	var rp := PanelContainer.new()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rp.add_child(rv)
	var rh := Label.new()
	rh.text = "SPECIMEN ANALYSIS (FREE — 0 SAMPLES, 0 TURNS)"
	rh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	rv.add_child(rh)

	if _analysis_feedback != "":
		var fb := Label.new()
		fb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fb.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
		fb.text = _analysis_feedback
		rv.add_child(fb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(scroll)
	var alist := VBoxContainer.new()
	alist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	alist.add_theme_constant_override("separation", 6)
	scroll.add_child(alist)

	for it: ItemData in ContentRegistry.items.values():
		var sid := String(it.id)
		var stage := CampaignState.get_specimen_stage(sid)
		if stage == "unknown" or it.id == &"credits":
			continue
		var row := HBoxContainer.new()
		alist.add_child(row)
		var ilbl := Label.new()
		ilbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ilbl.text = "%s [%s]" % [it.display_name, stage.to_upper()]
		row.add_child(ilbl)

		var btn := Button.new()
		if stage == "collected":
			btn.text = "Survey (Free)"
			var cap := sid
			btn.pressed.connect(func() -> void:
				var r := CampaignState.survey_specimen(cap)
				_analysis_feedback = "Surveyed %s: revealed %s" % [it.display_name, ", ".join(r.get("revealed", []))]
				_rebuild_station()
			)
		elif stage == "surveyed":
			btn.text = "Characterize (Free)"
			var cap := sid
			btn.pressed.connect(func() -> void:
				var r := CampaignState.characterize_specimen(cap)
				_analysis_feedback = "Characterized %s: revealed %s" % [it.display_name, ", ".join(r.get("revealed", []))]
				_rebuild_station()
			)
		else:
			btn.text = "View Findings"
			var cap := sid
			btn.pressed.connect(func() -> void:
				_selected_catalogue_id = cap
				_current_lab_tab = LabTab.CATALOGUE
				_rebuild_station()
			)
		row.add_child(btn)


func _build_lab_bench_tab(parent: Control) -> void:
	var cols := HBoxContainer.new()
	cols.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 8)
	parent.add_child(cols)

	# 1. Left: Available Specimen & Material Inventory
	var lp := PanelContainer.new()
	lp.custom_minimum_size = Vector2(205, 0)
	lp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(lp)
	var lv := VBoxContainer.new()
	lp.add_child(lv)
	var lh := Label.new()
	lh.text = "SECURED INPUTS"
	lh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	lv.add_child(lh)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(sc)
	var ilist := VBoxContainer.new()
	ilist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ilist.add_theme_constant_override("separation", 4)
	sc.add_child(ilist)

	var any_input := false
	for fam in [&"biological", &"mechanical", &"hybrid", &""]:
		for sid in _get_sorted_bench_input_ids():
			var item := ContentRegistry.get_item(StringName(sid))
			if item == null or item.sample_family != fam:
				continue
			any_input = true
			var qty := CampaignState.get_secured_quantity(sid)
			var known := CampaignState.get_specimen_known_properties(sid)
			var tag_str := "Unstudied" if known.is_empty() else ("%d known tags" % known.size())
			var b := Button.new()
			b.clip_text = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.text = "%s (x%d) — %s" % [item.display_name, qty, tag_str]
			b.tooltip_text = ", ".join(known) if not known.is_empty() else "Unstudied"
			var cap_sid := sid
			b.pressed.connect(func() -> void: _assign_sample_slot(cap_sid))
			ilist.add_child(b)

	if not any_input:
		var emp := Label.new()
		emp.text = "No secured inputs.\nCollect samples in The Mycelium Annex."
		emp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		ilist.add_child(emp)

	if not CampaignState.archive_tablets.is_empty():
		var lib_note := Label.new()
		lib_note.text = "Archive Tablet -> Decipher in Library"
		lib_note.add_theme_font_size_override("font_size", 10)
		lib_note.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		lv.add_child(lib_note)

	# 2. Center: Protocol Selector + Slot A/B + Action Row
	var mp := PanelContainer.new()
	mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(mp)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 6)
	mp.add_child(mv)

	var mh := Label.new()
	mh.text = "PROTOCOL & BENCH SLOTS"
	mh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	mv.add_child(mh)

	var proto_row := GridContainer.new()
	proto_row.columns = 2
	proto_row.add_theme_constant_override("h_separation", 4)
	proto_row.add_theme_constant_override("v_separation", 4)
	mv.add_child(proto_row)
	for pr: ExperimentProtocolData in ContentRegistry.get_all_protocols():
		var pid := String(pr.id)
		var is_unlocked := CampaignState.has_protocol(pid)
		var eq := ContentRegistry.get_lab_equipment(pr.required_equipment_id)
		var collected_rel := eq != null and (eq.unlocked_by_specimen_id == &"" or CampaignState.get_specimen_stage(String(eq.unlocked_by_specimen_id)) != "unknown")
		if not is_unlocked and not collected_rel:
			continue
		var pb := Button.new()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if is_unlocked:
			pb.text = pr.display_name
			pb.tooltip_text = pr.default_method_text
			if _selected_protocol == pid:
				pb.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
			var cap_p := pid
			pb.pressed.connect(func() -> void:
				_selected_protocol = cap_p
				_pending_eval.clear()
				_rebuild_station()
			)
		else:
			pb.text = "[Locked] " + pr.display_name
			pb.tooltip_text = pr.unlock_hint
			pb.disabled = true
		proto_row.add_child(pb)

	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 8)
	mv.add_child(slots_row)
	slots_row.add_child(_make_bench_slot_box("Slot A", _slot_a, _qty_a, true))
	slots_row.add_child(_make_bench_slot_box("Slot B", _slot_b, _qty_b, false))

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	mv.add_child(act_row)

	var clr_btn := Button.new()
	clr_btn.text = "Clear Inputs"
	clr_btn.pressed.connect(func() -> void:
		_clear_bench_state()
		_rebuild_station()
	)
	act_row.add_child(clr_btn)

	var run_btn := Button.new()
	run_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	run_btn.text = "Run Analysis"
	run_btn.pressed.connect(func() -> void:
		_pending_eval = CampaignState.evaluate_experiment_v3(_slot_a, _qty_a, _slot_b, _qty_b, _selected_protocol)
		var oc := String(_pending_eval.get("outcome", "INVALID"))
		if oc == "OBSERVATION" or oc == "NO_STABLE_RESULT":
			CampaignState.commit_experiment_v3(_slot_a, _qty_a, _slot_b, _qty_b, _selected_protocol)
		_lab_feedback = String(_pending_eval.get("message", ""))
		_rebuild_station()
	)
	act_row.add_child(run_btn)

	# 3. Right: Preview, Consumption & Atomic Confirm
	var rp := PanelContainer.new()
	rp.custom_minimum_size = Vector2(225, 0)
	rp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rp.add_child(rv)
	var rh := Label.new()
	rh.text = "ANALYSIS PREVIEW"
	rh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	rv.add_child(rh)

	var cur_key := ExperimentResolver.normalize_key(ExperimentResolver.build_inputs_map(_slot_a, _qty_a, _slot_b, _qty_b), StringName(_selected_protocol))
	var prior := _find_history_entry(cur_key)
	var status_lbl := Label.new()
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not prior.is_empty():
		status_lbl.text = "Previously Tested: %s\n\n%s" % [String(prior.get("result", "")), _lab_feedback]
	elif _lab_feedback != "":
		status_lbl.text = _lab_feedback
	else:
		status_lbl.text = "Select two inputs and a protocol.\nUnsupported experiments never consume samples."
	rv.add_child(status_lbl)

	if _pending_eval.get("outcome", "") == "DISCOVERY":
		var cons: Dictionary = _pending_eval.get("consumes", {})
		var cparts: Array[String] = []
		for cid in cons.keys():
			var cit := ContentRegistry.get_item(StringName(cid))
			cparts.append("%s x%d" % [cit.display_name if cit != null else cid, int(cons[cid])])
		var clbl := Label.new()
		clbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		clbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
		clbl.text = "Will Consume: " + ", ".join(cparts)
		rv.add_child(clbl)

		var crow := HBoxContainer.new()
		rv.add_child(crow)
		var conf := Button.new()
		conf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		conf.text = "Confirm Experiment"
		conf.pressed.connect(func() -> void:
			var res := CampaignState.commit_experiment_v3(_slot_a, _qty_a, _slot_b, _qty_b, _selected_protocol)
			_clear_bench_state()
			_lab_feedback = String(res.get("message", "Discovery unlocked."))
			_rebuild_station()
		)
		crow.add_child(conf)
		var can := Button.new()
		can.text = "Cancel"
		can.pressed.connect(func() -> void:
			_pending_eval.clear()
			_lab_feedback = "Experiment cancelled. No samples consumed."
			_rebuild_station()
		)
		crow.add_child(can)


func _make_bench_slot_box(title_txt: String, item_id: String, qty: int, is_slot_a: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	p.add_child(v)
	var item := ContentRegistry.get_item(StringName(item_id)) if item_id != "" else null
	var avail := CampaignState.get_secured_quantity(item_id) if item_id != "" else 0
	var lbl := Label.new()
	lbl.text = "%s: %s\nSelected: %d (Have: %d)" % [title_txt, item.display_name if item != null else "(Empty)", qty if item != null else 0, avail]
	v.add_child(lbl)
	var qrow := HBoxContainer.new()
	v.add_child(qrow)
	var minus_b := Button.new()
	minus_b.text = "-"
	minus_b.disabled = (item == null or qty <= 1)
	minus_b.pressed.connect(func() -> void:
		if is_slot_a: _qty_a = maxi(1, _qty_a - 1)
		else: _qty_b = maxi(1, _qty_b - 1)
		_pending_eval.clear()
		_rebuild_station()
	)
	qrow.add_child(minus_b)
	var plus_b := Button.new()
	plus_b.text = "+"
	plus_b.disabled = (item == null or qty >= avail)
	plus_b.pressed.connect(func() -> void:
		if is_slot_a: _qty_a = mini(avail, _qty_a + 1)
		else: _qty_b = mini(avail, _qty_b + 1)
		_pending_eval.clear()
		_rebuild_station()
	)
	qrow.add_child(plus_b)
	var clear_b := Button.new()
	clear_b.text = "Clear"
	clear_b.disabled = (item == null)
	clear_b.pressed.connect(func() -> void:
		if is_slot_a: _slot_a = ""; _qty_a = 1
		else: _slot_b = ""; _qty_b = 1
		_pending_eval.clear()
		_rebuild_station()
	)
	qrow.add_child(clear_b)
	return p


func _get_sorted_bench_input_ids() -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for sid in CampaignState.secured_samples.keys():
		if int(CampaignState.secured_samples[sid]) > 0:
			var it := ContentRegistry.get_item(StringName(sid))
			if it != null and it.can_be_used_as_experiment_input:
				seen[String(sid)] = true
				out.append(String(sid))
	for rid in CampaignState.secured_resources.keys():
		if int(CampaignState.secured_resources[rid]) > 0 and not seen.has(String(rid)):
			var it := ContentRegistry.get_item(StringName(rid))
			if it != null and it.can_be_used_as_experiment_input:
				out.append(String(rid))
	out.sort()
	return out


func _find_history_entry(norm_key: String) -> Dictionary:
	for entry in CampaignState.experiment_history:
		if String(entry.get("key", "")) == norm_key:
			return entry
	return {}


func _build_lab_fabrication_tab(parent: Control) -> void:
	var cols := HBoxContainer.new()
	cols.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 10)
	parent.add_child(cols)

	# Left: Discovered Blueprints & Mutation Installation
	var lp := PanelContainer.new()
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	lp.add_child(lv)

	var mh := Label.new()
	mh.text = "BODY MUTATIONS & BLUEPRINTS"
	mh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	lv.add_child(mh)

	if CampaignState.unlocked_mutations.has("conductive_graft"):
		if CampaignState.has_mutation("conductive_graft"):
			var ml := Label.new()
			ml.text = "Conductive Graft: INSTALLED (Melee applies Charged 2t; +1 Elec hazard dmg)"
			ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ml.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
			lv.add_child(ml)
		else:
			var acc := Button.new()
			acc.text = "Install Conductive Graft (Free, Permanent)"
			acc.pressed.connect(func() -> void:
				CampaignState.install_mutation("conductive_graft")
				_craft_feedback = "Conductive Graft installed."
				_rebuild_station()
			)
			lv.add_child(acc)

	var filt := CheckBox.new()
	filt.text = "Show Locked Blueprints"
	filt.button_pressed = _show_locked_crafts
	filt.toggled.connect(func(on: bool) -> void:
		_show_locked_crafts = on
		_rebuild_station()
	)
	lv.add_child(filt)

	for cr: CraftingRecipeData in ContentRegistry.get_all_crafting_recipes():
		var unlocked := CampaignState.is_blueprint_unlocked(String(cr.required_blueprint_id))
		if not unlocked and not _show_locked_crafts:
			continue
		var cid := String(cr.id)
		var b := Button.new()
		b.text = "%s%s" % [cr.display_name, "" if unlocked else " [Locked]"]
		if _selected_craft_id == cid:
			b.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
		b.pressed.connect(func() -> void:
			_selected_craft_id = cid
			_craft_feedback = ""
			_rebuild_station()
		)
		lv.add_child(b)

	# Right: Selected Fabrication Detail
	var rp := PanelContainer.new()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rp.add_child(rv)

	var rh := Label.new()
	rh.text = "FABRICATION DETAIL"
	rh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	rv.add_child(rh)

	var sel_cr := ContentRegistry.get_crafting_recipe(StringName(_selected_craft_id)) if _selected_craft_id != "" else null
	if sel_cr == null:
		var all_cr := ContentRegistry.get_all_crafting_recipes()
		for cr in all_cr:
			if CampaignState.is_blueprint_unlocked(String(cr.required_blueprint_id)):
				sel_cr = cr
				_selected_craft_id = String(cr.id)
				break

	if sel_cr == null:
		var none_lbl := Label.new()
		none_lbl.text = "Discover a manufacturing blueprint on the Experiment Bench first."
		none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		rv.add_child(none_lbl)
	else:
		var lines: Array[String] = [
			"%s (%s)" % [sel_cr.display_name, String(sel_cr.output_kind).capitalize()],
			sel_cr.description,
			"Credit Fee: %d Cr (Have %d)" % [sel_cr.credit_cost, CampaignState.campaign_credits],
		]
		for in_id in sel_cr.inputs.keys():
			var it := ContentRegistry.get_item(StringName(in_id))
			lines.append("Input: %s x%d (Have %d)" % [it.display_name if it != null else in_id, int(sel_cr.inputs[in_id]), CampaignState.get_secured_quantity(String(in_id))])
		if sel_cr.source_hint != "":
			lines.append("Hint: " + sel_cr.source_hint)
		var det := Label.new()
		det.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		det.text = "\n".join(lines)
		rv.add_child(det)

		var st := CampaignState.get_crafting_status(String(sel_cr.id))
		var cbtn := Button.new()
		cbtn.text = "Craft %s (%d Cr)" % [sel_cr.display_name, sel_cr.credit_cost]
		cbtn.disabled = not bool(st.get("ok", false))
		var cap_cr := String(sel_cr.id)
		cbtn.pressed.connect(func() -> void:
			var r := CampaignState.craft_recipe(cap_cr)
			_craft_feedback = String(r.get("message", r.get("reason", "")))
			_rebuild_station()
		)
		rv.add_child(cbtn)
		if not bool(st.get("ok", false)):
			var err_l := Label.new()
			err_l.text = String(st.get("reason", ""))
			err_l.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
			rv.add_child(err_l)

	if _craft_feedback != "":
		var fb := Label.new()
		fb.text = _craft_feedback
		fb.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
		rv.add_child(fb)


func _build_lab_notebook_tab(parent: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 6)
	parent.add_child(vbox)

	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 4)
	vbox.add_child(frow)
	for fopt in [["All", "all"], ["Discoveries", "DISCOVERY"], ["Observations", "OBSERVATION"], ["No Result", "NO_STABLE_RESULT"]]:
		var b := Button.new()
		b.text = String(fopt[0])
		var val := String(fopt[1])
		if _notebook_filter_result == val:
			b.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
		b.pressed.connect(func() -> void:
			_notebook_filter_result = val
			_rebuild_station()
		)
		frow.add_child(b)

	var nb := RichTextLabel.new()
	nb.bbcode_enabled = true
	nb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(nb)

	var lines: Array[String] = []
	lines.append("[b]DISCOVERED RESEARCH (%d)[/b]" % CampaignState.unlocked_recipes.size())
	if CampaignState.unlocked_recipes.is_empty():
		lines.append("  None discovered yet.")
	else:
		for rid in CampaignState.unlocked_recipes:
			var r := ContentRegistry.get_recipe(StringName(rid))
			lines.append("  - %s" % (r.display_name if r != null else rid))

	lines.append("\n[b]EXPERIMENT LOG[/b]")
	var shown := 0
	for entry in CampaignState.experiment_history:
		var oc := String(entry.get("outcome", ""))
		if _notebook_filter_result != "all" and oc != _notebook_filter_result:
			continue
		if _notebook_filter_proto != "all" and String(entry.get("protocol", "")) != _notebook_filter_proto:
			continue
		shown += 1
		var ia := ContentRegistry.get_item(StringName(entry.get("a", "")))
		var ib := ContentRegistry.get_item(StringName(entry.get("b", "")))
		lines.append("  - [%s] %s x%d + %s x%d (%s): %s" % [
			oc,
			ia.display_name if ia != null else String(entry.get("a", "")), int(entry.get("qty_a", 1)),
			ib.display_name if ib != null else String(entry.get("b", "")), int(entry.get("qty_b", 1)),
			String(entry.get("protocol", "standard_assay")),
			String(entry.get("result", ""))
		])
	if shown == 0:
		lines.append("  No matching entries.")

	lines.append("\n[b]BESTIARY SPECIMEN LINKS[/b]")
	for en: ActorData in ContentRegistry.actors.values():
		if en.id == &"player" or not CampaignState.discovered_entities.has(String(en.id)):
			continue
		var drops: Array[String] = []
		for d in en.drop_table:
			var it := ContentRegistry.get_item(StringName(d.get("item_id", "")))
			if it != null:
				drops.append(it.display_name)
		lines.append("  - %s: %s" % [en.display_name, ", ".join(drops) if not drops.is_empty() else "None"])

	lines.append("\n[b]TEXTS & ANOMALIES[/b]")
	lines.append("  Archive Tablet: %s (Library station)" % (
		"Deciphered -> Arcane Pulse unlocked" if CampaignState.deciphered_tablets.has("archive_tablet") else (
			"Recovered (Ready to decipher in Library)" if CampaignState.archive_tablets.has("archive_tablet") else "Undiscovered"
		)
	))
	nb.text = "\n".join(lines)


func _assign_sample_slot(sid: String) -> void:
	if _slot_a == "":
		_slot_a = sid
		_qty_a = 1
	elif _slot_b == "":
		_slot_b = sid
		_qty_b = 1
	else:
		_slot_a = _slot_b
		_qty_a = _qty_b
		_slot_b = sid
		_qty_b = 1
	_pending_eval.clear()
	_lab_feedback = ""
	_rebuild_station()


func _build_medical_view() -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_container.add_child(hbox)

	# LEFT: Attributes & Level-Up Allocation
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	hbox.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	left.add_child(lv)
	var lh := Label.new()
	lh.text = "ATTRIBUTES & LEVEL PROGRESSION"
	lh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	lv.add_child(lh)

	var summary := CampaignState.get_character_build_summary()
	var lstats := Label.new()
	lstats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lstats.text = "Operative Level %d (XP %d / %d)\nUnspent Attribute Points: %d\n\nStrength: %d (Handling & Physical Power)\nSpeed: %d (%d%% Action Delay)\nStamina: %d (%d Max Stamina, %d Max HP)\n\nExpeditions Completed: %d" % [
		CampaignState.player_level, CampaignState.player_xp, CampaignState.get_xp_for_next_level(),
		CampaignState.unspent_attribute_points,
		CampaignState.player_strength,
		CampaignState.player_speed, int(summary.get("action_delay_pct", 100)),
		CampaignState.player_stamina_attr, CampaignState.get_max_stamina(), CampaignState.get_max_hp(),
		CampaignState.expeditions_completed,
	]
	lv.add_child(lstats)

	for attr_id in ["strength", "speed", "stamina"]:
		var ab := Button.new()
		ab.text = "Allocate +1 %s" % attr_id.capitalize()
		ab.disabled = (CampaignState.unspent_attribute_points <= 0)
		var cap_a: String = attr_id
		ab.pressed.connect(func() -> void:
			var res := CampaignState.spend_attribute_point(cap_a)
			_medical_feedback = "Raised %s to %d." % [cap_a.capitalize(), (CampaignState.player_strength if cap_a == "strength" else (CampaignState.player_speed if cap_a == "speed" else CampaignState.player_stamina_attr))] if bool(res.get("ok", false)) else String(res.get("reason", ""))
			_rebuild_station()
		)
		lv.add_child(ab)

	if _medical_feedback != "":
		var fb := Label.new()
		fb.text = _medical_feedback
		fb.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
		lv.add_child(fb)

	# RIGHT: Anatomical Integrity & Medical Recovery Bay
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	hbox.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right.add_child(rv)
	var rh := Label.new()
	rh.text = "ANATOMICAL STATUS & MEDICAL RECOVERY"
	rh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	rv.add_child(rh)

	var conds: Array = CampaignState.player_anatomy_dict.get("active_conditions", [])
	var injs: Array = CampaignState.player_anatomy_dict.get("injuries", [])
	var r_body := Label.new()
	r_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if conds.is_empty() and injs.is_empty():
		r_body.text = "All body regions and vital organs are operational.\n(Minor expedition wounds recover naturally between missions; armor durability must be repaired separately in the Armory.)"
		r_body.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
	else:
		var body_state := AnatomyState.from_dict(CampaignState.player_anatomy_dict) if not CampaignState.player_anatomy_dict.is_empty() else null
		var walk := MovementResolver.get_walk_timing_for(body_state, CampaignState.player_speed, true)
		var lines: Array[String] = ["Active expedition trauma & functional impairments (armor wear is separate in Armory):"]
		for inj in injs:
			lines.append("• %s (%s)" % [String(inj.get("title", "Injury")), String(inj.get("severity", "minor")).capitalize()])
			var prose := InjuryProse.describe_injury(inj)
			if prose != "":
				lines.append("  " + prose)
		for cid in conds:
			var ctext := BodyConditionResolver.describe_condition(String(cid))
			if String(cid) in ["leg_impaired", "neural_impairment"] and int(walk.get("percent", 0)) > 0:
				ctext += " Walk %d ticks instead of %d (+%d%%)." % [
					int(walk.get("ticks", 0)), int(walk.get("clean_ticks", 0)), int(walk.get("percent", 0))
				]
			lines.append("• " + ctext)
		r_body.text = "\n".join(lines)
		r_body.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	rv.add_child(r_body)

	var heal_btn := Button.new()
	heal_btn.text = "Treat All Injuries & Restore Vitals (HQ Medical Bay)" if (not conds.is_empty() or not injs.is_empty()) else "Operative Operational (No Injuries)"
	heal_btn.disabled = conds.is_empty() and injs.is_empty()
	heal_btn.pressed.connect(func() -> void:
		CampaignState.repair_player_anatomy_at_hq()
		_medical_feedback = "Anatomical trauma stabilized at HQ Medical Bay."
		_rebuild_station()
	)
	rv.add_child(heal_btn)

	rv.add_child(HSeparator.new())
	var prj := ContentRegistry.get_hq_project(&"hq_medical_recovery")
	if prj != null:
		var done := CampaignState.has_hq_project("hq_medical_recovery")
		var st := CampaignState.get_hq_project_status("hq_medical_recovery")
		var p_lbl := Label.new()
		p_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p_lbl.add_theme_font_size_override("font_size", 11)
		p_lbl.text = "%s: %s (%s)" % [prj.display_name, prj.description, "Active" if done else "Project Board"]
		rv.add_child(p_lbl)
		if not done and bool(st.get("ok", false)):
			var pb := Button.new()
			pb.text = "Fund %s (%d Cr)" % [prj.display_name, prj.credit_cost]
			pb.pressed.connect(func() -> void:
				var res := CampaignState.purchase_hq_project("hq_medical_recovery")
				_medical_feedback = String(res.get("message", res.get("reason", "")))
				_rebuild_station()
			)
			rv.add_child(pb)


func _build_library_view() -> void:
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_container.add_child(cols)

	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(210, 0)
	left.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(left)
	var lv := VBoxContainer.new()
	left.add_child(lv)
	var lh := Label.new()
	lh.text = "RECOVERED TEXTS"
	lh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	lv.add_child(lh)

	var has_tablet := CampaignState.archive_tablets.has("archive_tablet")
	var is_deciphered := CampaignState.deciphered_tablets.has("archive_tablet")
	if not has_tablet:
		var empty := Label.new()
		empty.text = "No recovered texts.\nDefeat the Rooted Custodian and collect the Archive Tablet."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		lv.add_child(empty)
	else:
		var tbtn := Button.new()
		tbtn.text = "Archive Tablet (%s)" % ("Deciphered" if is_deciphered else "Undeciphered")
		lv.add_child(tbtn)

	var mid := PanelContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(mid)
	var mv := VBoxContainer.new()
	mid.add_child(mv)
	var mh := Label.new()
	mh.text = "TEXT DETAILS"
	mh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	mv.add_child(mh)
	var mbody := Label.new()
	mbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not has_tablet:
		mbody.text = "Select a recovered tablet to inspect and decipher its notation."
	else:
		mbody.text = "Title: Archive Tablet\nSource: The Rooted Custodian (Central Chamber)\nStatus: %s\n\nEtched slate-alloy tablet inscribed with geometric resonance notation." % ("Deciphered" if is_deciphered else "Undeciphered")
	mv.add_child(mbody)

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	var rh := Label.new()
	rh.text = "TRANSLATION & FIELD DOSSIER"
	rh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	rv.add_child(rh)

	if has_tablet and not is_deciphered:
		var dbtn := Button.new()
		dbtn.text = "Decipher Archive Tablet (Free)"
		dbtn.pressed.connect(func() -> void:
			if CampaignState.decipher_tablet("archive_tablet"):
				CampaignState.award_xp(25, "Deciphered Archive Tablet")
		)
		rv.add_child(dbtn)
	elif is_deciphered:
		var sp := Label.new()
		sp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sp.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
		sp.text = "DECIPHERED: Annex Quarantine Manifesto\n\nTechnical containment schematics recovered (+25 XP)."
		rv.add_child(sp)
	else:
		var locked := Label.new()
		locked.text = "Recover the Archive Tablet from the Central Chamber to decipher its technical records."
		locked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		locked.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		rv.add_child(locked)

	rv.add_child(HSeparator.new())
	var dos_hdr := Label.new()
	dos_hdr.text = "DISCOVERED ENEMY ANATOMY DOSSIER"
	dos_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	rv.add_child(dos_hdr)
	if CampaignState.discovered_enemy_anatomy.is_empty():
		var emp := Label.new()
		emp.text = "Inspect creatures during expeditions to populate species anatomy profiles."
		emp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		rv.add_child(emp)
	else:
		for sp_id in CampaignState.discovered_enemy_anatomy.keys():
			var act := ContentRegistry.get_actor(StringName(sp_id))
			var sp_lbl := Label.new()
			sp_lbl.add_theme_font_size_override("font_size", 11)
			sp_lbl.text = "• %s — %s" % [act.display_name if act != null else sp_id, String(CampaignState.discovered_enemy_anatomy[sp_id]).capitalize()]
			rv.add_child(sp_lbl)

	if _library_feedback != "":
		var lfb := Label.new()
		lfb.text = _library_feedback
		lfb.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
		rv.add_child(lfb)


func _build_prepare_expedition_view() -> void:
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_container.add_child(outer)

	var hdr := Label.new()
	hdr.text = "EXPEDITION READINESS CHECK — THE MYCELIUM ANNEX"
	hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	outer.add_child(hdr)

	var check := CampaignState.validate_expedition_readiness()
	var errors: Array = check.get("errors", [])
	var warnings: Array = check.get("warnings", [])
	var summary: Dictionary = check.get("summary", {})
	var mods: Dictionary = summary.get("modules", {})

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 8)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.clip_contents = true
	outer.add_child(cols)

	# LEFT: Manifest Summary (scrollable so bottom action bar never clips at 1280x720)
	var lp := PanelContainer.new()
	lp.clip_contents = true
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_stretch_ratio = 1.0
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	cols.add_child(lp)
	var lscroll := ScrollContainer.new()
	lscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lp.add_child(lscroll)
	var mlbl := Label.new()
	mlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mlbl.add_theme_font_size_override("font_size", 11)
	var prots_p: Dictionary = summary.get("protection", {})
	mlbl.text = "DEPLOYMENT MANIFEST\nLevel %d | STR %d | SPD %d | STM %d\nBody Condition: %s | Max Stamina: %d\nPrimary Weapon: %s (%d base dmg)\nOffhand: %s\nArmor (%.1f kg): H=%s | B=%s | G=%s | F=%s\nMutation: %s\nModules: H=%s | T=%s | A=%s | L=%s\nMedkits: %d | Bandages: %d | Armor Patch: %d | Suppressant: %d" % [
		int(summary.get("level", 1)),
		int(summary.get("strength", 5)),
		int(summary.get("speed", 5)),
		int(summary.get("stamina_attr", 5)),
		String(summary.get("body_status_label", "Operational")),
		int(summary.get("max_stamina", 100)),
		String(summary.get("melee_weapon_name", "Arming Sword")),
		int(summary.get("next_run_melee_damage", 10)),
		String(summary.get("offhand_name", "(None)")),
		float(summary.get("armor_weight", 0.0)),
		String(prots_p.get("head", "-")),
		String(prots_p.get("body", "-")),
		String(prots_p.get("hands", "-")),
		String(prots_p.get("feet", "-")),
		String(summary.get("mutation_name", "None")),
		String(mods.get("head", "-")),
		String(mods.get("torso", "-")),
		String(mods.get("arm", "-")),
		String(mods.get("legs", "-")),
		int(CampaignState.hq_consumable_stock.get("field_medkit", 0)),
		int(CampaignState.hq_consumable_stock.get("hemostatic_bandage", 0)),
		int(CampaignState.hq_consumable_stock.get("armor_repair_kit", 0)),
		int(CampaignState.hq_consumable_stock.get("spore_suppressant", 0)),
	]
	lscroll.add_child(mlbl)

	# RIGHT: Errors & Warnings
	var rp := PanelContainer.new()
	rp.clip_contents = true
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.size_flags_stretch_ratio = 0.9
	rp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_ACCENT_RED if not errors.is_empty() else UIThemeHelper.COL_BORDER, 8))
	cols.add_child(rp)
	var rscroll := ScrollContainer.new()
	rscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rp.add_child(rscroll)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 6)
	rscroll.add_child(rv)

	var rh := Label.new()
	rh.text = "PRE-DEPARTURE DIAGNOSTICS"
	rh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	rv.add_child(rh)

	if errors.is_empty() and warnings.is_empty():
		var ok_l := Label.new()
		ok_l.text = "All readiness checks green. Loadout, stocks, and research queues look clean."
		ok_l.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
		ok_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rv.add_child(ok_l)
	else:
		for err in errors:
			var el := Label.new()
			el.text = "BLOCKER: " + String(err)
			el.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_RED)
			el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rv.add_child(el)
		for warn in warnings:
			var wl := Label.new()
			wl.text = "WARNING: " + String(warn)
			wl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
			wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rv.add_child(wl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	outer.add_child(btn_row)

	var back_b := Button.new()
	back_b.text = "Overview"
	back_b.pressed.connect(func() -> void:
		_current_station = Station.HUB
		_rebuild_station()
	)
	btn_row.add_child(back_b)

	var fix_arm := Button.new()
	fix_arm.text = "Armory"
	fix_arm.pressed.connect(func() -> void:
		_current_station = Station.ARMORY
		_rebuild_station()
	)
	btn_row.add_child(fix_arm)

	var fix_med := Button.new()
	fix_med.text = "Medical Bay"
	fix_med.pressed.connect(func() -> void:
		_current_station = Station.MEDICAL
		_rebuild_station()
	)
	btn_row.add_child(fix_med)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_child(sp)

	var launch_b := Button.new()
	launch_b.text = "CONFIRM & DESCEND -> ANNEX"
	launch_b.disabled = not bool(check.get("ok", false))
	launch_b.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.14, 0.24, 0.22), UIThemeHelper.COL_ACCENT_CYAN, 6))
	launch_b.pressed.connect(func() -> void:
		CampaignState.pending_notifications.clear()
		SaveManager.save_campaign()
		SceneRouter.go_to_dungeon()
	)
	btn_row.add_child(launch_b)

	# Middle panel insertion: Facility Briefing + 3 Field Orders + No Order
	var manifest := CampaignState.prepare_expedition_briefing()
	var mid_p := PanelContainer.new()
	mid_p.clip_contents = true
	mid_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_p.size_flags_stretch_ratio = 1.1
	mid_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_p.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_ACCENT_CYAN, 8))
	cols.add_child(mid_p)
	cols.move_child(mid_p, 1)
	var mscroll := ScrollContainer.new()
	mscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_p.add_child(mscroll)
	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_theme_constant_override("separation", 4)
	mscroll.add_child(mv)

	var mhdr := Label.new()
	mhdr.text = "EXPEDITION BRIEFING & FIELD ORDERS"
	mhdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	mv.add_child(mhdr)

	var inc_id := String(manifest.get("incident_id", "incident_routine_operations"))
	var inc_res := ContentRegistry.get_incident(StringName(inc_id))
	var brief_lbl := Label.new()
	brief_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief_lbl.add_theme_font_size_override("font_size", 11)
	brief_lbl.text = "Route: %s\nIncident: %s\n  %s\n  Countermeasure: %s\nBranches: Bio (Fungal/Spores) | Mech (Drone/Salvage)" % [
		String(manifest.get("topology_name", "Split Wing")),
		inc_res.display_name if inc_res != null else "Routine Operations",
		inc_res.briefing_description if inc_res != null else "",
		inc_res.countermeasure_hint if inc_res != null else "None",
	]
	mv.add_child(brief_lbl)

	var sel_oid := String(manifest.get("field_order_id", ""))
	var no_btn := Button.new()
	no_btn.clip_text = true
	no_btn.text = "No Field Order%s" % (" [Selected]" if sel_oid == "" else "")
	no_btn.disabled = (sel_oid == "")
	no_btn.pressed.connect(func() -> void:
		CampaignState.select_briefing_field_order("")
		_rebuild_station()
	)
	mv.add_child(no_btn)

	for oid_v in manifest.get("offered_order_ids", []):
		var oid := String(oid_v)
		var fo := ContentRegistry.get_field_order(StringName(oid))
		if fo == null:
			continue
		var is_sel := (sel_oid == oid)
		var ob := Button.new()
		ob.clip_text = true
		ob.text = "%s (%s | +%d Cr)%s" % [fo.display_name, fo.risk_label, fo.reward_credits, " [ACTIVE]" if is_sel else ""]
		ob.tooltip_text = "%s\nRoute: %s" % [fo.objective_summary, fo.route_requirement_text]
		ob.disabled = is_sel
		var cap_oid: String = oid
		ob.pressed.connect(func() -> void:
			CampaignState.select_briefing_field_order(cap_oid)
			_rebuild_station()
		)
		mv.add_child(ob)


func _build_archive_view() -> void:
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_station_container.add_child(cols)

	# LEFT: Last 10 Completed Expeditions
	var lp := PanelContainer.new()
	lp.custom_minimum_size = Vector2(360, 0)
	lp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	lp.add_child(lv)

	var lhdr := Label.new()
	lhdr.text = "EXPEDITION ARCHIVE (LAST 10 RUNS)"
	lhdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	lv.add_child(lhdr)

	var arch := CampaignState.expedition_archive
	if arch.is_empty():
		var emp := Label.new()
		emp.text = "No completed expeditions archived yet. Complete a run to record debrief telemetry here."
		emp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		lv.add_child(emp)
		return

	if _selected_archive_idx >= arch.size():
		_selected_archive_idx = 0

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(scroll)
	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override("separation", 4)
	scroll.add_child(list_v)

	for i in range(arch.size()):
		var entry: Dictionary = arch[i]
		var out_str := "EXTRACTED" if String(entry.get("outcome", "died")) == "extracted" else "LOST"
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = "#%d [%s] — %s (%s)" % [
			int(entry.get("expedition_number", i + 1)),
			out_str,
			String(entry.get("topology_name", "Split Wing")),
			String(entry.get("incident_name", "Routine")),
		]
		if i == _selected_archive_idx:
			b.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
		var cap_idx: int = i
		b.pressed.connect(func() -> void:
			_selected_archive_idx = cap_idx
			_rebuild_station()
		)
		list_v.add_child(b)

	# RIGHT: Selected Run Details
	var rp := PanelContainer.new()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 10))
	cols.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rp.add_child(rv)

	var sel: Dictionary = arch[_selected_archive_idx]
	var rh := Label.new()
	rh.text = "EXPEDITION #%d RECORD (%s)" % [
		int(sel.get("expedition_number", 1)),
		"EXTRACTED" if String(sel.get("outcome", "")) == "extracted" else "EMERGENCY RECOVERY"
	]
	rh.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	rv.add_child(rh)

	var det := Label.new()
	det.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var samples: Dictionary = sel.get("samples_secured", {})
	var s_parts: Array[String] = []
	for sk in samples.keys():
		s_parts.append("%s x%d" % [String(sk), int(samples[sk])])
	det.text = "Seed: %d (Gen v%d)\nTopology: %s\nBranch Selected: %s\nBoss Arena Variant: %s\nFacility Incident: %s\nField Order: %s (%s, +%d Cr)\n\nRooms Visited: %d / %d\nOptional Rooms: %s\nEnemies Defeated: %d | Rooted Custodian: %s\nCredits Banked: +%d | Lost: %d\nSamples Secured: %s\nHighlights: %s" % [
		int(sel.get("run_seed", 0)),
		int(sel.get("generation_version", 1)),
		String(sel.get("topology_name", "")),
		String(sel.get("selected_branch", "Standard")),
		String(sel.get("boss_arena_variant_id", "")),
		String(sel.get("incident_name", "")),
		String(sel.get("field_order_name", "None")),
		"Complete" if bool(sel.get("field_order_completed", false)) else "Incomplete",
		int(sel.get("field_order_payout", 0)),
		(sel.get("rooms_visited", []) as Array).size(),
		int(sel.get("total_rooms_in_run", 13)),
		", ".join(sel.get("optional_rooms_entered", [])) if not (sel.get("optional_rooms_entered", []) as Array).is_empty() else "None",
		int(sel.get("enemies_defeated", 0)),
		"Defeated" if bool(sel.get("boss_defeated", false)) else "Active",
		int(sel.get("credits_banked", 0)),
		int(sel.get("credits_lost", 0)),
		", ".join(s_parts) if not s_parts.is_empty() else "None",
		" | ".join(sel.get("highlights", [])) if not (sel.get("highlights", []) as Array).is_empty() else "None",
	]
	rv.add_child(det)
