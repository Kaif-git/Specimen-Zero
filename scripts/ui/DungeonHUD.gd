class_name DungeonHUD
extends CanvasLayer

signal interact_option_chosen(option: Dictionary)
signal modal_visibility_changed(is_open: bool)
signal weapon_art_pressed(art_id: StringName)
signal recover_stamina_pressed
signal inspect_region_chosen(region_id: String)
signal body_inspector_button_pressed
signal level_up_attribute_chosen(attr_id: String)
signal wait_button_pressed
signal interact_button_pressed
signal medkit_button_pressed
signal smoke_button_pressed
signal suppressant_button_pressed
signal map_button_pressed
signal capture_tool_pressed(tool_id: StringName)
signal run_toggle_pressed
signal dash_button_pressed

var _root: Control
var _hud_blocking_panels: Array[Control] = []
var _hp_label: Label
var _hp_bar: ProgressBar
var _stamina_label: Label
var _stamina_bar: ProgressBar
var _level_label: Label
var _body_badge_btn: Button
var _run_badge_btn: Button
var _dash_btn: Button
var _credits_label: Label
var _cargo_meta_label: Label
var _status_row: HBoxContainer
var _room_label: Label
var _turn_label: Label
var _order_tracker_label: Label
var _timeline_btn: Button
var _timeline_panel: PanelContainer
var _timeline_lbl: Label
var _diag_panel: PanelContainer
var _diag_lbl: Label

var _inspect_panel: PanelContainer
var _inspect_title: Label
var _inspect_meta: Label
var _inspect_desc: Label
var _inspect_regions_row: HBoxContainer
var _inspect_actions_row: HBoxContainer

var _log_label: Label
var _log_history_panel: PanelContainer
var _log_history_text: RichTextLabel
var _log_entries: Array[String] = []

var _arts_row: HBoxContainer
var _art_btns: Dictionary = {} # art_id -> Button
var _weapon_name_lbl: Label
var _recover_btn: Button
var _medkit_btn: Button
var _smoke_btn: Button
var _suppressant_btn: Button
var _capture_tool_btn: Button
var _wait_btn: Button
var _interact_btn: Button
var _map_btn: Button
var _inv_btn: Button
var _body_btn: Button

var _context_panel: PanelContainer
var _context_label: Label

var _onboarding_panel: PanelContainer
var _onboarding_label: Label

var _target_banner: PanelContainer
var _target_banner_label: RichTextLabel
var _target_zone_row: HBoxContainer
var _threat_panel: PanelContainer
var _threat_lbl: RichTextLabel
var _threat_stack_btn: Button
var _threat_cycle_idx: int = 0
var _show_all_arts: bool = false

var _selected_action_kind: StringName = &""
var _selected_action_id: StringName = &""

var _interact_modal: PanelContainer
var _interact_list: VBoxContainer

var _readable_modal: PanelContainer
var _readable_title: Label
var _readable_body: Label

var _inventory_modal: PanelContainer
var _inv_tab_content: RichTextLabel
var _inv_weapon_bar: HBoxContainer
var _inv_current_tab: int = 0

var _shop_modal: PanelContainer
var _shop_credits_lbl: Label
var _shop_list: VBoxContainer
var _shop_feedback_lbl: Label

var _map_modal: PanelContainer
var _map_canvas: Control

var _pause_modal: PanelContainer
var _controls_modal: PanelContainer
var _body_modal: PanelContainer
var _body_anatomy_view: AnatomyDiagramView
var _body_stats_lbl: RichTextLabel
var _body_view_mode: int = 0 # 0 = Diagram, 1 = Stat Breakdowns
var _body_diagram_btn: Button
var _body_stats_btn: Button
var _body_levelup_row: HBoxContainer
var _enemy_anatomy_modal: PanelContainer
var _enemy_anatomy_view: AnatomyDiagramView
var _enemy_modal_tabs_row: HBoxContainer
var _enemy_modal_text: RichTextLabel
var _enemy_modal_tab: int = 1 # 0=Overview,1=Anatomy,2=Organs,3=Mutations,4=Injuries,5=Timeline,6=Debug
var _inspected_enemy_ref: Actor = null
var _inspected_snapshot_ref: Dictionary = {}
var _status_detail_modal: PanelContainer
var _status_detail_lbl: RichTextLabel
var _hit_feedback_panel: PanelContainer
var _hit_feedback_lbl: RichTextLabel
var _hit_feedback_seq: int = 0
var _hit_flash_overlay: ColorRect
var _selected_precision_region: String = ""
var _run_mode_active: bool = false

var _cached_player: Actor
var _cached_turn: int = 0
var _cached_room: String = ""


func _ready() -> void:
	layer = 10
	_build_ui()
	_apply_theme_and_scale()
	CampaignState.settings_changed.connect(_apply_theme_and_scale)


