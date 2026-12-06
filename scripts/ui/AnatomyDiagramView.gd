class_name AnatomyDiagramView
extends HBoxContainer

signal target_zone_selected(zone_id: String)

const InjuryProse := preload("res://scripts/systems/InjuryProseService.gd")

enum ViewMode {
	BODY,
	ORGANS,
	PROTECTION,
	CONDITIONS,
}

const STATE_VISUALS := {
	"normal": {"color": Color(0.22, 0.72, 0.52, 1.0), "bg": Color(0.08, 0.15, 0.13, 0.95), "icon": "✓", "label": "NORMAL"},
	"strained": {"color": Color(0.92, 0.72, 0.24, 1.0), "bg": Color(0.18, 0.14, 0.07, 0.95), "icon": "!", "label": "STRAINED"},
	"impaired": {"color": Color(0.92, 0.48, 0.18, 1.0), "bg": Color(0.20, 0.11, 0.06, 0.95), "icon": "▲", "label": "IMPAIRED"},
	"severely_impaired": {"color": Color(0.90, 0.32, 0.20, 1.0), "bg": Color(0.22, 0.08, 0.06, 0.95), "icon": "▲▲", "label": "MAJOR"},
	"critical": {"color": Color(0.96, 0.24, 0.24, 1.0), "bg": Color(0.24, 0.06, 0.07, 0.95), "icon": "!!", "label": "CRITICAL"},
	"disabled": {"color": Color(0.84, 0.27, 0.27, 1.0), "bg": Color(0.20, 0.07, 0.08, 0.95), "icon": "✕", "label": "DISABLED"},
	"destroyed": {"color": Color(0.75, 0.20, 0.24, 1.0), "bg": Color(0.18, 0.05, 0.06, 0.95), "icon": "✖", "label": "DESTROYED"},
	"protected": {"color": Color(0.30, 0.66, 0.88, 1.0), "bg": Color(0.08, 0.14, 0.20, 0.95), "icon": "⛨", "label": "PROTECTED"},
	"unknown": {"color": Color(0.42, 0.46, 0.52, 1.0), "bg": Color(0.10, 0.11, 0.13, 0.92), "icon": "?", "label": "UNKNOWN"},
	"unusual": {"color": Color(0.68, 0.42, 0.92, 1.0), "bg": Color(0.15, 0.09, 0.20, 0.95), "icon": "✦", "label": "UNUSUAL"},
	"vulnerable": {"color": Color(0.96, 0.44, 0.56, 1.0), "bg": Color(0.18, 0.08, 0.12, 0.95), "icon": "◎", "label": "VULNERABLE"},
}

var _actor: Actor = null
var _anatomy_def: AnatomyDefinition = null
var _anatomy_state: AnatomyState = null
var _is_player: bool = true
var _debug_reveal: bool = false
var _snapshot_data: Dictionary = {}
var _view_mode: ViewMode = ViewMode.BODY
var _selected_kind: String = "region" # "region" | "organ"
var _selected_id: String = ""
var _detail_action_btn: Button

var _mode_btns: Dictionary = {}
var _canvas: _DiagramCanvas
var _header_lbl: Label
var _formation_lbl: Label
var _footprint_box: Control
var _traits_panel: PanelContainer
var _traits_lbl: RichTextLabel
var _detail_title: Label
var _detail_badge: Label
var _detail_bar: ProgressBar
var _detail_body: RichTextLabel


func _init() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_ui()


func set_target_actor(actor: Actor, debug_reveal: bool = false) -> void:
	_actor = actor
	_debug_reveal = debug_reveal
	_snapshot_data.clear()
	if actor != null:
		_is_player = actor.is_player
		_anatomy_state = actor.anatomy_state
		var def_id := actor.anatomy_state.definition_id if actor.anatomy_state != null else (actor.data.anatomy_id if actor.data != null else &"anatomy_humanoid")
		_anatomy_def = ContentRegistry.get_anatomy(def_id)
	else:
		_is_player = true
		_anatomy_def = ContentRegistry.get_anatomy(&"anatomy_humanoid")
		_anatomy_state = _get_player_fallback_state(_anatomy_def)
	_ensure_valid_selection()
	refresh()


func set_snapshot_data(snap: Dictionary, debug_reveal: bool = false) -> void:
	_actor = null
	_is_player = false
	_debug_reveal = debug_reveal
	_snapshot_data = snap.duplicate(true)
	var def_id := StringName(String(snap.get("anatomy_id", "anatomy_spore_crawler")))
	_anatomy_def = ContentRegistry.get_anatomy(def_id)
	_anatomy_state = AnatomyState.from_dict(snap.get("anatomy_dict", {}), _anatomy_def)
	_ensure_valid_selection()
	refresh()


func set_player_preview_state(anat_state: AnatomyState) -> void:
	_actor = null
	_is_player = true
	_anatomy_def = ContentRegistry.get_anatomy(&"anatomy_humanoid")
	_anatomy_state = anat_state if anat_state != null else _get_player_fallback_state(_anatomy_def)
	_ensure_valid_selection()
	refresh()


func _get_player_fallback_state(def: AnatomyDefinition) -> AnatomyState:
	if not CampaignState.player_anatomy_dict.is_empty():
		return AnatomyState.from_dict(CampaignState.player_anatomy_dict, def)
	return AnatomyState.create_from_definition(def)


func _ensure_valid_selection() -> void:
	if _anatomy_state == null:
		_selected_id = ""
		return
	if _selected_kind == "region" and _anatomy_state.region_states.has(_selected_id):
		return
	if _selected_kind == "organ" and _anatomy_state.organ_states.has(_selected_id):
		return
	var keys := _anatomy_state.region_states.keys()
	if not keys.is_empty():
		_selected_kind = "region"
		_selected_id = String(keys[0])


