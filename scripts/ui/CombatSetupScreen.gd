class_name CombatSetupScreen
extends Control

var _current_tab: int = 0 # 0 = Body, 1 = Weapons
var _selected_stat_id: String = "max_stamina"
var _art_filter: StringName = &"all"

var _body_tab_btn: Button
var _weapons_tab_btn: Button
var _tab_host: Control
var _controls_modal: PanelContainer
var _anatomy_view: AnatomyDiagramView
var _stat_breakdown_lbl: RichTextLabel
var _attr_summary_lbl: Label
var _weapon_detail_scroll: ScrollContainer
var _selected_art_detail: RichTextLabel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ContentRegistry.ensure_loaded()
	ShortcutRegistry.ensure_input_map()
	theme = UIThemeHelper.build_theme()
	CampaignState.settings_changed.connect(func() -> void: theme = UIThemeHelper.build_theme())
	CampaignState.campaign_changed.connect(_refresh_current_tab)
	_build_ui()
	_refresh_current_tab()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_C:
			if is_instance_valid(_controls_modal):
				_controls_modal.visible = not _controls_modal.visible
			get_viewport().set_input_as_handled()
		elif kev.is_action_pressed("cancel"):
			if is_instance_valid(_controls_modal) and _controls_modal.visible:
				_controls_modal.visible = false
				get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.035, 0.04, 0.055, 1.0)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(root_vbox)

	# Header bar
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	root_vbox.add_child(hdr)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hdr.add_child(hbox)

	var title := Label.new()
	title.text = "COMBAT SETUP — THE MYCELIUM ANNEX"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	hbox.add_child(title)

	_body_tab_btn = Button.new()
	_body_tab_btn.text = "1. Body & Stats"
	_body_tab_btn.focus_mode = Control.FOCUS_NONE
	_body_tab_btn.pressed.connect(func() -> void:
		_current_tab = 0
		_refresh_current_tab()
	)
	hbox.add_child(_body_tab_btn)

	_weapons_tab_btn = Button.new()
	_weapons_tab_btn.text = "2. Weapons & Arts"
	_weapons_tab_btn.focus_mode = Control.FOCUS_NONE
	_weapons_tab_btn.pressed.connect(func() -> void:
		_current_tab = 1
		_refresh_current_tab()
	)
	hbox.add_child(_weapons_tab_btn)

	var ctrl_btn := Button.new()
	ctrl_btn.text = "[C] Controls"
	ctrl_btn.focus_mode = Control.FOCUS_NONE
	ctrl_btn.pressed.connect(func() -> void:
		if is_instance_valid(_controls_modal):
			_controls_modal.visible = true
	)
	hbox.add_child(ctrl_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Title"
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.pressed.connect(func() -> void: SceneRouter.go_to_main_menu())
	hbox.add_child(menu_btn)

	var start_btn := Button.new()
	start_btn.text = "Begin Expedition ->"
	start_btn.focus_mode = Control.FOCUS_NONE
	start_btn.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.12, 0.28, 0.22, 1.0), UIThemeHelper.COL_ACCENT_GREEN, 6))
	start_btn.pressed.connect(_on_begin_expedition)
	hbox.add_child(start_btn)

	# Main Content Area
	_tab_host = Control.new()
	_tab_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_tab_host)

	_controls_modal = UIThemeHelper.build_controls_help_modal(self, func() -> void:
		_controls_modal.visible = false
	)


func _refresh_current_tab() -> void:
	if not is_instance_valid(_tab_host):
		return
	for c in _tab_host.get_children():
		c.queue_free()

	var active_sb := UIThemeHelper.make_panel_style(Color(0.14, 0.28, 0.34, 1.0), UIThemeHelper.COL_ACCENT_CYAN, 6)
	if _current_tab == 0:
		_body_tab_btn.add_theme_stylebox_override("normal", active_sb)
		_weapons_tab_btn.remove_theme_stylebox_override("normal")
		_build_body_tab()
	else:
		_weapons_tab_btn.add_theme_stylebox_override("normal", active_sb)
		_body_tab_btn.remove_theme_stylebox_override("normal")
		_build_weapons_tab()