func _apply_theme_and_scale() -> void:
	if is_instance_valid(_root):
		_root.theme = UIThemeHelper.build_theme()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# 1. Top-Left: Condition (HP, Stamina, Run/Dash, Body, Active Statuses)
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(8, 8)
	tl_panel.custom_minimum_size = Vector2(218, 0)
	_root.add_child(tl_panel)
	_hud_blocking_panels.append(tl_panel)
	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 3)
	tl_panel.add_child(tl_box)

	var hp_row := HBoxContainer.new()
	tl_box.add_child(hp_row)
	_hp_label = Label.new()
	_hp_label.text = "HP 100/100"
	_hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_child(_hp_label)
	_credits_label = Label.new()
	_credits_label.text = "0 Cr"
	_credits_label.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	hp_row.add_child(_credits_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(204, 8)
	_hp_bar.show_percentage = false
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.11, 0.12, 0.16, 1.0)
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.24, 0.80, 0.48, 1.0)
	_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	tl_box.add_child(_hp_bar)

	var st_row := HBoxContainer.new()
	tl_box.add_child(st_row)
	_stamina_label = Label.new()
	_stamina_label.text = "STM 100/100"
	_stamina_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stamina_label.add_theme_font_size_override("font_size", 10)
	_stamina_label.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	st_row.add_child(_stamina_label)
	_level_label = Label.new()
	_level_label.text = "Lvl 1"
	_level_label.add_theme_font_size_override("font_size", 10)
	_level_label.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
	st_row.add_child(_level_label)

	_stamina_bar = ProgressBar.new()
	_stamina_bar.custom_minimum_size = Vector2(204, 6)
	_stamina_bar.show_percentage = false
	var stm_bg := StyleBoxFlat.new()
	stm_bg.bg_color = Color(0.11, 0.12, 0.16, 1.0)
	var stm_fill := StyleBoxFlat.new()
	stm_fill.bg_color = Color(0.24, 0.72, 0.88, 1.0)
	_stamina_bar.add_theme_stylebox_override("background", stm_bg)
	_stamina_bar.add_theme_stylebox_override("fill", stm_fill)
	tl_box.add_child(_stamina_bar)

	var body_row := HBoxContainer.new()
	body_row.add_theme_constant_override("separation", 4)
	tl_box.add_child(body_row)
	_body_badge_btn = Button.new()
	_body_badge_btn.text = "[B] Body"
	_body_badge_btn.focus_mode = Control.FOCUS_NONE
	_body_badge_btn.add_theme_font_size_override("font_size", 10)
	_body_badge_btn.pressed.connect(func() -> void: body_inspector_button_pressed.emit())
	body_row.add_child(_body_badge_btn)

	_run_badge_btn = Button.new()
	_run_badge_btn.text = "[R] RUN: OFF"
	_run_badge_btn.focus_mode = Control.FOCUS_NONE
	_run_badge_btn.add_theme_font_size_override("font_size", 10)
	_run_badge_btn.tooltip_text = "Toggle Run mode (R): move up to 3 clear cardinal cells per move"
	_run_badge_btn.pressed.connect(func() -> void: run_toggle_pressed.emit())
	body_row.add_child(_run_badge_btn)

	_dash_btn = Button.new()
	_dash_btn.text = "Dash (18)"
	_dash_btn.focus_mode = Control.FOCUS_NONE
	_dash_btn.add_theme_font_size_override("font_size", 10)
	_dash_btn.tooltip_text = "Dash [Shift+Dir / X]: 2-cell burst (18 Stm)"
	_dash_btn.pressed.connect(func() -> void: dash_button_pressed.emit())
	body_row.add_child(_dash_btn)

	_cargo_meta_label = Label.new()
	_cargo_meta_label.text = ""
	_cargo_meta_label.visible = false
	_cargo_meta_label.add_theme_font_size_override("font_size", 10)
	_cargo_meta_label.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	tl_box.add_child(_cargo_meta_label)

	_status_row = HBoxContainer.new()
	_status_row.add_theme_constant_override("separation", 6)
	tl_box.add_child(_status_row)

	# 2. Top-Center: Location, Turn & Active Objective
	var tc_panel := PanelContainer.new()
	tc_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tc_panel.offset_left = -210
	tc_panel.offset_right = 210
	tc_panel.offset_top = 8
	tc_panel.offset_bottom = 62
	tc_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(tc_panel)
	var tc_box := VBoxContainer.new()
	tc_box.alignment = BoxContainer.ALIGNMENT_CENTER
	tc_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc_panel.add_child(tc_box)
	_room_label = Label.new()
	_room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_label.text = "MYCELIUM ANNEX — Entry Vestibule"
	tc_box.add_child(_room_label)
	var turn_row := HBoxContainer.new()
	turn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	turn_row.add_theme_constant_override("separation", 6)
	turn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc_box.add_child(turn_row)
	_turn_label = Label.new()
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_label.add_theme_font_size_override("font_size", 10)
	_turn_label.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
	_turn_label.text = "Tick 0"
	turn_row.add_child(_turn_label)
	_timeline_btn = Button.new()
	_timeline_btn.text = "Queue"
	_timeline_btn.focus_mode = Control.FOCUS_NONE
	_timeline_btn.add_theme_font_size_override("font_size", 9)
	_timeline_btn.tooltip_text = "Toggle upcoming tick scheduler queue"
	_timeline_btn.pressed.connect(_toggle_timeline_strip)
	turn_row.add_child(_timeline_btn)

	_order_tracker_label = Label.new()
	_order_tracker_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_order_tracker_label.add_theme_font_size_override("font_size", 10)
	_order_tracker_label.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	_order_tracker_label.text = "Next: You (T0)"
	tc_box.add_child(_order_tracker_label)

	_timeline_panel = PanelContainer.new()
	_timeline_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_timeline_panel.offset_left = -210
	_timeline_panel.offset_right = 210
	_timeline_panel.offset_top = 64
	_timeline_panel.offset_bottom = 112
	_timeline_panel.visible = false
	_timeline_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timeline_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_DARK, UIThemeHelper.COL_BORDER_ACCENT, 5))
	_root.add_child(_timeline_panel)
	_timeline_lbl = Label.new()
	_timeline_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_timeline_lbl.add_theme_font_size_override("font_size", 9)
	_timeline_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timeline_panel.add_child(_timeline_lbl)

	# 3. Top-Right: Selected Target / Inspect Card
	_inspect_panel = PanelContainer.new()
	_inspect_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_inspect_panel.offset_left = -268
	_inspect_panel.offset_right = -8
	_inspect_panel.offset_top = 8
	_inspect_panel.offset_bottom = 204
	_inspect_panel.visible = false
	_root.add_child(_inspect_panel)
	_hud_blocking_panels.append(_inspect_panel)
	var ins_box := VBoxContainer.new()
	ins_box.add_theme_constant_override("separation", 4)
	_inspect_panel.add_child(ins_box)

	var ins_hdr := HBoxContainer.new()
	ins_box.add_child(ins_hdr)
	_inspect_title = Label.new()
	_inspect_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspect_title.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	ins_hdr.add_child(_inspect_title)
	var ins_close := Button.new()
	ins_close.text = "X"
	ins_close.focus_mode = Control.FOCUS_NONE
	ins_close.pressed.connect(func() -> void:
		clear_inspect_panel()
		var dc := get_parent() as DungeonController
		if dc != null and dc.player_controller != null:
			dc.player_controller.notify_inspect_closed()
	)
	ins_hdr.add_child(ins_close)

	_inspect_meta = Label.new()
	_inspect_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_meta.add_theme_font_size_override("font_size", 10)
	_inspect_meta.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	ins_box.add_child(_inspect_meta)

	_inspect_desc = Label.new()
	_inspect_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_desc.add_theme_font_size_override("font_size", 10)
	ins_box.add_child(_inspect_desc)

	_inspect_regions_row = HBoxContainer.new()
	_inspect_regions_row.add_theme_constant_override("separation", 3)
	_inspect_regions_row.visible = false
	ins_box.add_child(_inspect_regions_row)

	_inspect_actions_row = HBoxContainer.new()
	_inspect_actions_row.add_theme_constant_override("separation", 4)
	_inspect_actions_row.visible = false
	ins_box.add_child(_inspect_actions_row)

	# Onboarding compact prompt (sits cleanly below top-left, never obscures battlefield center)
	_onboarding_panel = PanelContainer.new()
	_onboarding_panel.position = Vector2(8, 134)
	_onboarding_panel.custom_minimum_size = Vector2(230, 0)
	_onboarding_panel.visible = false
	_onboarding_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_ACCENT_AMBER, 6))
	_root.add_child(_onboarding_panel)
	var ob_box := VBoxContainer.new()
	ob_box.add_theme_constant_override("separation", 3)
	_onboarding_panel.add_child(ob_box)
	_onboarding_label = Label.new()
	_onboarding_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_onboarding_label.custom_minimum_size = Vector2(215, 0)
	_onboarding_label.add_theme_font_size_override("font_size", 10)
	_onboarding_label.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT)
	ob_box.add_child(_onboarding_label)

	var ob_skip_row := HBoxContainer.new()
	ob_skip_row.alignment = BoxContainer.ALIGNMENT_END
	ob_box.add_child(ob_skip_row)
	var ob_skip := Button.new()
	ob_skip.text = "Skip Guide"
	ob_skip.focus_mode = Control.FOCUS_NONE
	ob_skip.pressed.connect(func() -> void:
		CampaignTutorial.skip_all()
		set_onboarding_prompt("")
	)
	ob_skip_row.add_child(ob_skip)

	# Bottom Row: Clean 3-column layout sized for 960x540+
	var bot_margin := MarginContainer.new()
	bot_margin.anchor_left = 0.0
	bot_margin.anchor_right = 1.0
	bot_margin.anchor_top = 1.0
	bot_margin.anchor_bottom = 1.0
	bot_margin.offset_left = 0
	bot_margin.offset_right = 0
	bot_margin.offset_top = -126
	bot_margin.offset_bottom = 0
	bot_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bot_margin.add_theme_constant_override("margin_left", 8)
	bot_margin.add_theme_constant_override("margin_right", 8)
	bot_margin.add_theme_constant_override("margin_bottom", 8)
	bot_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bot_margin)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 6)
	bot_row.alignment = BoxContainer.ALIGNMENT_END
	bot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_margin.add_child(bot_row)

	# 4. Bottom-Left: Event Log
	var bl_panel := PanelContainer.new()
	bl_panel.custom_minimum_size = Vector2(198, 0)
	bl_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	bot_row.add_child(bl_panel)
	_hud_blocking_panels.append(bl_panel)
	var bl_box := VBoxContainer.new()
	bl_box.add_theme_constant_override("separation", 2)
	bl_panel.add_child(bl_box)
	var log_hdr := HBoxContainer.new()
	bl_box.add_child(log_hdr)
	var log_t := Label.new()
	log_t.text = "EVENT LOG"
	log_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_t.add_theme_font_size_override("font_size", 10)
	log_t.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
	log_hdr.add_child(log_t)
	var hist_btn := Button.new()
	hist_btn.text = "History"
	hist_btn.focus_mode = Control.FOCUS_NONE
	hist_btn.pressed.connect(_toggle_log_history)
	log_hdr.add_child(hist_btn)

	_log_label = Label.new()
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.add_theme_font_size_override("font_size", 10)
	bl_box.add_child(_log_label)

	# 5. Bottom-Center: Grouped Action Bar (Physical / Ranged / Abilities / Supplies / Tools)
	var bc_wrap := VBoxContainer.new()
	bc_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bc_wrap.alignment = BoxContainer.ALIGNMENT_END
	bc_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.add_child(bc_wrap)

	var bc_panel := PanelContainer.new()
	bc_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_DARK, UIThemeHelper.COL_BORDER, 5))
	bc_wrap.add_child(bc_panel)
	_hud_blocking_panels.append(bc_panel)
	var bc_vbox := VBoxContainer.new()
	bc_vbox.add_theme_constant_override("separation", 3)
	bc_panel.add_child(bc_vbox)

	# Row 1: Equipped Weapon Arts (scrollable tray) + [F] Recover Stamina
	var row1 := HBoxContainer.new()
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	row1.add_theme_constant_override("separation", 3)
	bc_vbox.add_child(row1)

	_weapon_name_lbl = Label.new()
	_weapon_name_lbl.text = "Arming Sword"
	_weapon_name_lbl.add_theme_font_size_override("font_size", 10)
	_weapon_name_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	row1.add_child(_weapon_name_lbl)

	var arts_scroll := ScrollContainer.new()
	arts_scroll.custom_minimum_size = Vector2(360, 28)
	arts_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arts_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	arts_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	row1.add_child(arts_scroll)

	_arts_row = HBoxContainer.new()
	_arts_row.add_theme_constant_override("separation", 3)
	arts_scroll.add_child(_arts_row)

	var sep1 := VSeparator.new()
	row1.add_child(sep1)

	_recover_btn = Button.new()
	_recover_btn.text = "[F] Rest"
	_recover_btn.focus_mode = Control.FOCUS_NONE
	_recover_btn.tooltip_text = "Catch Breath [F]: Restore Stamina and stabilize posture (100 ticks)"
	_recover_btn.pressed.connect(func() -> void: recover_stamina_pressed.emit())
	row1.add_child(_recover_btn)

	# Row 2: Supplies (packed only) + Utility
	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_theme_constant_override("separation", 3)
	bc_vbox.add_child(row2)

	_medkit_btn = Button.new()
	_medkit_btn.text = "[H] Med (1)"
	_medkit_btn.focus_mode = Control.FOCUS_NONE
	_medkit_btn.tooltip_text = "Field Medkit: Restore HP (100 time)"
	_medkit_btn.pressed.connect(func() -> void: medkit_button_pressed.emit())
	row2.add_child(_medkit_btn)

	_smoke_btn = Button.new()
	_smoke_btn.text = "[G] Smoke"
	_smoke_btn.focus_mode = Control.FOCUS_NONE
	_smoke_btn.visible = false
	_smoke_btn.tooltip_text = "Smoke Canister: 3x3 sight-blocking cloud (1 turn)"
	_smoke_btn.pressed.connect(func() -> void: smoke_button_pressed.emit())
	row2.add_child(_smoke_btn)

	_suppressant_btn = Button.new()
	_suppressant_btn.text = "[J] Supp"
	_suppressant_btn.focus_mode = Control.FOCUS_NONE
	_suppressant_btn.visible = false
	_suppressant_btn.tooltip_text = "Spore Suppressant: Clears Spored (1 turn)"
	_suppressant_btn.pressed.connect(func() -> void: suppressant_button_pressed.emit())
	row2.add_child(_suppressant_btn)

	_capture_tool_btn = Button.new()
	_capture_tool_btn.text = "Stasis Net"
	_capture_tool_btn.focus_mode = Control.FOCUS_NONE
	_capture_tool_btn.visible = false
	_capture_tool_btn.pressed.connect(func() -> void: capture_tool_pressed.emit(&"field_stasis_net"))
	row2.add_child(_capture_tool_btn)

	var sep3 := VSeparator.new()
	row2.add_child(sep3)

	_interact_btn = Button.new()
	_interact_btn.text = "[E] Use"
	_interact_btn.focus_mode = Control.FOCUS_NONE
	_interact_btn.visible = false
	_interact_btn.pressed.connect(func() -> void: interact_button_pressed.emit())
	row2.add_child(_interact_btn)

	_wait_btn = Button.new()
	_wait_btn.text = "Wait"
	_wait_btn.focus_mode = Control.FOCUS_NONE
	_wait_btn.tooltip_text = "[Space] Wait 1 turn"
	_wait_btn.pressed.connect(func() -> void: wait_button_pressed.emit())
	row2.add_child(_wait_btn)

	_map_btn = Button.new()
	_map_btn.text = "[M] Map"
	_map_btn.focus_mode = Control.FOCUS_NONE
	_map_btn.pressed.connect(func() -> void: map_button_pressed.emit())
	row2.add_child(_map_btn)

	_inv_btn = Button.new()
	_inv_btn.text = "[P] Pack" if FeatureFlags.is_combat_first_mode() else "[I] Pack"
	_inv_btn.focus_mode = Control.FOCUS_NONE
	_inv_btn.visible = not FeatureFlags.is_combat_first_mode() or FeatureFlags.show_specimen_management_ui()
	_inv_btn.pressed.connect(toggle_inventory)
	row2.add_child(_inv_btn)

	_body_btn = Button.new()
	_body_btn.text = "[B] Body"
	_body_btn.focus_mode = Control.FOCUS_NONE
	_body_btn.pressed.connect(func() -> void: body_inspector_button_pressed.emit())
	row2.add_child(_body_btn)

	var help_btn := Button.new()
	help_btn.text = "[C] Controls"
	help_btn.focus_mode = Control.FOCUS_NONE
	help_btn.pressed.connect(toggle_controls_modal)
	row2.add_child(help_btn)

	# 6. Bottom-Right: Context Prompt
	var br_wrap := VBoxContainer.new()
	br_wrap.alignment = BoxContainer.ALIGNMENT_END
	br_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.add_child(br_wrap)

	_context_panel = PanelContainer.new()
	_context_panel.clip_contents = true
	_context_panel.custom_minimum_size = Vector2(180, 48)
	_context_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	br_wrap.add_child(_context_panel)
	_hud_blocking_panels.append(_context_panel)
	_context_label = Label.new()
	_context_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_context_label.add_theme_font_size_override("font_size", 10)
	_context_label.text = "WASD: Move | Click: Inspect | [E] Interact"
	_context_panel.add_child(_context_label)

	# Active Threat & Advisory Strip (top-center when not targeting; compact & non-blocking)
	_threat_panel = PanelContainer.new()
	_threat_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_threat_panel.offset_left = -225
	_threat_panel.offset_right = 195
	_threat_panel.offset_top = 66
	_threat_panel.offset_bottom = 112
	_threat_panel.visible = false
	_threat_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threat_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.08, 0.06, 0.07, 0.88), UIThemeHelper.COL_ACCENT_AMBER, 5))
	_root.add_child(_threat_panel)
	var th_hbox := HBoxContainer.new()
	th_hbox.add_theme_constant_override("separation", 6)
	th_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threat_panel.add_child(th_hbox)
	_threat_lbl = RichTextLabel.new()
	_threat_lbl.bbcode_enabled = true
	_threat_lbl.fit_content = true
	_threat_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_threat_lbl.add_theme_font_size_override("normal_font_size", 10)
	_threat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th_hbox.add_child(_threat_lbl)
	_threat_stack_btn = Button.new()
	_threat_stack_btn.text = "+0 threats"
	_threat_stack_btn.visible = false
	_threat_stack_btn.focus_mode = Control.FOCUS_NONE
	_threat_stack_btn.add_theme_font_size_override("font_size", 9)
	_threat_stack_btn.pressed.connect(func() -> void:
		_threat_cycle_idx += 1
		if _cached_player != null:
			_refresh_threat_strip(_cached_player)
	)
	th_hbox.add_child(_threat_stack_btn)

	# Targeting Banner & Forecast + Zone Selector (top-center lane, auto-expands cleanly)
	_target_banner = PanelContainer.new()
	_target_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_target_banner.offset_left = -245
	_target_banner.offset_right = 215
	_target_banner.offset_top = 66
	_target_banner.offset_bottom = 128
	_target_banner.visible = false
	_target_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_banner.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER_ACCENT, 5))
	_root.add_child(_target_banner)
	var tb_vbox := VBoxContainer.new()
	tb_vbox.add_theme_constant_override("separation", 3)
	tb_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_banner.add_child(tb_vbox)
	_target_banner_label = RichTextLabel.new()
	_target_banner_label.bbcode_enabled = true
	_target_banner_label.fit_content = true
	_target_banner_label.add_theme_font_size_override("normal_font_size", 10)
	_target_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb_vbox.add_child(_target_banner_label)
	_target_zone_row = HBoxContainer.new()
	_target_zone_row.add_theme_constant_override("separation", 4)
	_target_zone_row.visible = false
	tb_vbox.add_child(_target_zone_row)

	# Fullscreen brief hit vignette + crisp Hit Feedback Toast (v1.1 UX)
	_hit_flash_overlay = ColorRect.new()
	_hit_flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hit_flash_overlay.color = Color(0.92, 0.14, 0.14, 0.0)
	_hit_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_flash_overlay.visible = false
	_root.add_child(_hit_flash_overlay)

	_hit_feedback_panel = PanelContainer.new()
	_hit_feedback_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hit_feedback_panel.offset_left = -225
	_hit_feedback_panel.offset_right = 195
	_hit_feedback_panel.offset_top = 66
	_hit_feedback_panel.offset_bottom = 106
	_hit_feedback_panel.visible = false
	_hit_feedback_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_feedback_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.16, 0.05, 0.06, 0.94), Color(0.96, 0.34, 0.30, 0.95), 5))
	_root.add_child(_hit_feedback_panel)
	_hit_feedback_lbl = RichTextLabel.new()
	_hit_feedback_lbl.bbcode_enabled = true
	_hit_feedback_lbl.fit_content = true
	_hit_feedback_lbl.add_theme_font_size_override("normal_font_size", 10)
	_hit_feedback_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_feedback_panel.add_child(_hit_feedback_lbl)

	_build_modals()