func _build_ui() -> void:
	# Left Column: Mode Switch + Visual Diagram Canvas
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.25
	left_col.add_theme_constant_override("separation", 4)
	add_child(left_col)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	left_col.add_child(top_bar)

	_header_lbl = Label.new()
	_header_lbl.text = "ANATOMY DIAGRAM"
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	top_bar.add_child(_header_lbl)

	var modes := [
		[ViewMode.BODY, "Body"],
		[ViewMode.ORGANS, "Organs"],
		[ViewMode.PROTECTION, "Protection"],
		[ViewMode.CONDITIONS, "Conditions"],
	]
	for m in modes:
		var b := Button.new()
		b.text = String(m[1])
		b.focus_mode = Control.FOCUS_NONE
		var m_val: ViewMode = m[0]
		b.pressed.connect(func() -> void:
			_view_mode = m_val
			refresh()
		)
		top_bar.add_child(b)
		_mode_btns[m_val] = b

	var diagram_panel := PanelContainer.new()
	diagram_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diagram_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diagram_panel.custom_minimum_size = Vector2(300, 210)
	diagram_panel.clip_contents = true
	diagram_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.04, 0.05, 0.07, 0.96), UIThemeHelper.COL_BORDER, 4))
	left_col.add_child(diagram_panel)

	_canvas = _DiagramCanvas.new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.node_clicked.connect(_on_node_clicked)
	diagram_panel.add_child(_canvas)

	# Legend strip (color + icon accessibility)
	var legend := Label.new()
	legend.add_theme_font_size_override("font_size", 9)
	legend.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
	legend.text = "✓ Normal   ! Strained   ▲ Impaired   ✕ Disabled   ⛨ Protected   ◎ Vulnerable   ✦ Unusual   ? Unknown"
	left_col.add_child(legend)

	# Right Column: Footprint/Formation + Detail Panel + Traits (viewport-clamped)
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 0.85
	right_col.custom_minimum_size = Vector2(225, 0)
	right_col.add_theme_constant_override("separation", 4)
	add_child(right_col)

	# Formation + Grid Footprint Card
	var form_panel := PanelContainer.new()
	form_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 6))
	right_col.add_child(form_panel)
	var form_hbox := HBoxContainer.new()
	form_hbox.add_theme_constant_override("separation", 8)
	form_panel.add_child(form_hbox)

	_footprint_box = Control.new()
	_footprint_box.custom_minimum_size = Vector2(46, 46)
	form_hbox.add_child(_footprint_box)

	_formation_lbl = Label.new()
	_formation_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_formation_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_formation_lbl.add_theme_font_size_override("font_size", 10)
	form_hbox.add_child(_formation_lbl)

	# Selected Region / Organ Detail Panel
	var det_panel := PanelContainer.new()
	det_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER_ACCENT, 8))
	right_col.add_child(det_panel)

	var det_vbox := VBoxContainer.new()
	det_vbox.add_theme_constant_override("separation", 5)
	det_panel.add_child(det_vbox)

	var det_hdr := HBoxContainer.new()
	det_vbox.add_child(det_hdr)
	_detail_title = Label.new()
	_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_title.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	det_hdr.add_child(_detail_title)

	_detail_badge = Label.new()
	_detail_badge.add_theme_font_size_override("font_size", 10)
	det_hdr.add_child(_detail_badge)

	_detail_bar = ProgressBar.new()
	_detail_bar.custom_minimum_size = Vector2(0, 8)
	_detail_bar.show_percentage = false
	det_vbox.add_child(_detail_bar)

	_detail_body = RichTextLabel.new()
	_detail_body.bbcode_enabled = true
	_detail_body.fit_content = false
	_detail_body.scroll_active = true
	_detail_body.clip_contents = true
	_detail_body.custom_minimum_size = Vector2(210, 100)
	_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_body.add_theme_font_size_override("normal_font_size", 10)
	det_vbox.add_child(_detail_body)

	_detail_action_btn = Button.new()
	_detail_action_btn.text = "Set as Target Zone"
	_detail_action_btn.visible = false
	_detail_action_btn.focus_mode = Control.FOCUS_NONE
	_detail_action_btn.pressed.connect(func() -> void:
		if _selected_kind == "region" and _selected_id != "":
			target_zone_selected.emit(_selected_id)
	)
	det_vbox.add_child(_detail_action_btn)

	# Individual Variation / Mutation Panel (hidden if none!)
	_traits_panel = PanelContainer.new()
	_traits_panel.visible = false
	_traits_panel.custom_minimum_size = Vector2(0, 26)
	_traits_panel.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(Color(0.11, 0.08, 0.16, 0.95), Color(0.68, 0.42, 0.92, 0.9), 6))
	right_col.add_child(_traits_panel)
	_traits_lbl = RichTextLabel.new()
	_traits_lbl.bbcode_enabled = true
	_traits_lbl.fit_content = false
	_traits_lbl.scroll_active = true
	_traits_lbl.custom_minimum_size = Vector2(0, 40)
	_traits_lbl.add_theme_font_size_override("normal_font_size", 9)
	_traits_panel.add_child(_traits_lbl)


