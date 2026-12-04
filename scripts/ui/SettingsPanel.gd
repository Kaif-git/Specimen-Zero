class_name SettingsPanel
extends Control

var return_target: String = "menu"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIThemeHelper.build_theme()
	CampaignState.settings_changed.connect(func() -> void: theme = UIThemeHelper.build_theme())
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.035, 0.04, 0.055, 1.0)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480, 0)
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 16))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "SETTINGS & ACCESSIBILITY"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	vbox.add_child(hdr)

	vbox.add_child(_make_toggle("Film Grain", "film_grain"))
	vbox.add_child(_make_toggle("Scanlines", "scanlines"))
	vbox.add_child(_make_toggle("Chromatic Aberration", "chromatic_aberration"))
	vbox.add_child(_make_toggle("Reduced Screen Shake", "reduced_shake"))
	vbox.add_child(_make_toggle("Reduced Animation (Instant Grid Steps)", "reduced_animation"))

	var ts_row := HBoxContainer.new()
	vbox.add_child(ts_row)
	var ts_lbl := Label.new()
	ts_lbl.text = "Text Scale:"
	ts_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ts_row.add_child(ts_lbl)
	for scale_val in [0.9, 1.0, 1.15]:
		var b := Button.new()
		b.text = "%.2fx" % scale_val
		var cap: float = scale_val
		b.pressed.connect(func() -> void: CampaignState.update_setting("text_scale", cap))
		ts_row.add_child(b)

	vbox.add_child(HSeparator.new())

	var reset_btn := Button.new()
	reset_btn.text = "Developer: Reset Campaign Save"
	reset_btn.pressed.connect(func() -> void:
		SaveManager.delete_save()
		SceneRouter.show_toast("Campaign save reset.")
	)
	vbox.add_child(reset_btn)

	var back_btn := Button.new()
	back_btn.text = "Back"
	back_btn.pressed.connect(func() -> void:
		if return_target == "hq":
			SceneRouter.go_to_headquarters()
		else:
			SceneRouter.go_to_main_menu()
	)
	vbox.add_child(back_btn)


func _make_toggle(label_text: String, key: String) -> CheckButton:
	var cb := CheckButton.new()
	cb.text = label_text
	cb.button_pressed = bool(CampaignState.settings.get(key, false))
	cb.toggled.connect(func(pressed: bool) -> void:
		CampaignState.update_setting(key, pressed)
	)
	return cb