func _build_modals() -> void:
	# Multi-interact selection modal
	_interact_modal = PanelContainer.new()
	_interact_modal.set_anchors_preset(Control.PRESET_CENTER)
	_interact_modal.offset_left = -170
	_interact_modal.offset_right = 170
	_interact_modal.offset_top = -110
	_interact_modal.offset_bottom = 110
	_interact_modal.visible = false
	_root.add_child(_interact_modal)
	var ivbox := VBoxContainer.new()
	_interact_modal.add_child(ivbox)
	var ititle := Label.new()
	ititle.text = "Choose Interaction"
	ititle.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	ivbox.add_child(ititle)
	_interact_list = VBoxContainer.new()
	ivbox.add_child(_interact_list)
	var icancel := Button.new()
	icancel.text = "Cancel"
	icancel.pressed.connect(_close_interact_modal)
	ivbox.add_child(icancel)

	# Readable terminal modal
	_readable_modal = PanelContainer.new()
	_readable_modal.set_anchors_preset(Control.PRESET_CENTER)
	_readable_modal.offset_left = -230
	_readable_modal.offset_right = 230
	_readable_modal.offset_top = -130
	_readable_modal.offset_bottom = 130
	_readable_modal.visible = false
	_root.add_child(_readable_modal)
	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 8)
	_readable_modal.add_child(rvbox)
	_readable_title = Label.new()
	_readable_title.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	rvbox.add_child(_readable_title)
	_readable_body = Label.new()
	_readable_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_readable_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvbox.add_child(_readable_body)
	var rclose := Button.new()
	rclose.text = "Close (0 turns)"
	rclose.pressed.connect(func() -> void:
		_readable_modal.visible = false
		_sync_modal_flag()
	)
	rvbox.add_child(rclose)

	# Inventory modal
	_inventory_modal = PanelContainer.new()
	_inventory_modal.set_anchors_preset(Control.PRESET_CENTER)
	_inventory_modal.offset_left = -270
	_inventory_modal.offset_right = 270
	_inventory_modal.offset_top = -180
	_inventory_modal.offset_bottom = 180
	_inventory_modal.visible = false
	_inventory_modal.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.055, 0.068, 0.095, 0.99), UIThemeHelper.COL_BORDER_ACCENT, 12))
	_root.add_child(_inventory_modal)
	var inv_vbox := VBoxContainer.new()
	inv_vbox.add_theme_constant_override("separation", 6)
	_inventory_modal.add_child(inv_vbox)

	var inv_hdr := HBoxContainer.new()
	inv_vbox.add_child(inv_hdr)
	var inv_title := Label.new()
	inv_title.text = "EXPEDITION INVENTORY (Paused)"
	inv_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_title.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	inv_hdr.add_child(inv_title)
	var inv_close := Button.new()
	inv_close.text = "Close [I]"
	inv_close.pressed.connect(toggle_inventory)
	inv_hdr.add_child(inv_close)

	var tabs := HBoxContainer.new()
	inv_vbox.add_child(tabs)
	var tab_names := ["Loadout & Gear", "Samples", "Supplies & Salvage", "Knowledge"]
	for idx in range(tab_names.size()):
		var b := Button.new()
		b.text = tab_names[idx]
		var captured: int = idx
		b.pressed.connect(func() -> void:
			_inv_current_tab = captured
			_refresh_inventory_tab()
		)
		tabs.add_child(b)

	_inv_weapon_bar = HBoxContainer.new()
	inv_vbox.add_child(_inv_weapon_bar)

	_inv_tab_content = RichTextLabel.new()
	_inv_tab_content.bbcode_enabled = true
	_inv_tab_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inv_vbox.add_child(_inv_tab_content)

	# Field Requisition Shop modal
	_shop_modal = PanelContainer.new()
	_shop_modal.set_anchors_preset(Control.PRESET_CENTER)
	_shop_modal.offset_left = -265
	_shop_modal.offset_right = 265
	_shop_modal.offset_top = -185
	_shop_modal.offset_bottom = 185
	_shop_modal.visible = false
	_root.add_child(_shop_modal)
	var svbox := VBoxContainer.new()
	svbox.add_theme_constant_override("separation", 6)
	_shop_modal.add_child(svbox)
	var shdr := HBoxContainer.new()
	svbox.add_child(shdr)
	var stitle := Label.new()
	stitle.text = "FIELD REQUISITION TERMINAL (Safe Room)"
	stitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stitle.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	shdr.add_child(stitle)
	var sclose := Button.new()
	sclose.text = "Close"
	sclose.pressed.connect(func() -> void:
		_shop_modal.visible = false
		_sync_modal_flag()
	)
	shdr.add_child(sclose)
	_shop_credits_lbl = Label.new()
	_shop_credits_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	svbox.add_child(_shop_credits_lbl)
	_shop_list = VBoxContainer.new()
	_shop_list.add_theme_constant_override("separation", 4)
	_shop_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svbox.add_child(_shop_list)
	_shop_feedback_lbl = Label.new()
	_shop_feedback_lbl.add_theme_font_size_override("font_size", 10)
	_shop_feedback_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
	svbox.add_child(_shop_feedback_lbl)

	# Discovered Dungeon Map modal
	_map_modal = PanelContainer.new()
	_map_modal.set_anchors_preset(Control.PRESET_CENTER)
	_map_modal.offset_left = -380
	_map_modal.offset_right = 380
	_map_modal.offset_top = -205
	_map_modal.offset_bottom = 205
	_map_modal.visible = false
	_map_modal.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.05, 0.06, 0.08, 1.0), UIThemeHelper.COL_BORDER_ACCENT, 12))
	_root.add_child(_map_modal)
	var mvbox := VBoxContainer.new()
	mvbox.add_theme_constant_override("separation", 6)
	_map_modal.add_child(mvbox)
	var mhdr := HBoxContainer.new()
	mvbox.add_child(mhdr)
	var mtitle := Label.new()
	mtitle.text = "MYCELIUM ANNEX — DISCOVERED SECTORS"
	mtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mtitle.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	mhdr.add_child(mtitle)
	var mclose := Button.new()
	mclose.text = "Close [M]"
	mclose.pressed.connect(func() -> void:
		_map_modal.visible = false
		_sync_modal_flag()
	)
	mhdr.add_child(mclose)
	_map_canvas = Control.new()
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mvbox.add_child(_map_canvas)

	# Log history modal
	_log_history_panel = PanelContainer.new()
	_log_history_panel.set_anchors_preset(Control.PRESET_CENTER)
	_log_history_panel.offset_left = -240
	_log_history_panel.offset_right = 240
	_log_history_panel.offset_top = -150
	_log_history_panel.offset_bottom = 150
	_log_history_panel.visible = false
	_root.add_child(_log_history_panel)
	var lvbox := VBoxContainer.new()
	_log_history_panel.add_child(lvbox)
	var lhdr := HBoxContainer.new()
	lvbox.add_child(lhdr)
	var lt := Label.new()
	lt.text = "EXPEDITION LOG HISTORY"
	lt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lhdr.add_child(lt)
	var lc := Button.new()
	lc.text = "Close"
	lc.pressed.connect(_toggle_log_history)
	lhdr.add_child(lc)
	_log_history_text = RichTextLabel.new()
	_log_history_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvbox.add_child(_log_history_text)

	# Pause modal
	_pause_modal = PanelContainer.new()
	_pause_modal.set_anchors_preset(Control.PRESET_CENTER)
	_pause_modal.offset_left = -165
	_pause_modal.offset_right = 165
	_pause_modal.offset_top = -110
	_pause_modal.offset_bottom = 110
	_pause_modal.visible = false
	_root.add_child(_pause_modal)
	var pvbox := VBoxContainer.new()
	pvbox.add_theme_constant_override("separation", 8)
	_pause_modal.add_child(pvbox)
	var pt := Label.new()
	pt.text = "EXPEDITION PAUSED"
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pt.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	pvbox.add_child(pt)
	var p_res := Button.new()
	p_res.text = "Resume Expedition"
	p_res.focus_mode = Control.FOCUS_NONE
	p_res.pressed.connect(toggle_pause_menu)
	pvbox.add_child(p_res)
	var p_ctrl := Button.new()
	p_ctrl.text = "Controls & Help"
	p_ctrl.focus_mode = Control.FOCUS_NONE
	p_ctrl.pressed.connect(func() -> void:
		_pause_modal.visible = false
		_controls_modal.visible = true
		_sync_modal_flag()
	)
	pvbox.add_child(p_ctrl)
	var p_abort := Button.new()
	p_abort.text = "End Combat Test -> Setup" if FeatureFlags.is_combat_first_mode() else "Emergency Recall to HQ (Lose Unbanked Credits)"
	p_abort.focus_mode = Control.FOCUS_NONE
	p_abort.pressed.connect(func() -> void:
		_pause_modal.visible = false
		_sync_modal_flag()
		var summary := CampaignState.complete_expedition(false)
		SceneRouter.show_expedition_summary(summary)
	)
	pvbox.add_child(p_abort)
	var p_menu := Button.new()
	p_menu.text = "Main Menu"
	p_menu.focus_mode = Control.FOCUS_NONE
	p_menu.pressed.connect(func() -> void:
		_pause_modal.visible = false
		_sync_modal_flag()
		CampaignState.reset_transient_run()
		SceneRouter.go_to_main_menu()
	)
	pvbox.add_child(p_menu)

	_controls_modal = UIThemeHelper.build_controls_help_modal(_root, func() -> void:
		_controls_modal.visible = false
		_sync_modal_flag()
	)

	# Body Inspector & Attribute Level-Up Modal (clamped cleanly inside 960x540 viewport)
	_body_modal = PanelContainer.new()
	_body_modal.set_anchors_preset(Control.PRESET_CENTER)
	_body_modal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_body_modal.grow_vertical = Control.GROW_DIRECTION_BOTH
	_body_modal.offset_left = -380
	_body_modal.offset_right = 380
	_body_modal.offset_top = -205
	_body_modal.offset_bottom = 205
	_body_modal.custom_minimum_size = Vector2(760, 410)
	_body_modal.clip_contents = true
	_body_modal.visible = false
	_body_modal.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.055, 0.068, 0.095, 0.99), UIThemeHelper.COL_BORDER_ACCENT, 10))
	_root.add_child(_body_modal)
	var bvbox := VBoxContainer.new()
	bvbox.add_theme_constant_override("separation", 6)
	_body_modal.add_child(bvbox)
	var bhdr := HBoxContainer.new()
	bhdr.add_theme_constant_override("separation", 6)
	bvbox.add_child(bhdr)
	var btitle := Label.new()
	btitle.text = "BODY ANATOMY & STAT PROVENANCE"
	btitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btitle.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	bhdr.add_child(btitle)
	_body_diagram_btn = Button.new()
	_body_diagram_btn.text = "Anatomy Diagram"
	_body_diagram_btn.focus_mode = Control.FOCUS_NONE
	_body_diagram_btn.pressed.connect(func() -> void:
		_body_view_mode = 0
		_refresh_body_inspector(_cached_player)
	)
	bhdr.add_child(_body_diagram_btn)
	_body_stats_btn = Button.new()
	_body_stats_btn.text = "Stat Breakdowns"
	_body_stats_btn.focus_mode = Control.FOCUS_NONE
	_body_stats_btn.pressed.connect(func() -> void:
		_body_view_mode = 1
		_refresh_body_inspector(_cached_player)
	)
	bhdr.add_child(_body_stats_btn)
	var bclose := Button.new()
	bclose.text = "Close [B]"
	bclose.focus_mode = Control.FOCUS_NONE
	bclose.pressed.connect(func() -> void:
		_body_modal.visible = false
		_sync_modal_flag()
	)
	bhdr.add_child(bclose)

	_body_levelup_row = HBoxContainer.new()
	_body_levelup_row.add_theme_constant_override("separation", 6)
	_body_levelup_row.visible = false
	bvbox.add_child(_body_levelup_row)

	_body_anatomy_view = AnatomyDiagramView.new()
	_body_anatomy_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bvbox.add_child(_body_anatomy_view)

	_body_stats_lbl = RichTextLabel.new()
	_body_stats_lbl.bbcode_enabled = true
	_body_stats_lbl.scroll_active = true
	_body_stats_lbl.clip_contents = true
	_body_stats_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_stats_lbl.visible = false
	bvbox.add_child(_body_stats_lbl)

	# Opponent / Post-Defeat Multi-Tab Inspector Modal (clamped cleanly inside 960x540 viewport)
	_enemy_anatomy_modal = PanelContainer.new()
	_enemy_anatomy_modal.set_anchors_preset(Control.PRESET_CENTER)
	_enemy_anatomy_modal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_enemy_anatomy_modal.grow_vertical = Control.GROW_DIRECTION_BOTH
	_enemy_anatomy_modal.offset_left = -380
	_enemy_anatomy_modal.offset_right = 380
	_enemy_anatomy_modal.offset_top = -205
	_enemy_anatomy_modal.offset_bottom = 205
	_enemy_anatomy_modal.custom_minimum_size = Vector2(760, 410)
	_enemy_anatomy_modal.clip_contents = true
	_enemy_anatomy_modal.visible = false
	_enemy_anatomy_modal.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.055, 0.068, 0.095, 0.99), UIThemeHelper.COL_BORDER_ACCENT, 10))
	_root.add_child(_enemy_anatomy_modal)
	var evbox := VBoxContainer.new()
	evbox.add_theme_constant_override("separation", 6)
	_enemy_anatomy_modal.add_child(evbox)
	var ehdr := HBoxContainer.new()
	ehdr.add_theme_constant_override("separation", 4)
	evbox.add_child(ehdr)
	var etitle := Label.new()
	etitle.text = "OPPONENT TACTICAL & ANATOMY INSPECTOR"
	etitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	etitle.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	ehdr.add_child(etitle)
	var eclose := Button.new()
	eclose.text = "Close [Esc]"
	eclose.focus_mode = Control.FOCUS_NONE
	eclose.pressed.connect(func() -> void:
		_enemy_anatomy_modal.visible = false
		_sync_modal_flag()
	)
	ehdr.add_child(eclose)
	_enemy_modal_tabs_row = HBoxContainer.new()
	_enemy_modal_tabs_row.add_theme_constant_override("separation", 4)
	evbox.add_child(_enemy_modal_tabs_row)
	var tab_defs := [
		[0, "Overview"], [1, "Anatomy"], [2, "Organs"], [3, "Mutations"], [4, "Injuries"], [5, "Timeline"],
	]
	if FeatureFlags.show_debug_combat_panel():
		tab_defs.append([6, "Debug"])
	for td in tab_defs:
		var tb := Button.new()
		tb.text = String(td[1])
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", 10)
		var t_idx: int = td[0]
		tb.pressed.connect(func() -> void:
			_enemy_modal_tab = t_idx
			_refresh_enemy_modal_contents()
		)
		_enemy_modal_tabs_row.add_child(tb)

	_enemy_anatomy_view = AnatomyDiagramView.new()
	_enemy_anatomy_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_enemy_anatomy_view.target_zone_selected.connect(func(zid: String) -> void:
		_selected_precision_region = zid
		inspect_region_chosen.emit(zid)
		_enemy_anatomy_modal.visible = false
		_sync_modal_flag()
	)
	evbox.add_child(_enemy_anatomy_view)

	_enemy_modal_text = RichTextLabel.new()
	_enemy_modal_text.bbcode_enabled = true
	_enemy_modal_text.scroll_active = true
	_enemy_modal_text.clip_contents = true
	_enemy_modal_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_enemy_modal_text.visible = false
	evbox.add_child(_enemy_modal_text)

	# Targeting Coordinate Diagnostics Overlay [F3] (non-blocking)
	_diag_panel = PanelContainer.new()
	_diag_panel.position = Vector2(8, 134)
	_diag_panel.custom_minimum_size = Vector2(280, 0)
	_diag_panel.visible = false
	_diag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diag_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.03, 0.05, 0.08, 0.90), UIThemeHelper.COL_ACCENT_CYAN, 6))
	_root.add_child(_diag_panel)
	_diag_lbl = Label.new()
	_diag_lbl.add_theme_font_size_override("font_size", 9)
	_diag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diag_panel.add_child(_diag_lbl)

	# Clickable Status Effect & Injury Detail Modal (v1.1 Sec 17.4)
	_status_detail_modal = PanelContainer.new()
	_status_detail_modal.set_anchors_preset(Control.PRESET_CENTER)
	_status_detail_modal.offset_left = -245
	_status_detail_modal.offset_right = 245
	_status_detail_modal.offset_top = -135
	_status_detail_modal.offset_bottom = 135
	_status_detail_modal.visible = false
	_status_detail_modal.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.055, 0.068, 0.095, 0.99), UIThemeHelper.COL_ACCENT_AMBER, 10))
	_root.add_child(_status_detail_modal)
	var sd_vbox := VBoxContainer.new()
	sd_vbox.add_theme_constant_override("separation", 6)
	_status_detail_modal.add_child(sd_vbox)
	var sd_hdr := HBoxContainer.new()
	sd_vbox.add_child(sd_hdr)
	var sd_title := Label.new()
	sd_title.text = "ACTIVE STATUS & INJURY DETAILS"
	sd_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sd_title.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	sd_hdr.add_child(sd_title)
	var sd_close := Button.new()
	sd_close.text = "Close [Esc]"
	sd_close.focus_mode = Control.FOCUS_NONE
	sd_close.pressed.connect(func() -> void:
		_status_detail_modal.visible = false
		_sync_modal_flag()
	)
	sd_hdr.add_child(sd_close)
	_status_detail_lbl = RichTextLabel.new()
	_status_detail_lbl.bbcode_enabled = true
	_status_detail_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sd_vbox.add_child(_status_detail_lbl)