func refresh() -> void:
	var has_passive_prot := _is_player and not ProtectionResolver.get_player_protection_items().is_empty()
	if _mode_btns.has(ViewMode.PROTECTION):
		(_mode_btns[ViewMode.PROTECTION] as Button).text = ("Defence & Coverage" if has_passive_prot else "Defence") if _is_player else "Armour"
	for mv in _mode_btns.keys():
		var b: Button = _mode_btns[mv]
		if mv == _view_mode:
			b.add_theme_stylebox_override("normal", UIThemeHelper.make_panel_style(Color(0.14, 0.28, 0.34, 1.0), UIThemeHelper.COL_ACCENT_CYAN, 5))
		else:
			b.remove_theme_stylebox_override("normal")

	var tier := _get_discovery_tier()
	var sp_name := _actor.data.display_name if (_actor != null and _actor.data != null) else (String(_snapshot_data.get("display_name", "")) if not _snapshot_data.is_empty() else (_anatomy_def.display_name if _anatomy_def != null else "Operative"))
	var debug_tag := " [DEBUG REVEAL]" if _debug_reveal and not _is_player else ""
	_header_lbl.text = "%s — %s%s%s" % [
		sp_name.to_upper(),
		_anatomy_def.display_name if _anatomy_def != null else "Anatomy",
		"" if _is_player else (" [%s]" % tier.capitalize()),
		debug_tag,
	]

	_refresh_formation_and_footprint()
	_refresh_traits_panel(tier)
	_rebuild_diagram_nodes(tier)
	_refresh_detail_panel(tier)


func _get_discovery_tier() -> String:
	if _is_player or _debug_reveal:
		return "characterized"
	if _anatomy_state != null:
		return _anatomy_state.discovery_tier
	return "uninspected"


func _refresh_formation_and_footprint() -> void:
	var cells: Array[Vector2i] = _anatomy_def.footprint_cells if _anatomy_def != null and not _anatomy_def.footprint_cells.is_empty() else [Vector2i(0, 0)]
	var f_label := _anatomy_def.formation_label if (_anatomy_def != null and _anatomy_def.formation_label != "") else "Standard Form"
	var f_sum := _anatomy_def.formation_summary if (_anatomy_def != null and _anatomy_def.formation_summary != "") else "Single-cell body formation."
	_formation_lbl.text = "Formation: %s\nFootprint: %d cell(s) — %s" % [f_label, cells.size(), f_sum]

	for c in _footprint_box.get_children():
		c.queue_free()
	var cell_px := 13
	for gy in range(3):
		for gx in range(3):
			var rel := Vector2i(gx - 1, gy - 1)
			var occupied := cells.has(rel)
			var sq := ColorRect.new()
			sq.size = Vector2(cell_px - 1, cell_px - 1)
			sq.position = Vector2(gx * cell_px + 3, gy * cell_px + 3)
			sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sq.color = UIThemeHelper.COL_ACCENT_CYAN if occupied else Color(0.14, 0.16, 0.20, 0.85)
			_footprint_box.add_child(sq)


func _refresh_traits_panel(tier: String) -> void:
	if _anatomy_state == null:
		_traits_panel.visible = false
		return
	var lines: Array[String] = []
	if _is_player:
		if CampaignState.has_mutation("conductive_graft"):
			lines.append("[color=#b788f5]✦ Conductive Graft (Observed):[/color] Melee hits apply Charged.")
		for m in CampaignState.get_active_modules():
			lines.append("[color=#62d8e8]⛨ %s:[/color] %s" % [m.display_name, m.description])
	else:
		var traits := _anatomy_state.applied_traits
		var eco_muts: Array = MutationResolver.describe_actor_mutations(_actor) if _actor != null else []
		if not eco_muts.is_empty():
			for em in eco_muts:
				var obs_txt := " ".join(em.get("observed", []))
				lines.append("[color=#b788f5]✦ %s (%s):[/color] %s" % [String(em.get("display_name", "")), String(em.get("discovery_state", "Observed")), obs_txt])
		elif not traits.is_empty():
			if tier == "uninspected":
				lines.append("[color=#a0a6b2]? Unusual structural deviation (Inspect closer to identify)[/color]")
			elif tier == "observed":
				for tid in traits:
					var tr := ContentRegistry.get_variation_trait(StringName(tid))
					if tr != null:
						lines.append("[color=#e8bc52]✦ Suspected: %s[/color] — %s" % [tr.display_name, tr.clue_text])
			else:
				for tid in traits:
					var tr := ContentRegistry.get_variation_trait(StringName(tid))
					if tr != null:
						lines.append("[color=#b788f5]✦ Observed: %s[/color] — %s" % [tr.display_name, tr.clue_text])

	_traits_panel.visible = not lines.is_empty()
	if _traits_panel.visible:
		_traits_lbl.text = "[b]INDIVIDUAL TRAITS & MUTATIONS[/b]\n" + "\n".join(lines)


