class_name ExpeditionSummary
extends Control

var summary_data: Dictionary = {}
var _show_seed_details: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIThemeHelper.build_theme()
	CampaignState.settings_changed.connect(func() -> void: theme = UIThemeHelper.build_theme())
	_build_ui()


func _build_ui() -> void:
	for c in get_children():
		c.queue_free()

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.035, 0.04, 0.055, 1.0)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(720, 480)
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 16))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var outcome := String(summary_data.get("outcome", "died"))
	var extracted := (outcome == "extracted")

	var hdr := Label.new()
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 18)
	if extracted:
		hdr.text = "EXPEDITION #%d DEBRIEF — EXTRACTED" % int(summary_data.get("expedition_number", 1))
		hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_GREEN)
	else:
		hdr.text = "EXPEDITION #%d DEBRIEF — EMERGENCY RECOVERY" % int(summary_data.get("expedition_number", 1))
		hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_RED)
	vbox.add_child(hdr)

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var rooms: Array = summary_data.get("rooms_visited", [])
	var total_rooms := int(summary_data.get("total_rooms_in_run", 13))
	var opt_rooms: Array = summary_data.get("optional_rooms_entered", [])
	var samples: Dictionary = summary_data.get("samples_secured", {})
	var discoveries: Array = summary_data.get("discoveries", [])
	var highlights: Array = summary_data.get("highlights", [])
	var telem: Dictionary = summary_data.get("telemetry", {})
	var arch_kills: Dictionary = summary_data.get("defeated_by_archetype", {})

	var sample_strs: Array[String] = []
	for sid in samples.keys():
		var item := ContentRegistry.get_item(StringName(sid))
		sample_strs.append("%s x%d" % [item.display_name if item != null else String(sid), int(samples[sid])])

	var kill_strs: Array[String] = []
	for aid in arch_kills.keys():
		var ac := ContentRegistry.get_actor(StringName(aid))
		kill_strs.append("%s x%d" % [ac.display_name if ac != null else String(aid), int(arch_kills[aid])])

	var fo_name := String(summary_data.get("field_order_name", "None"))
	var fo_done := bool(summary_data.get("field_order_completed", false))
	var fo_pay := int(summary_data.get("field_order_payout", 0))
	var fo_line := "None Accepted"
	if String(summary_data.get("field_order_id", "")) != "":
		if extracted and fo_done:
			fo_line = "[color=#5cd68f]%s — COMPLETED (+%d Banked Cr)[/color]" % [fo_name, fo_pay]
		elif fo_done:
			fo_line = "[color=#e6574c]%s — Complete but No Payout on Death[/color]" % fo_name
		else:
			fo_line = "%s — Incomplete" % fo_name

	var lines: Array[String] = []
	lines.append("[color=#62d8e8][b]EXPEDITION OVERVIEW[/b][/color]  Route: %s · Branch: %s · Boss Arena: %s" % [
		String(summary_data.get("topology_name", "Split Branch")),
		String(summary_data.get("selected_branch", "Standard")),
		String(summary_data.get("boss_arena_variant_id", "arena_conduit_floor")).replace("arena_", "").replace("_", " ").capitalize(),
	])
	lines.append("[color=#62d8e8][b]INCIDENT & ORDER[/b][/color]     %s · %s" % [
		String(summary_data.get("incident_name", "Routine")),
		fo_line,
	])
	if _show_seed_details:
		lines.append("[color=#99aacc][b]Seed Details:[/b] Run Seed=%d | Gen v%d[/color]" % [
			int(summary_data.get("run_seed", 0)),
			int(summary_data.get("generation_version", 1)),
		])
	lines.append("")
	lines.append("[b]EXPLORATION:[/b] Rooms Visited: %d / %d | Optional Rooms Entered: %s" % [
		rooms.size(), maxi(rooms.size(), total_rooms), ", ".join(opt_rooms) if not opt_rooms.is_empty() else "None"
	])
	lines.append("[b]COMBAT:[/b] Enemies Defeated: %d (%s) | Rooted Custodian: %s" % [
		int(summary_data.get("enemies_defeated", 0)),
		", ".join(kill_strs) if not kill_strs.is_empty() else "None",
		"Defeated" if bool(summary_data.get("boss_defeated", false)) else "Active"
	])
	lines.append("[b]COMBAT & RECOVERY:[/b] Weapon Arts: %d | Stamina Rests: %d | Medkits: %d | Level %d (XP %d)" % [
		int(telem.get("arts_used", 0)),
		int(telem.get("recover_actions", 0)),
		int(telem.get("medkits_used", 0)),
		CampaignState.player_level,
		CampaignState.player_xp,
	])
	var cargo_rec: Array = summary_data.get("cargo_recovered", [])
	var cargo_lost: Array = summary_data.get("cargo_lost", [])
	lines.append("[b]SECURED SAMPLES (Persisted):[/b] %s | Discoveries: %s" % [
		", ".join(sample_strs) if not sample_strs.is_empty() else "None this run",
		", ".join(discoveries) if not discoveries.is_empty() else "None",
	])
	if not cargo_rec.is_empty():
		lines.append("[color=#5cd68f][b]RECOVERED CARGO (Transferred to HQ Bay):[/b] %s[/color]" % ", ".join(cargo_rec))
	if not cargo_lost.is_empty():
		lines.append("[color=#e6574c][b]LOST CARGO (Unsecured on Death):[/b] %s[/color]" % ", ".join(cargo_lost))
	if extracted:
		lines.append("[color=#5cd68f][b]ECONOMY:[/b] Run Credits Banked: +%d | Field Order Payout: +%d Cr[/color]" % [
			int(summary_data.get("credits_banked", 0)), fo_pay
		])
	else:
		lines.append("[color=#e6574c][b]ECONOMY:[/b] Unbanked Run Credits Lost: %d (Secured Samples Retained Safe at HQ)[/color]" % int(summary_data.get("credits_lost", 0)))
	if not highlights.is_empty():
		lines.append("[b]HIGHLIGHTS:[/b] " + " • ".join(highlights))

	var wadv: Dictionary = summary_data.get("world_advance_summary", {})
	if not wadv.is_empty() and String(wadv.get("text", "")) != "":
		lines.append("")
		lines.append("[color=#74d8e8][b]PERSISTENT ECOSYSTEM PROGRESSION[/b][/color]")
		lines.append(String(wadv.get("text", "")))

	body.text = "\n".join(lines)
	vbox.add_child(body)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	var seed_btn := Button.new()
	seed_btn.text = "Hide Seed Details" if _show_seed_details else "Show Seed Details"
	seed_btn.pressed.connect(func() -> void:
		_show_seed_details = not _show_seed_details
		_build_ui()
	)
	btn_row.add_child(seed_btn)

	var ret_btn := Button.new()
	ret_btn.text = "Return to Combat Setup" if FeatureFlags.is_combat_first_mode() else "Return to Headquarters"
	ret_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ret_btn.pressed.connect(func() -> void:
		if FeatureFlags.is_combat_first_mode():
			SceneRouter.go_to_combat_setup()
		else:
			SceneRouter.go_to_headquarters()
	)
	btn_row.add_child(ret_btn)