func _build_body_tab() -> void:
	var split := HBoxContainer.new()
	split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 10)
	_tab_host.add_child(split)

	# Left: Visual Anatomy Diagram
	var left_wrap := PanelContainer.new()
	left_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_wrap.size_flags_stretch_ratio = 1.65
	left_wrap.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_DARK, UIThemeHelper.COL_BORDER, 8))
	split.add_child(left_wrap)

	_anatomy_view = AnatomyDiagramView.new()
	_anatomy_view.set_player_preview_state(null)
	left_wrap.add_child(_anatomy_view)

	# Right: Transparent Attributes, Derived Stats & Prototype Protection Gear
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.custom_minimum_size = Vector2(280, 0)
	right_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	split.add_child(right_panel)

	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 6)
	right_panel.add_child(rvbox)

	var attr_hdr := Label.new()
	attr_hdr.text = "ATTRIBUTES & DERIVED STATS"
	attr_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	rvbox.add_child(attr_hdr)

	_attr_summary_lbl = Label.new()
	_attr_summary_lbl.add_theme_font_size_override("font_size", 11)
	_attr_summary_lbl.text = "Strength: %d   Speed: %d   Stamina: %d   (Lvl %d)" % [
		CampaignState.player_strength, CampaignState.player_speed, CampaignState.player_stamina_attr, CampaignState.player_level
	]
	rvbox.add_child(_attr_summary_lbl)

	var stat_grid := GridContainer.new()
	stat_grid.columns = 2
	stat_grid.add_theme_constant_override("h_separation", 4)
	stat_grid.add_theme_constant_override("v_separation", 4)
	rvbox.add_child(stat_grid)

	var stat_defs := [
		["body_status", "Body & Vitals"],
		["armor_burden", "Armor & Weight"],
		["max_stamina", "Max Stamina"],
		["stamina_recovery", "Catch Breath"],
		["action_delay_factor", "Action Delay"],
		["handling_score", "Handling"],
		["impact_force", "Impact & Force"],
		["dash_time_cost", "Dash Timing"],
	]
	for sd in stat_defs:
		var sid := String(sd[0])
		var b := Button.new()
		b.text = String(sd[1])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if sid == _selected_stat_id:
			b.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.14, 0.28, 0.34, 1.0), UIThemeHelper.COL_ACCENT_CYAN, 4))
		b.pressed.connect(func() -> void:
			_selected_stat_id = sid
			_refresh_current_tab()
		)
		stat_grid.add_child(b)

	_stat_breakdown_lbl = RichTextLabel.new()
	_stat_breakdown_lbl.bbcode_enabled = true
	_stat_breakdown_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stat_breakdown_lbl.add_theme_font_size_override("normal_font_size", 11)
	rvbox.add_child(_stat_breakdown_lbl)
	_stat_breakdown_lbl.text = _get_stat_breakdown_text(_selected_stat_id)

	rvbox.add_child(HSeparator.new())
	var prot_hdr := Label.new()
	prot_hdr.text = "ARMOR LOADOUT & TRADE-OFFS (%.1f kg | %+d%% Delay)" % [
		ProtectionResolver.get_total_armor_weight(), roundi(ProtectionResolver.get_total_armor_delay_pct() * 100.0)
	]
	prot_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	rvbox.add_child(prot_hdr)

	var prot_grid := GridContainer.new()
	prot_grid.columns = 2
	prot_grid.add_theme_constant_override("h_separation", 4)
	prot_grid.add_theme_constant_override("v_separation", 4)
	rvbox.add_child(prot_grid)

	var arm_slots := ProtectionResolver.get_player_armor_slots()
	var prot_list := ContentRegistry.get_all_protection()
	var slot_rank := {"head": 0, "body": 1, "hands": 2, "feet": 3}
	prot_list.sort_custom(func(a: ProtectionData, b: ProtectionData) -> bool:
		var ra := int(slot_rank.get(a.get_normalized_slot(), 9))
		var rb := int(slot_rank.get(b.get_normalized_slot(), 9))
		if ra != rb:
			return ra < rb
		return a.armor_weight < b.armor_weight
	)
	for pd: ProtectionData in prot_list:
		var slot := pd.get_normalized_slot()
		var pid_s := String(pd.id)
		var is_eq := String(CampaignState.equipped_protection.get(slot, "")) == pid_s
		var cur_d := int((arm_slots.get(slot, {}) as Dictionary).get("durability", pd.max_durability)) if is_eq else pd.max_durability
		var pb := Button.new()
		pb.text = "%s %s (%s · %d/%d)" % ["✓" if is_eq else "+", pd.display_name, slot.capitalize(), cur_d, pd.max_durability]
		pb.icon = AssetRegistry.resolve_texture(pd.icon_id if pd.icon_id != "" else pid_s)
		pb.expand_icon = true
		pb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pb.custom_minimum_size = Vector2(0, 26)
		pb.focus_mode = Control.FOCUS_NONE
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.add_theme_font_size_override("font_size", 10)
		pb.tooltip_text = "%s\nSlot: %s (%s) | %.1f kg | Delay: +%d%% | PenRes: %d\nCut %d · Pierce %d · Blunt %d" % [
			pd.description, slot.capitalize(), String(pd.weight_class).capitalize(), pd.armor_weight, roundi(pd.delay_penalty_pct * 100.0),
			pd.penetration_resistance, pd.get_channel_protection(&"cut"), pd.get_channel_protection(&"pierce"), pd.get_channel_protection(&"blunt")
		]
		if is_eq:
			pb.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.10, 0.20, 0.28, 1.0), Color(0.30, 0.66, 0.88, 1.0), 4))
		var cap_id := pid_s
		var cap_slot := slot
		pb.pressed.connect(func() -> void:
			if String(CampaignState.equipped_protection.get(cap_slot, "")) == cap_id:
				CampaignState.unequip_protection_slot(cap_slot)
			else:
				CampaignState.equip_protection_item(cap_id)
		)
		prot_grid.add_child(pb)

	var rep_btn := Button.new()
	rep_btn.text = "Repair Worn Armor Durability"
	rep_btn.focus_mode = Control.FOCUS_NONE
	rep_btn.add_theme_font_size_override("font_size", 10)
	rep_btn.pressed.connect(func() -> void:
		CampaignState.repair_all_armor_at_hq(true)
	)
	rvbox.add_child(rep_btn)