func _rebuild_diagram_nodes(tier: String) -> void:
	if _anatomy_state == null or _anatomy_def == null:
		return

	var cov := ProtectionResolver.get_covered_regions_summary() if _is_player else {}
	var nodes_data: Array[Dictionary] = []
	var connectors: Array[Dictionary] = []
	var region_centers: Dictionary = {}

	var base_size := _anatomy_def.diagram_size if _anatomy_def.diagram_size != Vector2.ZERO else Vector2(460, 380)
	var diagram_bounds := base_size
	var placed_rects: Array[Rect2] = []
	var max_reg_right := 0.0

	# Build region nodes (clamped & de-overlapped cleanly)
	for reg_id in _anatomy_state.region_states.keys():
		var rs: Dictionary = _anatomy_state.region_states[reg_id]
		var rpos: Vector2 = rs.get("diagram_pos", Vector2(-1, -1))
		var rsize: Vector2 = rs.get("diagram_size", Vector2(100, 32))
		if rpos.x < 0 or rpos.y < 0:
			continue
		var resolved_pos := _resolve_non_overlapping_pos(rpos, rsize, placed_rects, diagram_bounds, Vector2(rpos.x, rpos.y))
		placed_rects.append(Rect2(resolved_pos, rsize).grow(3.0))
		max_reg_right = maxf(max_reg_right, resolved_pos.x + rsize.x)
		diagram_bounds.x = maxf(diagram_bounds.x, resolved_pos.x + rsize.x + 8.0)
		diagram_bounds.y = maxf(diagram_bounds.y, resolved_pos.y + rsize.y + 8.0)
		var vis_tier := String(rs.get("visibility_tier", "visible"))
		var is_known := _is_player or _debug_reveal or (tier != "uninspected" and (vis_tier != "analysis_only" or tier in ["characterized", "studied"]))
		var cond_state := _resolve_region_visual_state(reg_id, rs, cov, is_known)
		var vis_info: Dictionary = STATE_VISUALS.get(cond_state, STATE_VISUALS["normal"])
		var label_txt := String(rs.get("display_name", reg_id)) if is_known else "Unknown (?)"
		var integ := int(rs.get("integrity", 1))
		var max_i := int(rs.get("max_integrity", 1))

		nodes_data.append({
			"kind": "region",
			"id": reg_id,
			"parent_id": String(rs.get("parent_region_id", "")),
			"pos": resolved_pos,
			"size": rsize,
			"label": label_txt,
			"state": cond_state,
			"icon": String(vis_info["icon"]),
			"color": vis_info["color"],
			"bg": vis_info["bg"],
			"ratio": float(integ) / float(maxi(1, max_i)),
			"known": is_known,
			"selected": (_selected_kind == "region" and _selected_id == reg_id),
			"compact": bool(rs.get("rolls_up_to_parent", false)),
		})
		region_centers[reg_id] = resolved_pos + rsize * 0.5

	# Parent-child region connectors
	for nd in nodes_data:
		var pid := String(nd.get("parent_id", ""))
		if pid != "" and region_centers.has(pid):
			connectors.append({
				"from": region_centers[pid],
				"to": (nd["pos"] as Vector2) + (nd["size"] as Vector2) * 0.5,
				"color": Color(0.32, 0.42, 0.50, 0.65),
			})

	# Build organ nodes (strict zero-overlap; spills into clean right organ column if interior is full)
	var show_organs := (_view_mode == ViewMode.ORGANS) or (not _is_player)
	if show_organs:
		var idx := 0
		for oid in _anatomy_state.organ_states.keys():
			var org: Dictionary = _anatomy_state.organ_states[oid]
			var host_id := String(org.get("region_id", ""))
			var host_c: Vector2 = region_centers.get(host_id, Vector2(diagram_bounds.x * 0.5, 24.0 + idx * 36.0))
			var osize := Vector2(118, 26)
			var raw_opos: Vector2 = org.get("diagram_pos", Vector2(-1, -1))
			if raw_opos.x < 0 or raw_opos.y < 0:
				raw_opos = host_c + Vector2(96.0 if host_c.x < diagram_bounds.x * 0.5 else -214.0, -13.0)
			var opos := _resolve_non_overlapping_pos(raw_opos, osize, placed_rects, diagram_bounds, host_c)
			if _intersects_any(Rect2(opos, osize), placed_rects):
				# Guaranteed overlap-free right margin organ shelf
				diagram_bounds.x = maxf(diagram_bounds.x, max_reg_right + 144.0)
				diagram_bounds.y = maxf(diagram_bounds.y, float((idx + 1) * 34 + 16))
				var shelf_y := 12.0
				while _intersects_any(Rect2(Vector2(max_reg_right + 14.0, shelf_y), osize), placed_rects):
					shelf_y += 32.0
				opos = Vector2(max_reg_right + 14.0, shelf_y)
				diagram_bounds.y = maxf(diagram_bounds.y, opos.y + osize.y + 8.0)
			placed_rects.append(Rect2(opos, osize).grow(3.0))
			var organ_stage := _get_organ_discovery_stage(tier)
			var ostate_key := String(org.get("state", "normal"))
			if organ_stage == "unknown":
				ostate_key = "unknown"
			elif organ_stage == "suspected" and ostate_key == "normal":
				ostate_key = "unusual"
			var ovis: Dictionary = STATE_VISUALS.get(ostate_key, STATE_VISUALS["normal"])
			var olabel := "Unknown Structure"
			if organ_stage == "suspected":
				olabel = "Suspected Organ"
			elif organ_stage in ["observed", "characterized"]:
				olabel = String(org.get("display_name", oid))

			nodes_data.append({
				"kind": "organ",
				"id": oid,
				"parent_id": host_id,
				"pos": opos,
				"size": osize,
				"label": olabel,
				"state": ostate_key,
				"icon": String(ovis["icon"]),
				"color": ovis["color"],
				"bg": ovis["bg"],
				"ratio": float(int(org.get("integrity", 1))) / float(maxi(1, int(org.get("max_integrity", 1)))),
				"known": organ_stage != "unknown",
				"selected": (_selected_kind == "organ" and _selected_id == oid),
				"compact": true,
				"is_organ": true,
			})
			if region_centers.has(host_id):
				connectors.append({
					"from": region_centers[host_id],
					"to": opos + osize * 0.5,
					"color": Color(0.28, 0.78, 0.86, 0.65),
				})
			idx += 1

	_canvas.set_diagram(diagram_bounds, nodes_data, connectors)