func refresh_all(player: Actor, turn_idx: int, room_name: String) -> void:
	_cached_player = player
	_cached_turn = turn_idx
	_cached_room = room_name
	if player == null:
		return

	_hp_label.text = "HP %d/%d" % [player.current_hp, player.max_hp]
	_hp_bar.max_value = player.max_hp
	_hp_bar.value = player.current_hp
	if player.stamina != null:
		var st_cur := player.stamina.current_stamina
		var st_max := player.stamina.max_stamina
		var ex := StatResolver.resolve_exertion_state(player)
		var tier_tag := String(ex.get("tier", "Fresh"))
		_stamina_label.text = "STM %d/%d [%s]" % [st_cur, st_max, tier_tag]
		_stamina_label.tooltip_text = String(ex.get("summary", ""))
		_stamina_label.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER if tier_tag == "Exhausted" else (Color(0.95, 0.86, 0.45) if tier_tag == "Strained" else UIThemeHelper.COL_ACCENT_CYAN))
		_stamina_bar.max_value = st_max
		_stamina_bar.value = st_cur
	var lvl_pt := (" (+%d Pt)" % CampaignState.unspent_attribute_points) if CampaignState.unspent_attribute_points > 0 else ""
	_level_label.text = "Lvl %d%s" % [CampaignState.player_level, lvl_pt]
	_level_label.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN if CampaignState.unspent_attribute_points > 0 else UIThemeHelper.COL_TEXT_DIM)

	if is_instance_valid(_body_badge_btn):
		var imp_count := 0
		if player.anatomy_state != null:
			imp_count = player.anatomy_state.active_conditions.size()
		if CampaignState.unspent_attribute_points > 0:
			_body_badge_btn.text = "[B] Level Up! (+%d)" % CampaignState.unspent_attribute_points
		elif imp_count > 0:
			_body_badge_btn.text = "[B] Body: %d Condition%s" % [imp_count, "s" if imp_count > 1 else ""]
		else:
			_body_badge_btn.text = "[B] Body: Healthy"

	var hide_legacy := FeatureFlags.is_combat_first_mode() and not FeatureFlags.show_specimen_management_ui()
	_credits_label.visible = not hide_legacy
	_credits_label.text = "%d Cr" % CampaignState.run_credits
	_room_label.text = "THE MYCELIUM ANNEX — %s" % room_name

	var dc := get_parent() as DungeonController
	var g_tick := dc.turn_manager.global_tick if (dc != null and dc.turn_manager != null) else turn_idx
	_turn_label.text = "Tick %d" % g_tick
	if is_instance_valid(_order_tracker_label):
		if dc != null and dc.turn_manager != null:
			var tl := dc.turn_manager.get_upcoming_timeline(6)
			if not tl.is_empty():
				var first_e: Dictionary = tl[0]
				_order_tracker_label.text = "Next: %s (T%d · %s)" % [String(first_e["display_name"]), int(first_e["ready_tick"]), String(first_e["speed_category"])]
				_order_tracker_label.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN if bool(first_e["is_player"]) else UIThemeHelper.COL_ACCENT_AMBER)
			else:
				_order_tracker_label.text = "Next: You"
			if is_instance_valid(_timeline_lbl) and is_instance_valid(_timeline_panel) and _timeline_panel.visible:
				var q_parts: Array[String] = []
				for q in tl:
					q_parts.append("%s @ T%d" % [String(q["display_name"]), int(q["ready_tick"])])
				_timeline_lbl.text = "Queue: " + "  ->  ".join(q_parts)
		else:
			_order_tracker_label.text = "Ready"

	if is_instance_valid(_dash_btn):
		var d_cfg := MovementResolver.get_dash_config()
		var can_dash := (player.stamina == null or player.stamina.can_pay(d_cfg.stamina_cost))
		_dash_btn.disabled = not can_dash
		_dash_btn.text = "Dash (%d)" % d_cfg.stamina_cost
		_dash_btn.tooltip_text = ("Dash [Shift+Dir / X]: 2-cell burst (%d Stm, %d Ticks)" % [d_cfg.stamina_cost, MovementResolver.get_dash_time_cost(player)]) if can_dash else ("Need %d stamina (have %d)" % [d_cfg.stamina_cost, player.stamina.current_stamina])
	set_run_mode_active(_run_mode_active)

	# Clickable status/injury badges powered by shared ActiveStatusInstance schema (v1.1 Sec 17.4)
	for c in _status_row.get_children():
		c.queue_free()
	for inst in InjuryStatusService.get_all_active_status_instances(player, g_tick):
		var sbtn := Button.new()
		sbtn.text = String(inst.get("short_tag", inst.get("display_name", "Status")))
		sbtn.focus_mode = Control.FOCUS_NONE
		sbtn.add_theme_font_size_override("font_size", 9)
		var sid_k := String(inst.get("status_id", ""))
		var sd := ContentRegistry.get_status(StringName(sid_k))
		var scol: Color = sd.accent_color if sd != null else (Color(0.92, 0.34, 0.34) if sid_k == "bleeding" else Color(0.94, 0.72, 0.28))
		sbtn.add_theme_color_override("font_color", scol)
		var first_m: Dictionary = (inst.get("modifiers", []) as Array)[0] if not (inst.get("modifiers", []) as Array).is_empty() else {}
		var m_sum := ("%s: %s -> %s" % [String(first_m.get("label", "")), str(first_m.get("before_val", "")), str(first_m.get("after_val", ""))]) if not first_m.is_empty() else ""
		sbtn.tooltip_text = "%s\n%s\nClick for full status details" % [String(inst.get("display_name", "")), m_sum]
		var cap_inst := inst
		sbtn.pressed.connect(func() -> void: _show_status_detail_popup(cap_inst))
		_status_row.add_child(sbtn)

	# Action bar Row 1: Equipped Primary Weapon + Offhand Shield Weapon Arts
	var pw := CampaignState.get_primary_weapon()
	var sh := CampaignState.get_offhand_shield()
	var w_txt := pw.display_name if pw != null else "Unarmed"
	if sh != null and pw != null and pw.hand_requirement == 1 and pw.offhand_compatible:
		w_txt += " + " + sh.display_name
	_weapon_name_lbl.text = w_txt
	_rebuild_weapon_art_buttons(player)

	var st_cur_val := player.stamina.current_stamina if player.stamina != null else 100
	var st_max_val := player.stamina.max_stamina if player.stamina != null else 100
	_recover_btn.disabled = (st_cur_val >= st_max_val and player.posture >= player.max_posture)

	var med_cnt := int(CampaignState.run_consumables.get("field_medkit", 0))
	_medkit_btn.text = "[H] Med (%d)" % med_cnt
	_medkit_btn.disabled = (med_cnt <= 0 or player.current_hp >= player.max_hp)
	_medkit_btn.tooltip_text = "Field Medkit: Restores HP (100 time)"

	var smk_cnt := int(CampaignState.run_consumables.get("smoke_canister", 0))
	_smoke_btn.text = "[G] Smoke (%d)" % smk_cnt
	_smoke_btn.visible = (smk_cnt > 0)
	_smoke_btn.disabled = (smk_cnt <= 0)

	var sup_cnt := int(CampaignState.run_consumables.get("spore_suppressant", 0))
	_suppressant_btn.text = "[J] Supp (%d)" % sup_cnt
	_suppressant_btn.visible = (sup_cnt > 0)
	_suppressant_btn.disabled = (sup_cnt <= 0)

	var net_cnt := int(CampaignState.run_capture_tools.get("field_stasis_net", 0))
	if is_instance_valid(_capture_tool_btn):
		_capture_tool_btn.text = "Stasis (%d)" % net_cnt
		_capture_tool_btn.visible = (net_cnt > 0) and (not FeatureFlags.is_combat_first_mode() or FeatureFlags.show_specimen_management_ui())
		_capture_tool_btn.disabled = (net_cnt <= 0)
		_capture_tool_btn.tooltip_text = "Field Stasis Net: Immobilize capture-eligible creature (Range 3)"

	if is_instance_valid(_cargo_meta_label):
		if FeatureFlags.is_combat_first_mode() and not FeatureFlags.show_specimen_management_ui():
			_cargo_meta_label.visible = false
		else:
			var meta_parts: Array[String] = []
			meta_parts.append("Case %d/%d" % [CampaignState.run_specimen_container_used, CampaignState.run_specimen_container_capacity])
			if not CampaignState.run_carried_cargo.is_empty():
				meta_parts.append("Carry: %s" % String(CampaignState.run_carried_cargo.get("display_name", "Cargo")))
			if not CampaignState.run_dragged_remains.is_empty():
				meta_parts.append("Drag: %s" % String(CampaignState.run_dragged_remains.get("display_name", "Remains")))
			_cargo_meta_label.text = " | ".join(meta_parts)
			_cargo_meta_label.visible = true

	# Body modal live update if open
	if is_instance_valid(_body_modal) and _body_modal.visible:
		_refresh_body_inspector(player)

	# Context prompt for adjacent interactables & current mode
	var has_adj := false
	if dc != null and dc.grid != null:
		var adj := dc.grid.get_adjacent_interactables(player.grid_pos)
		has_adj = not adj.is_empty()
		if adj.is_empty():
			_interact_btn.visible = false
		elif adj.size() == 1:
			var ent := adj[0]
			var acts := ent.get_available_interactions()
			_interact_btn.visible = not acts.is_empty()
			if not acts.is_empty():
				var act := acts[0]
				var raw_lbl := String(act["label"])
				var short_lbl := "Remains" if ent is RemainsEntity else (raw_lbl.left(9) if raw_lbl.length() > 9 else raw_lbl)
				_interact_btn.text = "[E] %s" % short_lbl
		else:
			_interact_btn.visible = true
			_interact_btn.text = "[E] Choose (%d)" % adj.size()

	var cur_mode := 0
	if dc != null and dc.player_controller != null and dc.player_controller.get_input_state() != null:
		cur_mode = dc.player_controller.get_input_state().mode
	_context_label.text = ShortcutRegistry.get_context_hint(cur_mode, _run_mode_active, has_adj)
	_refresh_threat_strip(player)

	_refresh_selected_action_styles()


