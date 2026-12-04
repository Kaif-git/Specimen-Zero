class_name MainController
extends Node

const DUNGEON_SCENE := preload("res://scenes/dungeon/Dungeon.tscn")

@onready var world_root: Node2D = $WorldRoot
@onready var post_rect: ColorRect = $PostProcessLayer/AtmosphereRect
@onready var screen_layer: Control = $UIRoot/ScreenLayer
@onready var toast_layer: Control = $UIRoot/ToastLayer


func _ready() -> void:
	SceneRouter.register_main(self)
	ShortcutRegistry.ensure_input_map()
	CampaignState.settings_changed.connect(_sync_post_process)
	_sync_post_process()
	show_main_menu()


func _sync_post_process() -> void:
	if not is_instance_valid(post_rect):
		return
	var mat := post_rect.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("enable_grain", bool(CampaignState.settings.get("film_grain", true)))
	mat.set_shader_parameter("enable_chroma", bool(CampaignState.settings.get("chromatic_aberration", true)))
	mat.set_shader_parameter("enable_scanlines", bool(CampaignState.settings.get("scanlines", false)))


func _clear_active() -> void:
	for c in world_root.get_children():
		c.queue_free()
	for c in screen_layer.get_children():
		c.queue_free()


func show_main_menu() -> void:
	_clear_active()
	post_rect.visible = false
	var menu := MainMenu.new()
	screen_layer.add_child(menu)


func show_combat_setup() -> void:
	_clear_active()
	post_rect.visible = false
	var cs := CombatSetupScreen.new()
	screen_layer.add_child(cs)


func show_headquarters() -> void:
	if FeatureFlags.is_combat_first_mode() and not FeatureFlags.show_hq_progression_ui():
		show_combat_setup()
		return
	_clear_active()
	post_rect.visible = false
	var hq_world := HeadquartersWorld.new()
	world_root.add_child(hq_world)
	var hq := Headquarters.new()
	hq.world_mode = true
	screen_layer.add_child(hq)
	hq_world.station_interacted.connect(func(st_idx: int, sub_idx: int, _data: Dictionary) -> void:
		hq.open_station_overlay(st_idx, sub_idx)
	)
	hq.panel_visibility_changed.connect(func(is_open: bool) -> void:
		hq_world.input_blocked = is_open
		hq_world.set_world_hud_visible(not is_open)
	)


func show_dungeon() -> void:
	_clear_active()
	post_rect.visible = true
	var d := DUNGEON_SCENE.instantiate()
	world_root.add_child(d)


func show_expedition_summary(summary: Dictionary) -> void:
	_clear_active()
	post_rect.visible = false
	var es := ExpeditionSummary.new()
	es.summary_data = summary
	screen_layer.add_child(es)


func show_settings(return_target: String = "menu") -> void:
	_clear_active()
	post_rect.visible = false
	var sp := SettingsPanel.new()
	sp.return_target = return_target
	screen_layer.add_child(sp)


func show_toast(text: String) -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.offset_left = -220
	p.offset_right = 220
	p.offset_top = 108
	p.offset_bottom = 144
	p.add_theme_stylebox_override("panel", UIThemeHelper.make_panel_style(UIThemeHelper.COL_BG_MID, UIThemeHelper.COL_ACCENT_CYAN, 8))
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", UIThemeHelper.COL_ACCENT_CYAN)
	p.add_child(lbl)
	toast_layer.add_child(p)
	var tw := create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)