static func _resolve_non_overlapping_pos(desired: Vector2, sz: Vector2, occupied: Array[Rect2], bounds: Vector2, anchor_center: Vector2) -> Vector2:
	var max_x := maxf(6.0, bounds.x - sz.x - 6.0)
	var max_y := maxf(6.0, bounds.y - sz.y - 6.0)
	var first := Vector2(clampf(desired.x, 6.0, max_x), clampf(desired.y, 6.0, max_y))
	if not _intersects_any(Rect2(first, sz), occupied):
		return first

	var offsets := [
		Vector2(0, 34), Vector2(0, -34), Vector2(126, 0), Vector2(-126, 0),
		Vector2(126, 34), Vector2(-126, 34), Vector2(126, -34), Vector2(-126, -34),
		Vector2(0, 68), Vector2(0, -68), Vector2(140, 68), Vector2(-140, 68),
	]
	for off in offsets:
		var cand := Vector2(clampf(first.x + off.x, 6.0, max_x), clampf(first.y + off.y, 6.0, max_y))
		if not _intersects_any(Rect2(cand, sz), occupied):
			return cand

	var best_p := first
	var best_d := 999999.0
	var y := 8.0
	while y <= max_y:
		var x := 8.0
		while x <= max_x:
			var cp := Vector2(x, y)
			if not _intersects_any(Rect2(cp, sz), occupied):
				var d := (cp + sz * 0.5).distance_squared_to(anchor_center)
				if d < best_d:
					best_d = d
					best_p = cp
			x += 26.0
		y += 28.0
	return best_p


static func _intersects_any(r: Rect2, occupied: Array[Rect2]) -> bool:
	for o in occupied:
		if r.intersects(o):
			return true
	return false


func _get_organ_discovery_stage(tier: String) -> String:
	if _is_player:
		return "characterized"
	match tier:
		"uninspected":
			return "unknown"
		"observed":
			return "suspected"
		"characterized", "studied":
			return "characterized"
	return "unknown"


func _resolve_region_visual_state(reg_id: String, rs: Dictionary, cov: Dictionary, is_known: bool) -> String:
	if not is_known:
		return "unknown"
	var causal_nodes: Array = _snapshot_data.get("causal_defeat_nodes", []) if not _snapshot_data.is_empty() else (_anatomy_state.causal_defeat_nodes if _anatomy_state != null else [])
	if causal_nodes.has(reg_id):
		return "disabled"
	var base_st := String(rs.get("state", "normal"))
	# A limb's segments belong to the limb. If the leg is critical, its thigh,
	# knee and foot are not "normal" — they are part of the same wrecked limb.
	var inherited := _anatomy_state.get_inherited_region_state(reg_id)
	if int(AnatomyState.state_rank(String(inherited.get("state", "normal")))) > int(AnatomyState.state_rank(base_st)):
		base_st = String(inherited.get("state", base_st))
	if _view_mode == ViewMode.PROTECTION:
		if _is_player:
			var prot_list: Array = cov.get(reg_id, [])
			var parent_id := String(rs.get("parent_region_id", ""))
			if prot_list.is_empty() and parent_id != "":
				prot_list = cov.get(parent_id, [])
			return "protected" if not prot_list.is_empty() else "normal"
		else:
			var tot_arm := int(rs.get("cut_armor", 0)) + int(rs.get("pierce_armor", 0)) + int(rs.get("blunt_armor", 0))
			return "protected" if tot_arm > 0 else ("vulnerable" if bool(rs.get("is_vulnerable", false)) else "normal")
	if _view_mode == ViewMode.CONDITIONS:
		if base_st != "normal":
			return base_st
		if bool(rs.get("is_vulnerable", false)):
			return "vulnerable"
		return "normal"

	# Body / default mode: prioritize impairment > protected/vulnerable > normal
	if base_st in ["disabled", "severely_impaired", "impaired", "strained"]:
		return base_st
	if bool(rs.get("is_vulnerable", false)):
		return "vulnerable"
	if _is_player:
		var prot_list2: Array = cov.get(reg_id, [])
		var parent_id2 := String(rs.get("parent_region_id", ""))
		if prot_list2.is_empty() and parent_id2 != "":
			prot_list2 = cov.get(parent_id2, [])
		if not prot_list2.is_empty():
			return "protected"
	elif int(rs.get("cut_armor", 0)) + int(rs.get("pierce_armor", 0)) + int(rs.get("blunt_armor", 0)) >= 3:
		return "protected"
	return "normal"


func _on_node_clicked(kind: String, id: String) -> void:
	_selected_kind = kind
	_selected_id = id
	refresh()