func add_log(msg: String) -> void:
	_log_entries.append(msg)
	var start := maxi(0, _log_entries.size() - 4)
	var recent: Array[String] = []
	for i in range(start, _log_entries.size()):
		recent.append(_log_entries[i])
	_log_label.text = "\n".join(recent)
	if is_instance_valid(_log_history_text):
		_log_history_text.text = "\n".join(_log_entries)


func _rebuild_weapon_art_buttons(player: Actor) -> void:
	if not is_instance_valid(_arts_row) or player == null:
		return
	for c in _arts_row.get_children():
		c.queue_free()
	_art_btns.clear()
	var arts := WeaponArtResolver.get_combat_bar_weapon_arts(player, _show_all_arts)
	var all_arts := WeaponArtResolver.get_active_weapon_arts(player)
	for i in range(arts.size()):
		var art := arts[i]
		var b := Button.new()
		var cost := WeaponArtResolver.get_effective_stamina_cost(player, art)
		var time_c := WeaponArtResolver.get_effective_time_cost(player, art)
		var spd_tag := "Fast" if time_c < 90 else ("Slow" if time_c > 115 else "Std")
		var s_name := art.display_name.left(11) if art.display_name.length() > 11 else art.display_name
		var key_lbl := ("[%d] " % (i + 1)) if i < 9 else ""
		b.text = "%s%s (%d)" % [key_lbl, s_name, cost]
		b.icon = PixelSprites.get_sprite(art.icon_id if art.icon_id != "" else "art_sword")
		b.focus_mode = Control.FOCUS_NONE
		var can_pay := (player.stamina == null or player.stamina.can_pay(cost))
		b.disabled = not can_pay
		var unavail_note := "" if can_pay else ("\nUNAVAILABLE: Need %d stamina (have %d)" % [cost, player.stamina.current_stamina])
		b.tooltip_text = "%s [%s] — %d Stamina | %s (%d Ticks) | Rng %d..%d\n%s%s" % [
			art.display_name, art.role_label, cost, spd_tag, time_c, art.min_range, art.max_range, art.description, unavail_note
		]
		var cap_id: StringName = art.id
		b.pressed.connect(func() -> void: weapon_art_pressed.emit(cap_id))
		_arts_row.add_child(b)
		_art_btns[art.id] = b
	if all_arts.size() > arts.size() or _show_all_arts and all_arts.size() > WeaponArtResolver.get_combat_bar_weapon_arts(player, false).size():
		var tog := Button.new()
		tog.text = "-Less" if _show_all_arts else "+%d All" % (all_arts.size() - arts.size())
		tog.focus_mode = Control.FOCUS_NONE
		tog.add_theme_font_size_override("font_size", 9)
		tog.tooltip_text = "Toggle full weapon art list (includes merged legacy arts)"
		tog.pressed.connect(func() -> void:
			_show_all_arts = not _show_all_arts
			_rebuild_weapon_art_buttons(_cached_player)
		)
		_arts_row.add_child(tog)


func set_selected_action(action_kind: StringName, action_id: StringName) -> void:
	_selected_action_kind = action_kind
	_selected_action_id = action_id
	_refresh_selected_action_styles()


func _refresh_selected_action_styles() -> void:
	var sel_style := UIThemeHelper.make_panel_style(Color(0.14, 0.28, 0.34, 1.0), UIThemeHelper.COL_ACCENT_CYAN, 6)
	var all_btns: Array[Button] = [_smoke_btn, _capture_tool_btn]
	for ab in _art_btns.values():
		all_btns.append(ab)
	for b in all_btns:
		if is_instance_valid(b):
			b.remove_theme_stylebox_override("normal")
	if _selected_action_kind == &"weapon_art" and _art_btns.has(_selected_action_id):
		(_art_btns[_selected_action_id] as Button).add_theme_stylebox_override("normal", sel_style)
	elif _selected_action_kind == &"consumable" and _selected_action_id == &"smoke_canister" and is_instance_valid(_smoke_btn):
		_smoke_btn.add_theme_stylebox_override("normal", sel_style)
	elif _selected_action_kind == &"capture" and is_instance_valid(_capture_tool_btn):
		_capture_tool_btn.add_theme_stylebox_override("normal", sel_style)


func set_onboarding_prompt(text: String) -> void:
	if not is_instance_valid(_onboarding_panel):
		return
	if text == "":
		_onboarding_panel.visible = false
	else:
		_onboarding_label.text = text
		_onboarding_panel.visible = true


func set_inspect_actions(actions: Array[Dictionary]) -> void:
	if not is_instance_valid(_inspect_actions_row):
		return
	for c in _inspect_actions_row.get_children():
		c.queue_free()
	_inspect_actions_row.visible = not actions.is_empty()
	for act in actions:
		var b := Button.new()
		b.text = String(act.get("label", "Use"))
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = bool(act.get("disabled", false))
		var cb: Callable = act.get("callback", Callable())
		if cb.is_valid():
			b.pressed.connect(cb)
		_inspect_actions_row.add_child(b)


func show_inspect_actor(actor: Actor) -> void:
	_inspect_panel.visible = true
	_inspect_title.text = actor.data.display_name
	var status_parts: Array[String] = []
	for sid in actor.status_effects.keys():
		status_parts.append("%s (%dt)" % [String(sid).capitalize(), int(actor.status_effects[sid].get("duration", 0))])
	if actor.posture_state != "steady":
		status_parts.append(actor.posture_state.capitalize())
	var st_line := " | Status: " + ", ".join(status_parts) if not status_parts.is_empty() else ""
	var tier_str := actor.anatomy_state.discovery_tier if actor.anatomy_state != null else "uninspected"
	var tier_label := "" if actor.is_player else (" [%s]" % tier_str.capitalize())
	var spd_cat := TickScheduler.get_speed_category(actor)
	_inspect_meta.text = "HP %d/%d | %s%s%s" % [actor.current_hp, actor.max_hp, spd_cat, tier_label, st_line]

	var desc_parts: Array[String] = []
	var dc := get_parent() as DungeonController
	var g_tick := dc.turn_manager.global_tick if (dc != null and dc.turn_manager != null) else 0
	if actor.is_player:
		desc_parts.append(actor.data.description)
		if actor.stamina != null:
			var ex := StatResolver.resolve_exertion_state(actor)
			desc_parts.append("Stamina: %d/%d (%s) | Posture: %s" % [actor.stamina.current_stamina, actor.stamina.max_stamina, String(ex.get("tier", "Fresh")), actor.posture_state.capitalize()])
		var pcaps := AnatomyCapabilityService.evaluate_actor_capabilities(actor)
		for p in (pcaps.get("provenance", []) as Array):
			desc_parts.append("• " + String((p as Dictionary).get("explanation", "")))
	else:
		EnemyIntentService.refresh_intent_phase(actor, g_tick)
		desc_parts.append("State: %s | Ready @ T%d (~%dt/act)" % [actor.get_combat_state_label(g_tick), actor.next_ready_tick, TickScheduler.get_typical_delay(actor)])
		if not actor.current_intent.is_empty():
			desc_parts.append(EnemyIntentService.format_intent_summary(actor, actor.current_intent, g_tick))
		elif actor.intent_text != "":
			desc_parts.append("Intent: %s" % actor.intent_text)
		var ecaps := AnatomyCapabilityService.evaluate_actor_capabilities(actor)
		var badges: Array = ecaps.get("active_badges", [])
		if not badges.is_empty():
			desc_parts.append("Injuries: " + ", ".join(badges))
		for p in (ecaps.get("provenance", []) as Array).slice(0, 2):
			desc_parts.append("• " + String((p as Dictionary).get("explanation", "")))
		var clues := InspectionService.get_actor_clues(actor)
		for cl in clues:
			desc_parts.append("• " + cl)
		if not FeatureFlags.is_combat_first_mode() or FeatureFlags.show_specimen_management_ui():
			if actor.data.capture_eligible:
				if actor.has_status("disabled"):
					if int(CampaignState.run_capture_tools.get("containment_capsule", 0)) <= 0:
						desc_parts.append("Capture: No compatible container")
					elif not CampaignState.run_carried_cargo.is_empty():
						desc_parts.append("Capture: Container/cargo slot occupied")
					else:
						desc_parts.append("Capture: Disabled — stand adjacent & [E] Contain")
				elif int(CampaignState.run_capture_tools.get("field_stasis_net", 0)) > 0 and int(CampaignState.run_capture_tools.get("containment_capsule", 0)) > 0:
					desc_parts.append("Capture possible (disable with Stasis Net first)")

	_inspect_desc.text = "\n".join(desc_parts)

	_inspected_enemy_ref = null if actor.is_player else actor
	if not actor.is_player:
		var cap_en := actor
		set_inspect_actions([{"label": "Inspector & Diagram", "callback": func() -> void: _open_enemy_anatomy_diagram(cap_en)}])
	else:
		set_inspect_actions([{"label": "Body Diagram [B]", "callback": func() -> void: body_inspector_button_pressed.emit()}])

	# Target body-zone selector (available in normal combat flow for all melee arts)
	if is_instance_valid(_inspect_regions_row):
		for c in _inspect_regions_row.get_children():
			c.queue_free()
		var show_regions := false
		if not actor.is_player and _selected_action_kind == &"weapon_art":
			var sel_art := ContentRegistry.get_weapon_art(_selected_action_id)
			if sel_art != null:
				var regs := InspectionService.get_selectable_regions(actor)
				if not regs.is_empty():
					show_regions = true
					for rinfo in regs:
						var rid := String(rinfo["id"])
						var b := Button.new()
						b.text = String(rinfo["label"])
						b.focus_mode = Control.FOCUS_NONE
						var cap_rid := rid
						b.pressed.connect(func() -> void:
							_selected_precision_region = cap_rid
							inspect_region_chosen.emit(cap_rid)
						)
						_inspect_regions_row.add_child(b)
		_inspect_regions_row.visible = show_regions


func show_inspect_entity(ent: WorldEntity) -> void:
	_inspect_panel.visible = true
	_inspect_title.text = ent.get_display_name()
	var ent_known := CampaignState.discovered_entities.has(String(ent.data.id))
	var mats: Array[String] = []
	if ent.data.entity_type == &"pickup" and not ent.state.contained_items.is_empty():
		var iid := String(ent.state.contained_items[0].get("item_id", ""))
		var item := ContentRegistry.get_item(StringName(iid))
		if item != null and item.category == &"sample" and not CampaignState.secured_samples.has(iid) and not CampaignState.discovered_entities.has(iid):
			mats.append("Unknown (collect/analyze in HQ Lab)")
		elif item != null and not item.known_properties.is_empty():
			for kp in item.known_properties:
				mats.append(String(kp))
	else:
		# Observable physical capabilities are readable; hidden property tags stay Unknown until interacted/cataloged
		for m in ent.data.material_tags:
			mats.append(String(m))
		if ent.data.transparent and not mats.has("transparent"):
			mats.append("transparent")
		if ent.data.conductive and not mats.has("conductive"):
			mats.append("conductive")
		if ent.data.destructible and not mats.has("destructible"):
			mats.append("destructible")
		if ent.is_pushable() and not mats.has("pushable"):
			mats.append("pushable")
		for p in ent.data.property_tags:
			var ps := String(p)
			if ent_known:
				if not mats.has(ps):
					mats.append(ps)
			elif not mats.has("Unknown"):
				mats.append("Unknown")
	var acts: Array[String] = []
	for a in ent.get_available_interactions():
		acts.append("%s (%dt)" % [a["label"], int(a["turn_cost"])])
	_inspect_meta.text = "State: %s | Props: %s" % [ent.get_state_summary(), ", ".join(mats) if not mats.is_empty() else "Unknown"]
	var act_line := "\nActions: " + ", ".join(acts) if not acts.is_empty() else ""
	_inspect_desc.text = ent.data.description + act_line


func show_inspect_cell(title: String, desc: String, tags: Array[String]) -> void:
	_inspect_panel.visible = true
	set_inspect_actions([])
	_inspect_title.text = title
	_inspect_meta.text = "Tags: " + ", ".join(tags)
	_inspect_desc.text = desc


func clear_inspect_panel() -> void:
	set_inspect_actions([])
	_inspect_panel.visible = false