func _get_stat_breakdown_text(stat_id: String) -> String:
	var pw := CampaignState.get_primary_weapon()
	var bd: Dictionary = {}
	match stat_id:
		"body_status": bd = StatResolver.resolve_body_status(null)
		"armor_burden": bd = StatResolver.resolve_armor_burden(null)
		"max_stamina": bd = StatResolver.resolve_max_stamina(null)
		"stamina_recovery": bd = StatResolver.resolve_stamina_recovery(null)
		"action_delay_factor": bd = StatResolver.resolve_action_delay_factor(null)
		"handling_score": bd = StatResolver.resolve_handling_score(null, pw)
		"impact_force": bd = StatResolver.resolve_impact_force(null, pw)
		"dash_time_cost": bd = StatResolver.resolve_dash_timing(null)
		_: bd = StatResolver.resolve_body_status(null)
	return StatResolver.format_breakdown_bbcode(bd)


func _build_weapons_tab() -> void:
	var split := HBoxContainer.new()
	split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 10)
	_tab_host.add_child(split)

	# Left Column: Weapon & Shield Selection List
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(245, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 8))
	split.add_child(left_panel)

	var lvbox := VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 5)
	left_panel.add_child(lvbox)

	var pw_hdr := Label.new()
	pw_hdr.text = "PRIMARY WEAPON (TEST ARMORY)"
	pw_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	pw_hdr.add_theme_font_size_override("font_size", 11)
	lvbox.add_child(pw_hdr)

	var pw := CampaignState.get_primary_weapon()
	var sh := CampaignState.get_offhand_shield()

	var primary_order: Array[String] = ["arming_sword", "field_axe", "breach_spear", "heavy_maul", "utility_dagger", "greatsword", "unarmed"]
	for wid: String in primary_order:
		var w := ContentRegistry.get_weapon(StringName(wid))
		if w == null:
			continue
		var is_eq: bool = (pw != null and String(pw.id) == wid)
		var btn := Button.new()
		btn.text = "%s (%s)" % [w.display_name, "2H" if w.hand_requirement >= 2 else "1H"]
		btn.icon = PixelSprites.get_sprite(w.icon_id if w.icon_id != "" else String(w.id))
		btn.expand_icon = true
		btn.custom_minimum_size = Vector2(0, 28)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		if is_eq:
			btn.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.14, 0.28, 0.34, 1.0), UIThemeHelper.COL_ACCENT_CYAN, 5))
		var cap_wid: String = wid
		btn.pressed.connect(func() -> void: CampaignState.equip_primary_weapon(cap_wid))
		lvbox.add_child(btn)

	lvbox.add_child(HSeparator.new())
	var sh_hdr := Label.new()
	sh_hdr.text = "OFFHAND SHIELD"
	sh_hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	sh_hdr.add_theme_font_size_override("font_size", 11)
	lvbox.add_child(sh_hdr)

	var two_handed_locked := (pw != null and (pw.hand_requirement >= 2 or not pw.offhand_compatible))
	if two_handed_locked:
		var lock_lbl := Label.new()
		lock_lbl.text = "Two-handed weapon: offhand unavailable"
		lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock_lbl.add_theme_font_size_override("font_size", 10)
		lock_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
		lvbox.add_child(lock_lbl)

	var none_sh := Button.new()
	none_sh.text = "No Shield"
	none_sh.alignment = HORIZONTAL_ALIGNMENT_LEFT
	none_sh.focus_mode = Control.FOCUS_NONE
	none_sh.disabled = two_handed_locked
	if not two_handed_locked and sh == null:
		none_sh.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.14, 0.28, 0.34, 1.0), UIThemeHelper.COL_ACCENT_CYAN, 5))
	none_sh.pressed.connect(func() -> void: CampaignState.equip_offhand_shield(""))
	lvbox.add_child(none_sh)

	var shield_ids: Array[String] = ["buckler_shield", "riot_shield"]
	for sid: String in shield_ids:
		var sw := ContentRegistry.get_weapon(StringName(sid))
		if sw == null:
			continue
		var is_sh_eq: bool = (sh != null and String(sh.id) == sid)
		var sb := Button.new()
		sb.text = sw.display_name
		sb.icon = PixelSprites.get_sprite(sw.icon_id if sw.icon_id != "" else String(sw.id))
		sb.expand_icon = true
		sb.custom_minimum_size = Vector2(0, 28)
		sb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sb.focus_mode = Control.FOCUS_NONE
		sb.disabled = two_handed_locked
		if two_handed_locked:
			sb.tooltip_text = "Two-handed weapon: offhand unavailable"
		if is_sh_eq:
			sb.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.14, 0.28, 0.34, 1.0), UIThemeHelper.COL_ACCENT_CYAN, 5))
		var cap_sid: String = sid
		sb.pressed.connect(func() -> void: CampaignState.equip_offhand_shield(cap_sid))
		lvbox.add_child(sb)

	# Right Column: Weapon Summary + Filter Bar + Full Moveset Art Cards
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_DARK, UIThemeHelper.COL_BORDER, 8))
	split.add_child(right_panel)

	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 6)
	right_panel.add_child(rvbox)

	if pw != null:
		var w_hdr := HBoxContainer.new()
		w_hdr.add_theme_constant_override("separation", 8)
		rvbox.add_child(w_hdr)
		var w_ico := TextureRect.new()
		w_ico.texture = PixelSprites.get_sprite(pw.icon_id if pw.icon_id != "" else String(pw.id))
		w_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		w_ico.custom_minimum_size = Vector2(32, 32)
		w_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		w_hdr.add_child(w_ico)

		var w_info := VBoxContainer.new()
		w_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w_hdr.add_child(w_info)
		var w_title := Label.new()
		var hands_str := "Two-Handed" if pw.hand_requirement >= 2 else "One-Handed"
		var str_ok := CampaignState.player_strength >= pw.handling_requirement
		w_title.text = "%s — %s | Reach %d-%d | Base %d %s | Req Str %d (%s)" % [
			pw.display_name, hands_str, pw.min_reach, pw.base_reach, pw.damage, String(pw.damage_channel).capitalize(),
			pw.handling_requirement, "OK" if str_ok else "STRAIN -25%"
		]
		w_title.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER if str_ok else UIThemeHelper.COL_ACCENT_RED)
		w_info.add_child(w_title)

		var w_desc := Label.new()
		w_desc.text = pw.description + ((" + Offhand: %s" % sh.display_name) if sh != null else "")
		w_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w_desc.add_theme_font_size_override("font_size", 10)
		w_desc.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
		w_info.add_child(w_desc)

	# Filter buttons (Section 2.2)
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 4)
	rvbox.add_child(filter_row)
	var f_lbl := Label.new()
	f_lbl.text = "Filter Arts:"
	f_lbl.add_theme_font_size_override("font_size", 10)
	filter_row.add_child(f_lbl)

	var filters := [
		[&"all", "All"],
		[&"attack", "Attack"],
		[&"movement", "Movement"],
		[&"control", "Control"],
		[&"defence", "Counter / Defence"],
	]
	for flt in filters:
		var fid: StringName = flt[0]
		var fb := Button.new()
		fb.text = String(flt[1])
		fb.focus_mode = Control.FOCUS_NONE
		fb.add_theme_font_size_override("font_size", 10)
		if fid == _art_filter:
			fb.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.14, 0.28, 0.34, 1.0), UIThemeHelper.COL_ACCENT_CYAN, 4))
		fb.pressed.connect(func() -> void:
			_art_filter = fid
			_refresh_current_tab()
		)
		filter_row.add_child(fb)

	# Weapon Art Cards ScrollGrid
	_weapon_detail_scroll = ScrollContainer.new()
	_weapon_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_weapon_detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvbox.add_child(_weapon_detail_scroll)

	var cards_grid := GridContainer.new()
	cards_grid.columns = 2
	cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_grid.add_theme_constant_override("h_separation", 8)
	cards_grid.add_theme_constant_override("v_separation", 8)
	_weapon_detail_scroll.add_child(cards_grid)

	var active_arts := WeaponArtResolver.get_active_weapon_arts(null)
	var slot_num := 1
	for art in active_arts:
		if _art_filter != &"all" and art.action_category != _art_filter:
			slot_num += 1
			continue
		cards_grid.add_child(_build_art_card(art, slot_num))
		slot_num += 1

	_selected_art_detail = RichTextLabel.new()
	_selected_art_detail.bbcode_enabled = true
	_selected_art_detail.custom_minimum_size = Vector2(0, 74)
	_selected_art_detail.add_theme_font_size_override("normal_font_size", 10)
	_selected_art_detail.text = "[color=#9ba3b0]Click [Details] on any weapon art card to inspect its full tick/stamina modifier breakdown.[/color]"
	rvbox.add_child(_selected_art_detail)


