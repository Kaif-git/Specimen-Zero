class_name MainMenu
extends Control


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

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 18)
	center.add_child(outer_vbox)

	# Atmospheric pixel-art sprite showcase strip
	var deco_center := HBoxContainer.new()
	deco_center.alignment = BoxContainer.ALIGNMENT_CENTER
	deco_center.add_theme_constant_override("separation", 24)
	outer_vbox.add_child(deco_center)

	for spr_id in ["player", "spore_crawler", "security_drone", "grafted_sentinel", "rooted_custodian"]:
		var tr := TextureRect.new()
		tr.texture = PixelSprites.get_sprite(spr_id)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(36, 36)
		deco_center.add_child(tr)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(420, 0)
	card.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_BORDER, 20))
	outer_vbox.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "SPECIMEN ZERO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_AMBER)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "A Turn-Based Science-Fantasy Dungeon Roguelite\nv0.9 — Combat-First Playable Slice" if FeatureFlags.is_combat_first_mode() else "A Turn-Based Science-Fantasy Dungeon Roguelite\nv0.8 — Weapon Arts, Physical Combat & Anatomy"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", UIThemeHelper.COL_TEXT_DIM)
	vbox.add_child(sub)

	vbox.add_child(HSeparator.new())

	var new_btn := Button.new()
	new_btn.text = "New Combat Test" if FeatureFlags.is_combat_first_mode() else "New Expedition"
	new_btn.pressed.connect(func() -> void:
		CampaignState.reset_to_new_campaign()
		SaveManager.save_campaign()
		if FeatureFlags.is_combat_first_mode():
			SceneRouter.go_to_combat_setup()
		else:
			SceneRouter.go_to_headquarters()
	)
	vbox.add_child(new_btn)

	var cont_btn := Button.new()
	cont_btn.text = "Continue"
	cont_btn.disabled = not SaveManager.has_save()
	cont_btn.pressed.connect(func() -> void:
		if SaveManager.load_campaign():
			if FeatureFlags.is_combat_first_mode():
				SceneRouter.go_to_combat_setup()
			else:
				SceneRouter.go_to_headquarters()
	)
	vbox.add_child(cont_btn)

	var set_btn := Button.new()
	set_btn.text = "Settings"
	set_btn.pressed.connect(func() -> void:
		SceneRouter.show_settings("menu")
	)
	vbox.add_child(set_btn)

	var quit_btn := Button.new()
	quit_btn.text = "Quit"
	quit_btn.pressed.connect(func() -> void:
		get_tree().quit()
	)
	vbox.add_child(quit_btn)