func _refresh_detail_panel(tier: String) -> void:
	if _anatomy_state == null or _selected_id == "":
		_detail_title.text = "Select a region or organ"
		_detail_badge.text = ""
		_detail_body.text = "Click any box on the anatomy diagram to inspect its condition, protection, linked organs, and gameplay effect."
		return

	if _selected_kind == "organ" and _anatomy_state.organ_states.has(_selected_id):
		var org: Dictionary = _anatomy_state.organ_states[_selected_id]
		var stage := _get_organ_discovery_stage(tier)
		var host_id := String(org.get("region_id", ""))
		var host_rs := _anatomy_state.get_region(host_id)
		var host_name := String(host_rs.get("display_name", host_id))
		if stage == "unknown":
			_detail_title.text = "Unknown Structure"
			_detail_badge.text = "[? UNKNOWN]"
			_detail_badge.add_theme_color_override("font_color", STATE_VISUALS["unknown"]["color"])
			_detail_bar.max_value = 100
			_detail_bar.value = 0
			_detail_body.text = "Region: %s\nStatus: Undiscovered internal structure.\nInspect the creature to observe or characterize this organ." % (host_name if tier != "uninspected" else "Unknown")
			return
		var st_str := String(org.get("state", "normal"))
		var vis: Dictionary = STATE_VISUALS.get(st_str, STATE_VISUALS["normal"])
		_detail_title.text = String(org.get("display_name", _selected_id)) if stage != "suspected" else "Suspected Organ"
		_detail_badge.text = "%s [%s]" % [vis["icon"], st_str.to_upper()]
		_detail_badge.add_theme_color_override("font_color", vis["color"])
		var max_i := int(org.get("max_integrity", 30))
		var cur_i := int(org.get("integrity", max_i))
		_detail_bar.max_value = max_i
		_detail_bar.value = cur_i

		var lines: Array[String] = []
		var is_vital_o := bool(org.get("vital", false)) or (_anatomy_def != null and _anatomy_def.vital_node_ids.has(StringName(_selected_id)))
		if is_vital_o:
			lines.append("[color=#e85252][b]★ VITAL CORE — Destroying kills / shuts down target[/b][/color]")
		lines.append("[b]Durability:[/b] %d / %d  (Inside: %s)" % [cur_i, max_i, host_name])
		if stage == "suspected":
			lines.append("[b]Signal:[/b] %s" % String(org.get("clue_text", "Inspect closer to identify.")))
		else:
			var eff := String(org.get("effect_id", "inert"))
			var powers := _map_organ_effect_to_stat(eff, String(org.get("functional_role", "")))
			lines.append("[b]Controls:[/b] [color=#62d8e8]%s[/color]" % powers)
			lines.append("[b]If Broken:[/b] %s" % BodyConditionResolver.describe_condition(eff))
			var ktraits: Array = org.get("known_traits", [])
			if not ktraits.is_empty():
				lines.append("[b]Trait:[/b] %s" % ", ".join(ktraits))
		_detail_body.text = "\n".join(lines)
		return

	# Region detail
	var rs: Dictionary = _anatomy_state.region_states.get(_selected_id, {})
	if rs.is_empty():
		if is_instance_valid(_detail_action_btn): _detail_action_btn.visible = false
		return
	var vis_tier := String(rs.get("visibility_tier", "visible"))
	var is_known := _is_player or _debug_reveal or (tier != "uninspected" and (vis_tier != "analysis_only" or tier in ["characterized", "studied"]))
	if not is_known:
		if is_instance_valid(_detail_action_btn): _detail_action_btn.visible = false
		_detail_title.text = "Unknown Region"
		_detail_badge.text = "[? UNKNOWN]"
		_detail_badge.add_theme_color_override("font_color", STATE_VISUALS["unknown"]["color"])
		_detail_bar.max_value = 100
		_detail_bar.value = 0
		_detail_body.text = "This anatomical region has not been observed yet.\nInspect the target closer to reveal structure, condition, and protection."
		return

	var inh := _anatomy_state.get_inherited_region_state(_selected_id)
	var own_key := String(rs.get("state", "normal"))
	var st_key := own_key
	if int(AnatomyState.state_rank(String(inh.get("state", "normal")))) > int(AnatomyState.state_rank(own_key)):
		st_key = String(inh.get("state", own_key))
	var st_vis: Dictionary = STATE_VISUALS.get(st_key, STATE_VISUALS["normal"])
	_detail_title.text = String(rs.get("display_name", _selected_id))
	_detail_badge.text = "%s [%s]" % [st_vis["icon"], st_key.to_upper()]
	_detail_badge.add_theme_color_override("font_color", st_vis["color"])

	var shown_rs := rs
	if st_key != own_key and String(inh.get("source_id", "")) != "":
		shown_rs = _anatomy_state.get_region(String(inh.get("source_id", "")))
	var integ := int(shown_rs.get("integrity", 30))
	var max_integ := int(shown_rs.get("max_integrity", 30))
	_detail_bar.max_value = max_integ
	_detail_bar.value = integ

	var dlines: Array[String] = []
	var unit_lbl := String(rs.get("durability_label", ""))
	if unit_lbl == "":
		unit_lbl = _anatomy_def.integrity_unit_label if (_anatomy_def != null and _anatomy_def.integrity_unit_label != "") else "Durability"
	var causal_nodes_d: Array = _snapshot_data.get("causal_defeat_nodes", []) if not _snapshot_data.is_empty() else (_anatomy_state.causal_defeat_nodes if _anatomy_state != null else [])
	var is_causal := causal_nodes_d.has(_selected_id)
	var is_vital_r := (_anatomy_def != null and _anatomy_def.vital_node_ids.has(StringName(_selected_id)))
	if is_causal:
		dlines.append("[color=#e85252][b]✕ DEFEAT CAUSE:[/b] Failure destroyed this unit.[/color]")
	elif is_vital_r:
		dlines.append("[color=#e85252][b]★ VITAL PART:[/b] Destroying this kills / shuts down target[/color]")

	if tier != "uninspected" or _is_player or _debug_reveal:
		for tid in _anatomy_state.applied_traits:
			var tr := ContentRegistry.get_variation_trait(StringName(tid))
			if tr != null and String(tr.target_region_id) == _selected_id:
				dlines.append("[color=#b788f5][b]✦ MUTATION:[/b] %s — %s[/color]" % [tr.display_name, tr.clue_text])

	var pct := roundi(float(integ) / float(maxi(1, max_integ)) * 100.0)
	if st_key != own_key and String(inh.get("source_id", "")) != "":
		dlines.append("[b]Inherited from %s:[/b] %d / %d (%d%%)" % [String(inh.get("source_name", "parent limb")), integ, max_integ, pct])
		dlines.append("[color=#8f97a3]This segment is part of %s; it reads with that limb, not on its own.[/color]" % String(inh.get("source_name", "the parent limb")))
	else:
		dlines.append("[b]%s:[/b] %d / %d (%d%%)" % [unit_lbl, integ, max_integ, pct])
	var controls_str := _format_juicy_controls(rs.get("capability_weights", {}), rs.get("linked_capabilities", []))
	dlines.append("[b]Function / Role:[/b] [color=#62d8e8]%s[/color]" % controls_str)
	# Functional System Dependencies relying on this structure
	var dep_systems: Array[String] = []
	for sys_e in FunctionalSystemResolver.evaluate_systems_for_state(_anatomy_state, _anatomy_def):
		if (sys_e.get("nodes", []) as Array).has(_selected_id):
			dep_systems.append("%s (%d%%)" % [String(sys_e.get("display_name", "")), int(sys_e.get("capacity_pct", 100))])
	if not dep_systems.is_empty():
		dlines.append("[b]Dependencies:[/b] " + " · ".join(dep_systems))
	if st_key != "normal":
		var prose := InjuryProse.describe_region(shown_rs)
		if prose != "":
			dlines.append("[color=#e8bc52]%s[/color]" % prose)

	# Exact live capability consequences (never bare 'Impaired') + trend
	var live_provs: Array[String] = []
	var check_id := String(inh.get("source_id", _selected_id)) if st_key != own_key else _selected_id
	if _actor != null:
		var live_caps := AnatomyCapabilityService.evaluate_actor_capabilities(_actor)
		for p in (live_caps.get("provenance", []) as Array):
			var pd_e := p as Dictionary
			if String(pd_e.get("source_node_id", "")) == check_id:
				live_provs.append(String(pd_e.get("explanation", "")))
	if not live_provs.is_empty():
		for lp in live_provs:
			dlines.append("[b]Consequence:[/b] [color=#e87a30]%s[/color]" % lp)
	elif st_key in ["strained", "impaired", "severely_impaired", "critical", "disabled", "destroyed"]:
		var cond_id := String(rs.get("impairment_condition_id", ""))
		if cond_id == "" and st_key != own_key:
			cond_id = String(shown_rs.get("impairment_condition_id", ""))
		var eff_msg := BodyConditionResolver.describe_condition(cond_id) if cond_id != "" else AnatomyCapabilityService.get_region_role_preview(shown_rs)
		dlines.append("[b]Consequence:[/b] [color=#e87a30]%s[/color]" % eff_msg)
	else:
		dlines.append("[b]Consequence:[/b] [color=#5fd6a0]None (nominal performance)[/color]")

	var is_bleed := false
	var is_stab := false
	for inj_t in _anatomy_state.injuries:
		if String(inj_t.get("region_id", "")) == check_id and not bool(inj_t.get("treated", false)):
			if bool(inj_t.get("bleeding", false)) and not bool(inj_t.get("stabilized", false)):
				is_bleed = true
			elif bool(inj_t.get("stabilized", false)):
				is_stab = true
	var trend_str := "Worsening (Active Bleeding)" if is_bleed else ("Stabilized / Recovering" if is_stab else ("Degraded (Treat at HQ)" if st_key != "normal" and _is_player else ("Damaged" if st_key != "normal" else "Stable")))
	dlines.append("[b]Trend:[/b] %s" % trend_str)

	if _is_player:
		var entries := ProtectionResolver.get_player_armor_for_region(_selected_id, _actor)
		if entries.is_empty():
			dlines.append("[b]Armor:[/b] [color=#8b93a2]Unarmored[/color]")
		else:
			for e in entries:
				var pd: ProtectionData = e["data"]
				dlines.append("[b]Armor:[/b] %s (%d/%d Dur) — Cut %d · Pierce %d · Blunt %d · PenRes %d" % [
					pd.display_name, int(e["durability"]), int(e["max_durability"]),
					pd.get_channel_protection(&"cut"), pd.get_channel_protection(&"pierce"),
					pd.get_channel_protection(&"blunt"), pd.penetration_resistance
				])
	else:
		var ca := int(rs.get("cut_armor", 0))
		var pa := int(rs.get("pierce_armor", 0))
		var ba := int(rs.get("blunt_armor", 0))
		var res_str := "Unarmored (Full Damage)" if (ca + pa + ba == 0) else ("Cut %d · Pierce %d · Blunt %d" % [ca, pa, ba])
		dlines.append("[b]Resistance:[/b] %s" % res_str)

	if _anatomy_state != null:
		for inj in _anatomy_state.injuries:
			if String(inj.get("region_id", "")) == _selected_id and not bool(inj.get("treated", false)):
				var btxt := " [BLEEDING]" if (bool(inj.get("bleeding", false)) and not bool(inj.get("stabilized", false))) else ""
				dlines.append("[color=#e87a30][b]Injury:[/b] %s (%s)%s[/color]" % [String(inj.get("title", "Trauma")), String(inj.get("severity", "minor")).capitalize(), btxt])
		if _actor != null and not _actor.is_dead:
			var t_chk := AnatomicalHitResolver.evaluate_zone_targetability(null, _actor, _selected_id, null)
			var pdiff := int(rs.get("precision_difficulty", 0))
			if bool(t_chk.get("targetable", true)):
				dlines.append("[b]Aim:[/b] [color=#52d88e]Selectable[/color] (%+d%% hit mod)" % pdiff)
			else:
				dlines.append("[b]Aim:[/b] [color=#e86652]Blocked[/color] — %s" % String(t_chk.get("reason", "Protected")))

	if is_instance_valid(_detail_action_btn):
		var show_tbtn := (not _is_player) and (_actor != null and not _actor.is_dead) and (not bool(rs.get("rolls_up_to_parent", false)))
		_detail_action_btn.visible = show_tbtn
		if show_tbtn:
			var tc2 := AnatomicalHitResolver.evaluate_zone_targetability(null, _actor, _selected_id, null)
			_detail_action_btn.disabled = not bool(tc2.get("targetable", false))
			_detail_action_btn.text = "Target %s" % String(rs.get("display_name", _selected_id)) if not _detail_action_btn.disabled else "Protected"

	_detail_body.text = "\n".join(dlines)