func show_targeting_info(info: Dictionary) -> void:
	_target_banner.visible = true
	if is_instance_valid(_threat_panel):
		_threat_panel.visible = false
	var fc: Dictionary = info.get("forecast", {})
	var dfc: Dictionary = info.get("dash_forecast", {})
	if not fc.is_empty():
		var txt := CombatForecastService.format_compact_bbcode(fc)
		if not bool(info.get("valid", false)):
			var r := String(info.get("reason", ""))
			if r != "":
				txt += "\n[color=#e86652]%s[/color]" % r
		_target_banner_label.text = txt
	elif not dfc.is_empty():
		var opp_d: Dictionary = dfc.get("opportunity", {})
		var ex_d := String(dfc.get("exertion_warning", ""))
		_target_banner_label.text = "[b]DASH[/b] (%d Stm, after: %d | %dt) — %s\n%s%s" % [
			int(dfc.get("stamina_cost", 18)), int(dfc.get("stamina_after", 0)), int(dfc.get("time_cost", 145)),
			String(dfc.get("threat_note", "")),
			String(opp_d.get("summary", "")),
			(" | [color=#e8bc52]" + ex_d + "[/color]") if ex_d != "" else ""
		]
	else:
		var lbl_str := String(info.get("label", "Target"))
		var eff_str := String(info.get("effect_summary", ""))
		var actor: Actor = info.get("actor", null)
		if bool(info.get("valid", false)) and actor != null:
			_target_banner_label.text = "[b]%s[/b] -> %s (%d/%d HP) | Click Target | [Esc] Cancel" % [lbl_str, actor.data.display_name, actor.current_hp, actor.max_hp]
		elif bool(info.get("valid", false)):
			_target_banner_label.text = "[b]%s[/b] (%s) | Click Target | [Esc] Cancel" % [lbl_str, eff_str]
		else:
			_target_banner_label.text = "[b]%s[/b] — [color=#e86652]%s[/color] | [Esc] Cancel" % [lbl_str, String(info.get("reason", "Select target"))]

	# Populate Body-Zone selector chips for normal combat attacks (with intent recommendation)
	if is_instance_valid(_target_zone_row):
		for c in _target_zone_row.get_children():
			c.queue_free()
		var zlist: Array = info.get("precision_zones", [])
		var sel_reg := String(info.get("selected_region", ""))
		var rec_z: Dictionary = info.get("recommended_zone", {})
		if not zlist.is_empty():
			_target_zone_row.visible = true
			var zlbl := Label.new()
			var rec_id := String(rec_z.get("zone_id", ""))
			if rec_id != "":
				zlbl.text = "[Z] Zone (★ %s: %s):" % [String(rec_z.get("zone_name", rec_id)), String(rec_z.get("reason", ""))]
			else:
				zlbl.text = "[Z] Zone:"
			zlbl.add_theme_font_size_override("font_size", 9)
			zlbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
			_target_zone_row.add_child(zlbl)
			for zdict in zlist:
				var zd: Dictionary = zdict
				var zid := String(zd.get("id", ""))
				var zbtn := Button.new()
				var pdiff := int(zd.get("pdiff", 0))
				var is_rec := bool(zd.get("recommended", false))
				var ptag := (" (%+d%%)" % pdiff) if pdiff != 0 and zid != "" else ""
				zbtn.text = "%s%s%s" % ["★ " if is_rec else "", String(zd.get("name", zid)), ptag]
				zbtn.focus_mode = Control.FOCUS_NONE
				zbtn.add_theme_font_size_override("font_size", 9)
				var is_ok := bool(zd.get("targetable", true))
				zbtn.disabled = not is_ok
				if not is_ok:
					zbtn.tooltip_text = "Blocked: " + String(zd.get("reason", "Blocked zone"))
				elif is_rec:
					zbtn.tooltip_text = "Recommended for current intent: " + String(zd.get("rec_reason", ""))
				if zid == sel_reg:
					zbtn.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.20, 0.24, 0.12, 1.0), UIThemeHelper.COL_ACCENT_AMBER, 4))
				elif is_rec and is_ok:
					zbtn.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
				var cap_z := zid
				zbtn.pressed.connect(func() -> void:
					_selected_precision_region = cap_z
					inspect_region_chosen.emit(cap_z)
				)
				_target_zone_row.add_child(zbtn)
		else:
			_target_zone_row.visible = false


func hide_targeting_info() -> void:
	_target_banner.visible = false
	if is_instance_valid(_target_zone_row):
		_target_zone_row.visible = false
	if _cached_player != null:
		_refresh_threat_strip(_cached_player)


func _refresh_threat_strip(player: Actor) -> void:
	if not is_instance_valid(_threat_panel) or player == null:
		return
	if is_instance_valid(_target_banner) and _target_banner.visible:
		_threat_panel.visible = false
		return
	var dc := get_parent() as DungeonController
	if dc == null or dc.turn_manager == null:
		_threat_panel.visible = false
		return
	var g_tick := dc.turn_manager.global_tick
	var threats := EnemyIntentService.get_prioritized_threats(dc.enemies, player, g_tick, dc.visible_cells)
	var adv := CombatAdvisor.recommend(dc.grid, player, dc.enemies, g_tick, dc.visible_cells)

	if threats.is_empty() and not bool(adv.get("has_suggestion", false)):
		_threat_panel.visible = false
		return

	var lines: Array[String] = []
	if not threats.is_empty():
		var idx := _threat_cycle_idx % threats.size()
		var th: Dictionary = threats[idx]
		var en: Actor = th["actor"]
		var intent: Dictionary = th["intent"]
		var prof: Dictionary = intent.get("attack_profile", {})
		var rem := int(th["remaining_ticks"])
		lines.append("[color=#e87848][b]THREAT:[/b] %s — %s in [b]%dt[/b][/color] (%d–%d %s · Acc %d%% · %s)" % [
			en.data.display_name, String(intent.get("display_name", "Attack")), rem,
			int(prof.get("damage_min", 1)), int(prof.get("damage_max", 1)), String(prof.get("damage_channel", "")),
			int(prof.get("accuracy_pct", 80)), String(intent.get("target_body_zone_label", "Your tile"))
		])
		if threats.size() > 1:
			_threat_stack_btn.visible = true
			_threat_stack_btn.text = "+%d threat%s" % [threats.size() - 1, "" if threats.size() == 2 else "s"]
		else:
			_threat_stack_btn.visible = false
	else:
		_threat_stack_btn.visible = false

	if bool(adv.get("has_suggestion", false)):
		lines.append("[color=#62d8e8][b]%s[/b][/color] — %s" % [String(adv.get("title", "")), String(adv.get("reason", ""))])

	_threat_lbl.text = "\n".join(lines)
	_threat_panel.visible = not lines.is_empty()


func show_interact_menu(options: Array[Dictionary]) -> void:
	for c in _interact_list.get_children():
		c.queue_free()
	for opt in options:
		var btn := Button.new()
		btn.text = String(opt["label"])
		var captured := opt
		btn.pressed.connect(func() -> void:
			_close_interact_modal()
			interact_option_chosen.emit(captured)
		)
		_interact_list.add_child(btn)
	_interact_modal.visible = true
	_sync_modal_flag()


func _close_interact_modal() -> void:
	_interact_modal.visible = false
	_sync_modal_flag()


func show_readable(title: String, body: String) -> void:
	_readable_title.text = title
	_readable_body.text = body
	_readable_modal.visible = true
	_sync_modal_flag()


func show_field_shop() -> void:
	if FeatureFlags.is_combat_first_mode() and not FeatureFlags.show_hq_progression_ui():
		add_log("Field Requisition Terminal is inactive in Combat Test mode.")
		return
	_shop_feedback_lbl.text = "Purchases do not advance turns in this safe room."
	_refresh_shop_modal()
	_shop_modal.visible = true
	_sync_modal_flag()


func _refresh_shop_modal() -> void:
	_shop_credits_lbl.text = "Available Run Credits: %d" % CampaignState.run_credits
	for c in _shop_list.get_children():
		c.queue_free()

	var offers := [
		["field_medkit", "Field Medkit (+HP consumable)", 12, 2, "Now: %d/3" % int(CampaignState.run_consumables.get("field_medkit", 0))],
		["smoke_canister", "Smoke Canister (3x3 sight block, 2t)", 10, 1, "Now: %d/2" % int(CampaignState.run_consumables.get("smoke_canister", 0))],
		["spore_suppressant", "Spore Suppressant (clears Spored)", 10, 2, "Now: %d/3" % int(CampaignState.run_consumables.get("spore_suppressant", 0))],
		["mechanical_salvage", "Mechanical Salvage (+1 Salvage)", 8, 2, "Secured: %d" % int(CampaignState.secured_resources.get("mechanical_salvage", 0))],
	]
	for off in offers:
		var oid: String = off[0]
		var bought := int(CampaignState.run_field_shop_purchases.get(oid, 0))
		var limit: int = off[3]
		var price: int = off[2]
		var btn := Button.new()
		btn.text = "%s — %d Run Cr [%d/%d] (%s)" % [off[1], price, bought, limit, off[4]]
		btn.disabled = (bought >= limit or CampaignState.run_credits < price)
		btn.pressed.connect(func() -> void:
			var res := CampaignState.buy_field_offer(oid)
			_shop_feedback_lbl.text = String(res.get("msg", res.get("reason", "")))
			if bool(res.get("ok", false)):
				add_log(String(res["msg"]))
			_refresh_shop_modal()
			refresh_all(_cached_player, _cached_turn, _cached_room)
		)
		_shop_list.add_child(btn)

	if CampaignState.unlocked_recipes.has("recipe_reinforced_armature") and not CampaignState.owned_modules.has("reinforced_armature"):
		var mb := Button.new()
		mb.text = "Reinforced Armature Module (+2 Melee DMG, Arm) — 18 Run Cr"
		mb.disabled = (CampaignState.run_credits < 18)
		mb.pressed.connect(func() -> void:
			var res := CampaignState.buy_field_offer("reinforced_armature")
			_shop_feedback_lbl.text = String(res.get("msg", res.get("reason", "")))
			_refresh_shop_modal()
			refresh_all(_cached_player, _cached_turn, _cached_room)
		)
		_shop_list.add_child(mb)


func toggle_map(active_rooms: Array[RoomData], current_room_id: String) -> void:
	_map_modal.visible = not _map_modal.visible
	if _map_modal.visible:
		_render_dungeon_map(active_rooms, current_room_id)
	_sync_modal_flag()


func _render_dungeon_map(active_rooms: Array[RoomData], current_room_id: String) -> void:
	for c in _map_canvas.get_children():
		c.queue_free()

	var visited := CampaignState.run_rooms_visited
	var max_wx := 180.0
	var max_wy := 50.0
	for r in active_rooms:
		max_wx = maxf(max_wx, float(r.grid_origin.x + r.room_size.x + 4))
		max_wy = maxf(max_wy, float(r.grid_origin.y + r.room_size.y + 4))
	var canvas_sz := _map_canvas.size
	var cw := canvas_sz.x if canvas_sz.x > 100.0 else 720.0
	var ch := canvas_sz.y if canvas_sz.y > 100.0 else 310.0
	var scale_x := clampf((cw - 24.0) / max_wx, 2.0, 4.0)
	var scale_y := clampf((ch - 28.0) / max_wy, 3.0, 6.6)
	var off_x := 12.0
	var off_y := 10.0

	var shown_stub: Dictionary = {} # target_id -> {"branch": String}
	for r in active_rooms:
		var rid := String(r.id)
		if visited.has(rid):
			for conn in r.connectors:
				var tid := String(conn.get("target_room", ""))
				if tid != "" and not visited.has(tid):
					shown_stub[tid] = {"branch": String(conn.get("branch", ""))}

	var visible_rooms: Array[RoomData] = []
	var stub_branch_map: Dictionary = {}
	for r in active_rooms:
		var rid := String(r.id)
		var is_vis := visited.has(rid)
		var is_stub := false
		if not is_vis:
			for k in shown_stub.keys():
				if rid == k or rid.begins_with(k):
					is_stub = true
					stub_branch_map[rid] = String(shown_stub[k].get("branch", ""))
					break
		if is_vis or is_stub:
			visible_rooms.append(r)

	# Draw connector lines first
	for r in visible_rooms:
		var r_center := Vector2(off_x + (r.grid_origin.x + r.room_size.x * 0.5) * scale_x, off_y + (r.grid_origin.y + r.room_size.y * 0.5) * scale_y)
		for conn in r.connectors:
			var tid := String(conn.get("target_room", ""))
			if tid == "":
				continue
			for r2 in visible_rooms:
				if String(r2.id).begins_with(tid):
					var c2 := Vector2(off_x + (r2.grid_origin.x + r2.room_size.x * 0.5) * scale_x, off_y + (r2.grid_origin.y + r2.room_size.y * 0.5) * scale_y)
					var line := Line2D.new()
					line.points = PackedVector2Array([r_center, c2])
					line.width = 2.0
					line.default_color = Color(0.32, 0.44, 0.52, 0.75)
					_map_canvas.add_child(line)
					break

	for r in visible_rooms:
		var rid := String(r.id)
		var is_vis := visited.has(rid)
		var box := PanelContainer.new()
		box.position = Vector2(off_x + r.grid_origin.x * scale_x, off_y + r.grid_origin.y * scale_y)
		box.size = Vector2(maxf(56.0, r.room_size.x * scale_x), maxf(32.0, r.room_size.y * scale_y))
		var border := UIThemeHelper.COL_ACCENT_CYAN if rid == current_room_id else (UIThemeHelper.COL_ACCENT_AMBER if r.is_safe_room else UIThemeHelper.COL_BORDER)
		var bg := Color(0.10, 0.18, 0.22, 1.0) if rid == current_room_id else Color(0.08, 0.09, 0.12, 1.0)
		box.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(bg, border, 3))
		_map_canvas.add_child(box)

		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if is_vis:
			var tag := ""
			if r.role == &"shop": tag = " [SHOP]"
			elif r.role == &"vault": tag = " [VAULT]"
			elif r.role == &"central": tag = " [BOSS]"
			elif r.role == &"salvage_cache": tag = " [CACHE]"
			elif r.is_optional_room: tag = " [OPT]"
			lbl.text = r.display_name + tag
		else:
			var br := String(stub_branch_map.get(rid, ""))
			if br == "biological":
				lbl.text = "? Bio Route"
			elif br == "mechanical":
				lbl.text = "? Mech Route"
			else:
				lbl.text = "? Unexplored"
			lbl.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		box.add_child(lbl)

	var map_meta := Label.new()
	map_meta.position = Vector2(12, 318)
	map_meta.add_theme_font_size_override("font_size", 10)
	map_meta.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	var topo_name := String(CampaignState.run_manifest.get("topology_name", "Split Wing"))
	map_meta.text = "Topology: %s  |  %s" % [topo_name, CampaignState.get_field_order_status_text()]
	_map_canvas.add_child(map_meta)


