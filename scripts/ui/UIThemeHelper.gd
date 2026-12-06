class_name UIThemeHelper
extends RefCounted

const COL_BG_DARK := Color(0.055, 0.062, 0.082, 0.94)
const COL_BG_MID := Color(0.09, 0.10, 0.13, 0.96)
const COL_BG_BTN := Color(0.13, 0.145, 0.185, 1.0)
const COL_BG_BTN_HOVER := Color(0.19, 0.215, 0.27, 1.0)
const COL_BG_BTN_PRESS := Color(0.10, 0.11, 0.14, 1.0)
const COL_BORDER := Color(0.36, 0.32, 0.27, 0.95)
const COL_BORDER_ACCENT := Color(0.24, 0.72, 0.78, 0.95)
const COL_TEXT := Color(0.91, 0.88, 0.81, 1.0)
const COL_TEXT_DIM := Color(0.62, 0.65, 0.70, 1.0)
const COL_ACCENT_CYAN := Color(0.32, 0.86, 0.92, 1.0)
const COL_ACCENT_AMBER := Color(0.92, 0.74, 0.32, 1.0)
const COL_ACCENT_RED := Color(0.90, 0.34, 0.30, 1.0)
const COL_ACCENT_GREEN := Color(0.36, 0.84, 0.56, 1.0)


static func make_panel_style(bg: Color = COL_BG_DARK, border: Color = COL_BORDER, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = border
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	sb.content_margin_left = pad
	sb.content_margin_top = pad
	sb.content_margin_right = pad
	sb.content_margin_bottom = pad
	return sb


static func build_theme() -> Theme:
	var t := Theme.new()
	var scale := float(CampaignState.settings.get("text_scale", 1.0))
	t.default_font_size = roundi(12.0 * scale)

	t.set_stylebox("panel", "PanelContainer", make_panel_style())

	var btn_norm := make_panel_style(COL_BG_BTN, COL_BORDER, 6)
	var btn_hover := make_panel_style(COL_BG_BTN_HOVER, COL_BORDER_ACCENT, 6)
	var btn_press := make_panel_style(COL_BG_BTN_PRESS, COL_BORDER_ACCENT, 6)
	var btn_dis := make_panel_style(Color(0.08, 0.085, 0.10, 0.75), Color(0.22, 0.22, 0.24, 0.6), 6)

	t.set_stylebox("normal", "Button", btn_norm)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_press)
	t.set_stylebox("disabled", "Button", btn_dis)
	t.set_stylebox("focus", "Button", btn_hover)
	t.set_color("font_color", "Button", COL_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.47, 0.50))

	t.set_color("font_color", "Label", COL_TEXT)
	t.set_color("default_color", "RichTextLabel", COL_TEXT)
	return t


static func build_controls_help_modal(parent: Control, on_close: Callable, on_replay_tutorial: Callable = Callable()) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -315
	panel.offset_right = 315
	panel.offset_top = -220
	panel.offset_bottom = 220
	panel.visible = false
	panel.add_theme_stylebox_override("panel", make_panel_style(Color(0.05, 0.06, 0.08, 0.98), COL_BORDER_ACCENT, 12))
	parent.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "CONTROLS & FIELD MANUAL"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", COL_ACCENT_AMBER)
	hdr.add_child(title)
	if on_replay_tutorial.is_valid():
		var rep_btn := Button.new()
		rep_btn.text = "Replay Starter Guide"
		rep_btn.focus_mode = Control.FOCUS_NONE
		rep_btn.pressed.connect(on_replay_tutorial)
		hdr.add_child(rep_btn)
	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(on_close)
	hdr.add_child(close_btn)

	var body := RichTextLabel.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", 11)
	body.bbcode_enabled = true
	var lines: Array[String] = []
	if FeatureFlags.is_combat_first_mode():
		lines.append("[b]KEYBOARD SHORTCUTS & COMBAT CONTROLS[/b]")
		for sc in ShortcutRegistry.get_shortcut_entries():
			lines.append("  [color=#5ce8ff][%s][/color] — %s" % [String(sc["key"]), String(sc["label"])])
		lines.append("")
		lines.append("[b]MOVEMENT & COMBAT FLOW:[/b]")
		lines.append("• [b]Run [R]:[/b] Safe traversal up to 3 clear cardinal cells; stops before hostiles, doors, and walls (never auto-attacks).")
		lines.append("• [b]Dash [Shift+Dir / X]:[/b] 2-cell burst movement (18 Stamina, ~145 Ticks). Previews traversed cells before executing.")
		lines.append("• [b]Weapon Arts [1-9]:[/b] Click a card or press its number key, then Left-Click any highlighted cell/actor ([Esc] or Right-Click cancels).")
		lines.append("• [b]Inspection [I / Click]:[/b] Left-Click enemies/objects to inspect; click 'Body Diagram' or press [B] for visual anatomy & stat breakdowns.")
	else:
		lines.append("[b]Movement & Time:[/b] WASD / Arrows move 1 orthogonal tile (cancels targeting/inspect). [Space] / [.]: Wait 1t.")
		lines.append("[b]Inspection & Anatomy:[/b] Left-Click enemy/remains/tile to inspect progressively. Press [B] for Body Inspector.")
		lines.append("[b]Weapon Arts & Stamina:[/b] Bump adjacent enemy for Quick Strike, or press [1-6] for Weapon Arts. [F] Catch Breath, [R] Run, [Shift+Dir] Dash.")
		lines.append("[b]Shields, Regions & Tools:[/b] Directional Shield/Guard arts deflect attacks from a chosen side. [H] Med | [K] Clot | [T] Patch | [G] Smoke | [J] Supp.")
	body.text = "\n".join(lines)
	vbox.add_child(body)
	return panel