static func _format_juicy_controls(weights: Dictionary, linked: Array) -> String:
	var labels: Array[String] = []
	var map := {
		"vision": "Vision & Aim",
		"sensory_cluster": "Vision & Aim",
		"arm_force": "Attack Strength",
		"attack": "Attack Strength",
		"grip": "Weapon Handling & Stamina",
		"weapon_stability": "Weapon Handling",
		"locomotion": "Move Speed",
		"spore_sac": "Spore Special Attacks",
		"posture": "Armour & Balance",
		"protection": "Armour Plating",
		"stabilizer": "Balance & Dodge",
		"neural": "Action Speed / Reflex",
		"breathing": "Stamina Recovery",
		"respiratory": "Stamina Recovery",
		"core": "Vital Power Core",
	}
	for k in weights.keys():
		var lbl := String(map.get(String(k), String(k).capitalize()))
		if not labels.has(lbl):
			labels.append(lbl)
	if labels.is_empty():
		for lk in linked:
			var lbl2 := String(map.get(String(lk), String(lk).capitalize()))
			if not labels.has(lbl2):
				labels.append(lbl2)
	return ", ".join(labels) if not labels.is_empty() else "Structural Frame"


static func _map_organ_effect_to_stat(eff_id: String, fallback_role: String) -> String:
	match eff_id:
		"sensory_impairment", "sensory_impaired":
			return "Vision Radius & Target Accuracy"
		"neural_impairment":
			return "Reflexes & Action Tempo"
		"respiratory_impairment", "respiratory_impaired":
			return "Stamina Recovery & Spore Resilience"
		"circulatory_impairment":
			return "Power / Blood Flow & Healing"
	return fallback_role if fallback_role != "" else "Internal System"