func toggle_inventory() -> void:
	_inventory_modal.visible = not _inventory_modal.visible
	if _inventory_modal.visible:
		_inventory_modal.move_to_front()
		_refresh_inventory_tab()
	_sync_modal_flag()


func toggle_body_inspector(player: Actor = null) -> void:
	if not is_instance_valid(_body_modal):
		return
	_body_modal.visible = not _body_modal.visible
	if _body_modal.visible:
		_body_modal.move_to_front()
		_refresh_body_inspector(player if player != null else _cached_player)
	_sync_modal_flag()


func _refresh_body_inspector(player: Actor) -> void:
	if not is_instance_valid(_body_anatomy_view):
		return
	for c in _body_levelup_row.get_children():
		c.queue_free()
	if CampaignState.unspent_attribute_points > 0:
		_body_levelup_row.visible = true
		var pt_lbl := Label.new()
		pt_lbl.text = "Level-Up Point (%d):" % CampaignState.unspent_attribute_points
		pt_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
		_body_levelup_row.add_child(pt_lbl)
		for aid in ["strength", "speed", "stamina"]:
			var b := Button.new()
			b.text = "+1 %s" % aid.capitalize()
			b.focus_mode = Control.FOCUS_NONE
			var cur_val := CampaignState.player_strength if aid == "strength" else (CampaignState.player_speed if aid == "speed" else CampaignState.player_stamina_attr)
			b.tooltip_text = StatResolver.get_next_attribute_point_preview(aid, cur_val)
			var cap_a: String = aid
			b.pressed.connect(func() -> void:
				level_up_attribute_chosen.emit(cap_a)
				_refresh_body_inspector(_cached_player)
			)
			_body_levelup_row.add_child(b)
	else:
		_body_levelup_row.visible = false

	_body_anatomy_view.visible = (_body_view_mode == 0)
	_body_stats_lbl.visible = (_body_view_mode == 1)
	if is_instance_valid(_body_diagram_btn) and is_instance_valid(_body_stats_btn):
		var act_style := UIThemeHelper.make_panel_style(Color(0.14, 0.28, 0.34, 1.0), UIThemeHelper.COL_ACCENT_CYAN, 5)
		if _body_view_mode == 0:
			_body_diagram_btn.add_theme_stylebox_override("normal", act_style)
			_body_stats_btn.remove_theme_stylebox_override("normal")
		else:
			_body_stats_btn.add_theme_stylebox_override("normal", act_style)
			_body_diagram_btn.remove_theme_stylebox_override("normal")

	if _body_view_mode == 0:
		_body_anatomy_view.set_target_actor(player)
	else:
		var pw := CampaignState.get_primary_weapon()
		var stat_blocks: Array[String] = [
			"[b]ATTRIBUTES:[/b] Lvl %d (XP %d/%d) | STR %d | SPD %d | STM %d" % [
				CampaignState.player_level, CampaignState.player_xp, CampaignState.get_xp_for_next_level(),
				CampaignState.player_strength, CampaignState.player_speed, CampaignState.player_stamina_attr
			],
			"",
			StatResolver.format_breakdown_bbcode(StatResolver.resolve_max_stamina(player)),
			"",
			StatResolver.format_breakdown_bbcode(StatResolver.resolve_stamina_recovery(player)),
			"",
			StatResolver.format_breakdown_bbcode(StatResolver.resolve_action_delay_factor(player)),
			"",
			StatResolver.format_breakdown_bbcode(StatResolver.resolve_handling_score(player, pw)),
			"",
			StatResolver.format_breakdown_bbcode(StatResolver.resolve_impact_force(player, pw)),
			"",
			StatResolver.format_breakdown_bbcode(StatResolver.resolve_dash_timing(player)),
			"",
			"[b]EXERTION TIER:[/b] " + String(StatResolver.resolve_exertion_state(player).get("summary", "")),
			"[b]DEFENCE:[/b] %s — %s" % [String(DefenceResolver.get_shield_arc_summary(player).get("title", "")), String(DefenceResolver.get_shield_arc_summary(player).get("detail", ""))],
		]
		_body_stats_lbl.text = "\n".join(stat_blocks)


func _open_enemy_anatomy_diagram(enemy: Actor, tab_idx: int = 1) -> void:
	if enemy == null or not is_instance_valid(_enemy_anatomy_modal):
		return
	_inspected_enemy_ref = enemy
	_inspected_snapshot_ref.clear()
	_enemy_modal_tab = tab_idx
	_enemy_anatomy_modal.visible = true
	_enemy_anatomy_modal.move_to_front()
	_refresh_enemy_modal_contents()
	_sync_modal_flag()


func show_defeat_snapshot_inspector(snap: Dictionary) -> void:
	if snap.is_empty() or not is_instance_valid(_enemy_anatomy_modal):
		return
	_inspected_enemy_ref = null
	_inspected_snapshot_ref = snap.duplicate(true)
	_enemy_modal_tab = 0
	_enemy_anatomy_modal.visible = true
	_enemy_anatomy_modal.move_to_front()
	_refresh_enemy_modal_contents()
	_sync_modal_flag()


func _refresh_enemy_modal_contents() -> void:
	if not is_instance_valid(_enemy_anatomy_modal):
		return
	var is_snap := not _inspected_snapshot_ref.is_empty()
	var en := _inspected_enemy_ref if (not is_snap and is_instance_valid(_inspected_enemy_ref) and not _inspected_enemy_ref.is_dead) else null
	if not is_snap and en == null:
		return

	if is_instance_valid(_enemy_modal_tabs_row):
		var act_st := UIThemeHelper.make_panel_style(Color(0.14, 0.28, 0.34, 1.0), UIThemeHelper.COL_ACCENT_CYAN, 5)
		var b_list := _enemy_modal_tabs_row.get_children()
		for i in range(b_list.size()):
			var b := b_list[i] as Button
			if b != null:
				if i == _enemy_modal_tab:
					b.add_theme_stylebox_override("normal", act_st)
				else:
					b.remove_theme_stylebox_override("normal")

	var show_diag := (_enemy_modal_tab == 1 or _enemy_modal_tab == 2)
	_enemy_anatomy_view.visible = show_diag
	if is_instance_valid(_enemy_modal_text):
		_enemy_modal_text.visible = not show_diag

	var is_dbg := (_enemy_modal_tab == 6)
	if show_diag:
		if is_snap:
			_enemy_anatomy_view.set_snapshot_data(_inspected_snapshot_ref, true)
		else:
			_enemy_anatomy_view.set_target_actor(en, false)
		if _enemy_modal_tab == 2:
			_enemy_anatomy_view._view_mode = AnatomyDiagramView.ViewMode.ORGANS
		else:
			_enemy_anatomy_view._view_mode = AnatomyDiagramView.ViewMode.BODY
		_enemy_anatomy_view.refresh()
		return

	var dc := get_parent() as DungeonController
	var g_tick := dc.turn_manager.global_tick if (dc != null and dc.turn_manager != null) else 0
	var lines: Array[String] = []
	var anat_state: AnatomyState = AnatomyState.from_dict(_inspected_snapshot_ref.get("anatomy_dict", {}), ContentRegistry.get_anatomy(StringName(String(_inspected_snapshot_ref.get("anatomy_id", ""))))) if is_snap else en.anatomy_state
	var tier := "characterized" if (is_snap or is_dbg or (anat_state != null and anat_state.discovery_tier in ["characterized", "studied"])) else (anat_state.discovery_tier if anat_state != null else "uninspected")
	var caps: Dictionary = _inspected_snapshot_ref.get("final_capabilities", {}) if is_snap else AnatomyCapabilityService.evaluate_actor_capabilities(en)

	match _enemy_modal_tab:
		0: # Overview
			if is_snap:
				lines.append("[b]%s — DEFEAT SNAPSHOT[/b] (Defeated @ Tick %d by %s)" % [
					String(_inspected_snapshot_ref.get("display_name", "Specimen")).to_upper(),
					int(_inspected_snapshot_ref.get("defeated_tick", 0)),
					String(_inspected_snapshot_ref.get("cause_label", "Combat"))
				])
				var dcause := String(_inspected_snapshot_ref.get("defeat_cause", ""))
				if dcause != "":
					lines.append("[color=#e85252][b]Causal Collapse:[/b] %s[/color]" % dcause)
				var cnodes: Array = _inspected_snapshot_ref.get("causal_defeat_nodes", [])
				if not cnodes.is_empty():
					lines.append("[b]Destroyed Causal Nodes:[/b] [color=#e85252]%s[/color]" % ", ".join(cnodes))
				lines.append("Seed: %d | Trait: %s" % [int(_inspected_snapshot_ref.get("individual_seed", 0)), String(_inspected_snapshot_ref.get("behavior_trait", "Standard"))])
			else:
				lines.append("[b]%s[/b] — HP %d/%d | %s (%dt typical)" % [
					en.data.display_name.to_upper(), en.current_hp, en.max_hp, TickScheduler.get_speed_category(en), TickScheduler.get_typical_delay(en)
				])
				lines.append("Combat State: [color=#e8bc52]%s[/color] | Next Ready: Tick %d" % [en.get_combat_state_label(g_tick), en.next_ready_tick])
				if not en.current_intent.is_empty():
					lines.append("\n[b]CURRENT INTENT[/b]\n" + EnemyIntentService.format_intent_summary(en, en.current_intent, g_tick))
				elif en.intent_text != "":
					lines.append("Intent: " + en.intent_text)
			var bgs: Array = caps.get("active_badges", [])
			lines.append("\n[b]Active Capabilities / Status:[/b] " + (", ".join(bgs) if not bgs.is_empty() else "Full capability"))

		3: # Mutations & Variations
			lines.append("[b]SPECIES & INDIVIDUAL MUTATIONS[/b]")
			var tr_ids := anat_state.applied_traits if anat_state != null else []
			if tr_ids.is_empty():
				lines.append("No atypical individual mutations present on this specimen.")
			else:
				for tid in tr_ids:
					var tr := ContentRegistry.get_variation_trait(StringName(tid))
					if tr != null:
						var known := is_dbg or is_snap or tier != "uninspected"
						if known:
							lines.append("✦ [b]%s[/b] (Individual Variation -> Node: %s)\n  %s" % [tr.display_name, String(tr.target_region_id), tr.clue_text])
						else:
							lines.append("? [color=#9ba3b0]Unidentified Structural Trait (Inspect target closer)[/color]")

		4: # Injuries & Active Statuses (shared ActiveStatusInstance parity with player)
			lines.append("[b]ACTIVE STATUSES & INJURY MODIFIERS[/b]")
			var s_insts: Array = _inspected_snapshot_ref.get("status_instances", []) if is_snap else InjuryStatusService.get_all_active_status_instances(en, g_tick)
			if s_insts.is_empty():
				lines.append("No active statuses or systemic trauma.")
			else:
				for si in s_insts:
					lines.append(InjuryStatusService.format_status_detail_bbcode(si))
					lines.append("")
			lines.append("[b]FUNCTIONAL CAPABILITY IMPACT[/b]")
			var prov: Array = caps.get("provenance", [])
			if prov.is_empty():
				lines.append("No functional injuries currently impairing capabilities.")
			else:
				for p in prov:
					var pd: Dictionary = p
					lines.append("▲ %s [color=#8b93a2](%s)[/color]" % [String(pd.get("explanation", "")), String(pd.get("recovery_rule", ""))])

		5: # Timeline / Post-Defeat Action History
			lines.append("[b]%s[/b]" % ("FINAL ACTION & INJURY HISTORY" if is_snap else "SCHEDULER TIMELINE & HISTORY"))
			if not is_snap and en != null:
				lines.append("Current Tick: %d | Next Ready: %d | State: %s" % [g_tick, en.next_ready_tick, en.get_combat_state_label(g_tick)])
				if not en.current_intent.is_empty():
					lines.append("Declared Intent resolves @ T%d (Commit @ T%d)" % [int(en.current_intent.get("expected_resolution_tick", 0)), int(en.current_intent.get("commit_tick", 0))])
			var hist: Array = _inspected_snapshot_ref.get("action_history", []) if is_snap else en.action_history
			for h in hist:
				var hd: Dictionary = h
				lines.append("• T%d: %s — %s" % [int(hd.get("tick", 0)), String(hd.get("label", "")), String(hd.get("detail", ""))])

		6: # Debug (full undiscovered raw data)
			lines.append("[color=#e8bc52][b]DEBUG / UNDISCOVERED DATA[/b][/color]")
			lines.append("Species ID: %s | Seed: %d" % [
				String(_inspected_snapshot_ref.get("species_id", en.data.id if en != null else "")),
				int(_inspected_snapshot_ref.get("individual_seed", en.individual_seed if en != null else 0))
			])
			if anat_state != null:
				for rid in anat_state.region_states.keys():
					var rs: Dictionary = anat_state.region_states[rid]
					lines.append("• Zone [b]%s[/b]: %d/%d (%s) | Arm C%d P%d B%d | Size:%s Diff:%+d Exp:%s" % [
						rid, int(rs.get("integrity", 0)), int(rs.get("max_integrity", 1)), String(rs.get("state", "normal")),
						int(rs.get("cut_armor", 0)), int(rs.get("pierce_armor", 0)), int(rs.get("blunt_armor", 0)),
						String(rs.get("size_class", "medium")), int(rs.get("precision_difficulty", 0)), String(rs.get("exposure_state", "exposed"))
					])
				for oid in anat_state.organ_states.keys():
					var org: Dictionary = anat_state.organ_states[oid]
					lines.append("• Organ [b]%s[/b] (%s): %d/%d (%s)" % [
						String(org.get("display_name", oid)), String(org.get("region_id", "")),
						int(org.get("integrity", 0)), int(org.get("max_integrity", 1)), String(org.get("state", "normal"))
					])

	if is_instance_valid(_enemy_modal_text):
		_enemy_modal_text.text = "\n".join(lines)