func _build_art_card(art: WeaponArtData, slot_num: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 7))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	vbox.add_child(hdr)

	var ico := TextureRect.new()
	ico.texture = PixelSprites.get_sprite(art.icon_id if art.icon_id != "" else "art_sword")
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.custom_minimum_size = Vector2(16, 16)
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr.add_child(ico)

	var name_lbl := Label.new()
	name_lbl.text = "%s" % art.display_name.to_upper()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	hdr.add_child(name_lbl)

	var key_lbl := Label.new()
	key_lbl.text = "[%d]" % slot_num if slot_num <= 9 else ""
	key_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	hdr.add_child(key_lbl)

	var role_lbl := Label.new()
	role_lbl.text = "%s · %s · %s%s" % [
		art.role_label.to_upper(),
		String(art.targeting_shape).replace("_", " ").to_upper(),
		String(art.damage_channel).to_upper(),
		(" · [MERGED -> Gap Strike]" if art.audit_status == &"MERGE" else (" · [%s]" % String(art.audit_status) if art.audit_status == &"REDESIGN" else "")),
	]
	role_lbl.add_theme_font_size_override("font_size", 9)
	role_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	vbox.add_child(role_lbl)

	var stm_res := StatResolver.resolve_art_stamina_cost(null, art)
	var time_res := StatResolver.resolve_art_time_cost(null, art)
	var eff_stm := int(stm_res["final_value"])
	var eff_time := int(time_res["final_value"])
	var stats_lbl := Label.new()
	stats_lbl.add_theme_font_size_override("font_size", 10)
	stats_lbl.text = "Stamina: %d   Time: %d ticks (base %d)   Range: %d-%d   Targets: %d" % [
		eff_stm, eff_time, art.time_cost, art.min_range, art.max_range, art.target_limit
	]
	vbox.add_child(stats_lbl)

	var fx_parts: Array[String] = []
	if art.movement_pattern != &"none":
		fx_parts.append("Move: %s" % String(art.movement_pattern).replace("_", " ").capitalize())
	if art.knockback_distance > 0:
		fx_parts.append("Push %d" % art.knockback_distance)
	if art.pull_distance > 0:
		fx_parts.append("Pull %d" % art.pull_distance)
	if art.interrupt_power > 0:
		fx_parts.append("Interrupt %d" % art.interrupt_power)
	if art.stagger_turns > 0:
		fx_parts.append("Stagger %dt" % art.stagger_turns)
	if art.applies_opening_turns > 0:
		fx_parts.append("Opening %dt" % art.applies_opening_turns)
	if art.armor_penetration > 0:
		fx_parts.append("AP %d" % art.armor_penetration)
	if art.precision_capable:
		fx_parts.append("Precision Region")
	if art.requires_enemy_telegraph:
		fx_parts.append("Counter Bonus vs Telegraph")
	if art.disarms_weapon:
		fx_parts.append("Throws Weapon")

	var desc_lbl := Label.new()
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 10)
	desc_lbl.text = art.description + (("\n" + " · ".join(fx_parts)) if not fx_parts.is_empty() else "")
	vbox.add_child(desc_lbl)

	var foot := HBoxContainer.new()
	vbox.add_child(foot)
	var pw := CampaignState.get_primary_weapon()
	var req_str := (pw.handling_requirement if pw != null else 1) + art.handling_requirement_bonus
	if CampaignState.player_strength < req_str:
		var warn := Label.new()
		warn.text = "Str %d req (have %d): -25%% impact" % [req_str, CampaignState.player_strength]
		warn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		warn.add_theme_font_size_override("font_size", 9)
		warn.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
		foot.add_child(warn)
	else:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(sp)

	var det_btn := Button.new()
	det_btn.text = "Details"
	det_btn.focus_mode = Control.FOCUS_NONE
	det_btn.add_theme_font_size_override("font_size", 9)
	det_btn.pressed.connect(func() -> void:
		if is_instance_valid(_selected_art_detail):
			_selected_art_detail.text = StatResolver.format_breakdown_bbcode(time_res) + "\n" + StatResolver.format_breakdown_bbcode(stm_res)
	)
	foot.add_child(det_btn)

	return card


func _on_begin_expedition() -> void:
	CampaignState.prepare_expedition_briefing()
	SaveManager.save_campaign()
	SceneRouter.go_to_dungeon()