class _DiagramCanvas extends Control:
	signal node_clicked(kind: String, id: String)

	var _base_size: Vector2 = Vector2(460, 380)
	var _nodes: Array[Dictionary] = []
	var _connectors: Array[Dictionary] = []

	func _init() -> void:
		clip_contents = true
		resized.connect(_layout_buttons)

	func set_diagram(base_size: Vector2, nodes: Array[Dictionary], connectors: Array[Dictionary]) -> void:
		_base_size = base_size
		_nodes = nodes
		_connectors = connectors
		_layout_buttons()
		queue_redraw()

	func _scale_factors() -> Dictionary:
		var w := maxf(240.0, size.x)
		var h := maxf(220.0, size.y)
		var s := minf((w - 16.0) / maxf(1.0, _base_size.x), (h - 16.0) / maxf(1.0, _base_size.y))
		var ox := (w - _base_size.x * s) * 0.5
		var oy := (h - _base_size.y * s) * 0.5
		return {"s": s, "ox": ox, "oy": oy}

	func _layout_buttons() -> void:
		for c in get_children():
			c.queue_free()
		var tf := _scale_factors()
		var s: float = tf["s"]
		var ox: float = tf["ox"]
		var oy: float = tf["oy"]

		for nd in _nodes:
			var p: Vector2 = (nd["pos"] as Vector2) * s + Vector2(ox, oy)
			var sz: Vector2 = (nd["size"] as Vector2) * s
			var b := Button.new()
			b.position = p
			b.size = Vector2(maxf(44.0, sz.x), maxf(16.0, sz.y))
			b.focus_mode = Control.FOCUS_NONE
			b.clip_text = true
			var is_compact := bool(nd.get("compact", false))
			b.add_theme_font_size_override("font_size", 8 if is_compact else 10)
			var border_col: Color = Color(0.36, 0.92, 1.0, 1.0) if bool(nd.get("selected", false)) else (nd["color"] as Color)
			var bg_col: Color = nd["bg"] as Color
			var style := UIThemeHelper.make_panel_style(bg_col, border_col, 2)
			if bool(nd.get("selected", false)):
				style.border_width_left = 2
				style.border_width_top = 2
				style.border_width_right = 2
				style.border_width_bottom = 2
			b.add_theme_stylebox_override("normal", style)
			b.add_theme_stylebox_override("hover", UIThemeHelper.make_panel_style(bg_col.lightened(0.08), Color.WHITE, 2))
			b.add_theme_stylebox_override("pressed", style)
			b.text = "%s %s" % [String(nd["icon"]), String(nd["label"])]
			var cap_kind := String(nd["kind"])
			var cap_id := String(nd["id"])
			b.pressed.connect(func() -> void: node_clicked.emit(cap_kind, cap_id))
			add_child(b)

	func _draw() -> void:
		var tf := _scale_factors()
		var s: float = tf["s"]
		var ox: float = tf["ox"]
		var oy: float = tf["oy"]
		for conn in _connectors:
			var p0: Vector2 = (conn["from"] as Vector2) * s + Vector2(ox, oy)
			var p1: Vector2 = (conn["to"] as Vector2) * s + Vector2(ox, oy)
			var mid := Vector2(p0.x, p1.y)
			var col: Color = conn["color"]
			draw_line(p0, mid, col, 1.5)
			draw_line(mid, p1, col, 1.5)