func set_run_mode_active(enabled: bool) -> void:
	_run_mode_active = enabled
	if is_instance_valid(_run_badge_btn):
		_run_badge_btn.text = "[R] RUN: ON" if enabled else "[R] RUN: OFF"
		if enabled:
			_run_badge_btn.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.14, 0.30, 0.22, 1.0), UIThemeHelper.COL_ACCENT_GREEN, 4))
		else:
			_run_badge_btn.remove_theme_stylebox_override("normal")


func toggle_controls_modal() -> void:
	if is_instance_valid(_controls_modal):
		_controls_modal.visible = not _controls_modal.visible
		if _controls_modal.visible:
			_controls_modal.move_to_front()
		_sync_modal_flag()


func _toggle_timeline_strip() -> void:
	if is_instance_valid(_timeline_panel):
		_timeline_panel.visible = not _timeline_panel.visible
		if _cached_player != null:
			refresh_all(_cached_player, _cached_turn, _cached_room)


func toggle_target_diagnostics() -> void:
	if is_instance_valid(_diag_panel):
		_diag_panel.visible = not _diag_panel.visible


func is_target_diagnostics_visible() -> bool:
	return is_instance_valid(_diag_panel) and _diag_panel.visible


func update_target_diagnostics(d: Dictionary) -> void:
	if not is_instance_valid(_diag_lbl):
		return
	var sp: Vector2 = d.get("screen_pos", Vector2.ZERO)
	var wp: Vector2 = d.get("world_pos", Vector2.ZERO)
	var cell: Vector2i = d.get("cell", Vector2i.ZERO)
	var cc: Vector2 = d.get("cell_center", Vector2.ZERO)
	var cz: Vector2 = d.get("camera_zoom", Vector2.ONE)
	var co: Vector2 = d.get("camera_offset", Vector2.ZERO)
	_diag_lbl.text = "TARGET DIAGNOSTICS [F3]\nScreen: (%.1f, %.1f) | World: (%.1f, %.1f)\nCell: %s | Center: (%.1f, %.1f)\nActor: %s | Valid: %s (%s)\nCam Zoom: %s | Offset: %s" % [
		sp.x, sp.y, wp.x, wp.y, str(cell), cc.x, cc.y,
		String(d.get("actor_id", "-")), str(d.get("valid", true)), String(d.get("reason", "")),
		str(cz), str(co),
	]


func is_screen_point_over_hud(screen_pos: Vector2) -> bool:
	for p in _hud_blocking_panels:
		if is_instance_valid(p) and p.visible and p.get_global_rect().has_point(screen_pos):
			return true
	for modal in [_interact_modal, _readable_modal, _inventory_modal, _log_history_panel, _shop_modal, _map_modal, _controls_modal, _body_modal, _enemy_anatomy_modal, _status_detail_modal, _pause_modal]:
		if is_instance_valid(modal) and modal.visible and modal.get_global_rect().has_point(screen_pos):
			return true
	return false


func _show_status_detail_popup(inst: Dictionary) -> void:
	if not is_instance_valid(_status_detail_modal) or not is_instance_valid(_status_detail_lbl):
		return
	_status_detail_lbl.text = InjuryStatusService.format_status_detail_bbcode(inst)
	_status_detail_modal.visible = true
	_status_detail_modal.move_to_front()
	_sync_modal_flag()


func show_player_hit_feedback(ev: PresentationEvent) -> void:
	if ev == null or not is_instance_valid(_hit_feedback_panel) or not is_instance_valid(_hit_feedback_lbl):
		return
	var rname := String(ev.extra.get("region_name", ev.cause_name))
	var l_dmg := int(ev.extra.get("local_dmg", 0))
	var hp_dmg := int(ev.extra.get("hp_dmg", ev.amount))
	var integ := int(ev.extra.get("integrity", 0))
	var max_i := maxi(1, int(ev.extra.get("max_integrity", 1)))
	var new_st := String(ev.extra.get("new_state", "normal")).replace("_", " ").capitalize()
	var eff := String(ev.extra.get("effect_summary", ""))
	var impact_line := eff if eff != "" else ("Condition: %s (No stat penalty yet)" % new_st)
	_hit_feedback_lbl.text = "[b][color=#ff6454]HIT: %s[/color][/b] (-%d HP · %d/%d Dur [-%d]) -> [color=#e8bc52]%s[/color]\n%s" % [
		rname, hp_dmg, integ, max_i, l_dmg, new_st, impact_line
	]
	_hit_feedback_panel.visible = true
	_hit_feedback_panel.move_to_front()
	_hit_feedback_seq += 1
	var my_seq := _hit_feedback_seq
	if DisplayServer.get_name() != "headless":
		if is_instance_valid(_hit_flash_overlay):
			_hit_flash_overlay.visible = true
			_hit_flash_overlay.color = Color(0.92, 0.14, 0.14, 0.24)
			var tw_f := create_tween()
			tw_f.tween_property(_hit_flash_overlay, "color:a", 0.0, 0.26)
			tw_f.tween_callback(func() -> void:
				if is_instance_valid(_hit_flash_overlay):
					_hit_flash_overlay.visible = false
			)
		get_tree().create_timer(3.6).timeout.connect(func() -> void:
			if is_instance_valid(_hit_feedback_panel) and _hit_feedback_seq == my_seq:
				_hit_feedback_panel.visible = false
		)


func toggle_pause_menu() -> void:
	for modal in [_interact_modal, _readable_modal, _inventory_modal, _log_history_panel, _shop_modal, _map_modal, _controls_modal, _body_modal, _enemy_anatomy_modal, _status_detail_modal]:
		if is_instance_valid(modal) and modal.visible:
			modal.visible = false
			_sync_modal_flag()
			return
	_pause_modal.visible = not _pause_modal.visible
	_sync_modal_flag()


func _toggle_log_history() -> void:
	_log_history_panel.visible = not _log_history_panel.visible
	_sync_modal_flag()


func _sync_modal_flag() -> void:
	var any_open := _interact_modal.visible or _readable_modal.visible or _inventory_modal.visible or _pause_modal.visible or _log_history_panel.visible or _shop_modal.visible or _map_modal.visible or _controls_modal.visible or (is_instance_valid(_body_modal) and _body_modal.visible) or (is_instance_valid(_enemy_anatomy_modal) and _enemy_anatomy_modal.visible) or (is_instance_valid(_status_detail_modal) and _status_detail_modal.visible)
	modal_visibility_changed.emit(any_open)
	modal_visibility_changed.emit(any_open)


func _refresh_inventory_tab() -> void:
	for c in _inv_weapon_bar.get_children():
		c.queue_free()

	var lines: Array[String] = []
	match _inv_current_tab:
		0: # Loadout & Gear
			var pw := CampaignState.get_primary_weapon()
			var sh := CampaignState.get_offhand_shield()
			lines.append("[b]Primary Weapon:[/b] %s (Base %d DMG)" % [pw.display_name if pw != null else "Unarmed", pw.damage if pw != null else 10])
			lines.append("[b]Offhand Shield:[/b] %s" % (sh.display_name if sh != null else "None"))
			var prot_names: Array[String] = []
			for slot in CampaignState.equipped_protection.keys():
				var eq_id := String(CampaignState.equipped_protection[slot])
				if eq_id != "":
					var pd := ContentRegistry.get_protection(StringName(eq_id))
					prot_names.append(pd.display_name if pd != null else eq_id)
			lines.append("[b]Protection Coverage:[/b] %s" % (", ".join(prot_names) if not prot_names.is_empty() else "None"))
			lines.append("[b]Body Modifications:[/b] %s" % ("Conductive Graft" if CampaignState.has_mutation("conductive_graft") else "None"))
			var mod_names: Array[String] = []
			for m in CampaignState.get_active_modules():
				mod_names.append("%s (%s)" % [m.display_name, String(m.slot).capitalize()])
			lines.append("[b]Installed Augments:[/b] %s" % (", ".join(mod_names) if not mod_names.is_empty() else "None"))
			lines.append("[b]Active Weapon Arts:[/b]")
			for art in WeaponArtResolver.get_active_weapon_arts(_cached_player):
				lines.append("  - %s (%d Stm, %d Time): %s" % [art.display_name, art.stamina_cost, art.time_cost, art.description])
		1: # Samples
			lines.append("[b]Field Specimen Case:[/b] %d / %d slots used" % [CampaignState.run_specimen_container_used, CampaignState.run_specimen_container_capacity])
			lines.append("[b]Unsecured Cargo (at risk on death):[/b]")
			if CampaignState.run_carried_cargo.is_empty() and CampaignState.run_dragged_remains.is_empty():
				lines.append("  None carried or dragged.")
			else:
				if not CampaignState.run_carried_cargo.is_empty():
					lines.append("  - Carrying: %s" % String(CampaignState.run_carried_cargo.get("display_name", "Cargo")))
				if not CampaignState.run_dragged_remains.is_empty():
					lines.append("  - Dragging: %s" % String(CampaignState.run_dragged_remains.get("display_name", "Remains")))
			lines.append("")
			lines.append("[b]Secured Samples (persist on death):[/b]")
			if CampaignState.secured_samples.is_empty():
				lines.append("  No samples secured yet.")
			else:
				for sid in CampaignState.secured_samples.keys():
					var item := ContentRegistry.get_item(StringName(sid))
					var qty := int(CampaignState.secured_samples[sid])
					var fam := String(item.sample_family).capitalize() if item != null else ""
					lines.append("  - %s x%d [%s]" % [item.display_name if item != null else sid, qty, fam])
			if not CampaignState.archive_tablets.is_empty():
				var dec := CampaignState.deciphered_tablets.has("archive_tablet")
				lines.append("  - Archive Tablet x1 (%s)" % ("Deciphered" if dec else "Undeciphered"))
		2: # Supplies & Salvage
			lines.append("[b]Run Wallet (at risk on death):[/b] %d Credits" % CampaignState.run_credits)
			lines.append("[b]Banked HQ Credits:[/b] %d Credits" % CampaignState.campaign_credits)
			lines.append("[b]Field Consumables:[/b]")
			lines.append("  - Field Medkits: %d / 3" % int(CampaignState.run_consumables.get("field_medkit", 0)))
			lines.append("  - Smoke Canisters: %d / 2" % int(CampaignState.run_consumables.get("smoke_canister", 0)))
			lines.append("  - Spore Suppressants: %d / 3" % int(CampaignState.run_consumables.get("spore_suppressant", 0)))
			lines.append("[b]Secured Mechanical Salvage:[/b] %d" % int(CampaignState.secured_resources.get("mechanical_salvage", 0)))
		3: # Knowledge
			lines.append("[b]Recorded Knowledge Notes:[/b]")
			if CampaignState.knowledge_notes.is_empty():
				lines.append("  Inspect terminals and desks in the Annex to record notes.")
			else:
				for nid in CampaignState.knowledge_notes:
					var note := ContentRegistry.get_knowledge(nid)
					lines.append("  [b]%s:[/b] %s" % [note.get("title", nid), note.get("body", "")])
	_inv_tab_content.text = "\n".join(lines)
