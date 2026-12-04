extends Node

const OUT_DIR := "C:/Users/Warp/.gemini/antigravity-cli/brain/f1c3192f-416c-4939-9578-c04407eaec49/scratch/screenshots"

var _main: MainController
var _step := -1
var _wait_frames := 2


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	SaveManager.save_path = "user://test_screenshot_audit_save.json"
	SaveManager.delete_save()
	CampaignState.reset_to_new_campaign()
	CampaignState.update_setting("reduced_animation", true)


func _shot(fname: String) -> void:
	var tex := get_viewport().get_texture()
	if tex == null:
		push_warning("Null viewport texture for %s" % fname)
		return
	var img := tex.get_image()
	if img == null:
		push_warning("Null viewport image for %s" % fname)
		return
	var path := "%s/%s" % [OUT_DIR, fname]
	img.save_png(path)
	print("SAVED_SHOT: ", path, " (", img.get_width(), "x", img.get_height(), ")")


func _process(_delta: float) -> void:
	if _wait_frames > 0:
		_wait_frames -= 1
		return

	if _step == -1:
		var main_packed: PackedScene = load("res://scenes/main/Main.tscn")
		_main = main_packed.instantiate() as MainController
		get_tree().root.add_child(_main)
		_step = 0
		_wait_frames = 4
		return

	var wr := _main.get_node("WorldRoot")
	var sl := _main.get_node("UIRoot/ScreenLayer")

	match _step:
		0:
			_shot("01_main_menu.png")
			SceneRouter.go_to_headquarters()
			_step = 1
			_wait_frames = 4
		1:
			_shot("02_hq_world_walkable.png")
			# Seed sample, injury, unspent attribute point & pending recovery item so UI panels are realistic
			CampaignState.secure_item("fungal_tissue", 2)
			CampaignState.award_xp(45, "Field Research")
			var tst_anat := AnatomyState.create_from_definition(ContentRegistry.get_anatomy(&"anatomy_humanoid"))
			tst_anat.active_conditions.append("concussed_head")
			CampaignState.player_anatomy_dict = tst_anat.to_dict()
			CampaignState.hq_pending_recovery.append({
				"cargo_kind": "live_capture",
				"species_id": "spore_crawler",
				"display_name": "Captured Spore Crawler",
				"condition": "intact",
			})
			var hq := sl.get_child(0) as Headquarters
			hq.open_station_overlay(Headquarters.Station.ARMORY, Headquarters.ArmoryTab.STOCK)
			_step = 2
			_wait_frames = 3
		2:
			_shot("03_hq_station_armory.png")
			var hq := sl.get_child(0) as Headquarters
			hq.open_station_overlay(Headquarters.Station.MEDICAL, 0)
			_step = 3
			_wait_frames = 3
		3:
			_shot("04_hq_station_medical.png")
			var hq := sl.get_child(0) as Headquarters
			hq.open_station_overlay(Headquarters.Station.PREPARE_EXPEDITION, 0)
			_step = 4
			_wait_frames = 3
		4:
			_shot("05_hq_station_prepare.png")
			var hq := sl.get_child(0) as Headquarters
			hq.close_station_overlay()
			hq._open_controls_modal()
			_step = 5
			_wait_frames = 3
		5:
			_shot("06_hq_controls_modal.png")
			var hq := sl.get_child(0) as Headquarters
			hq._close_controls_modal()
			SceneRouter.go_to_dungeon()
			_step = 6
			_wait_frames = 5
		6:
			_shot("07_dungeon_entry_onboarding.png")
			var dc := wr.get_child(0) as DungeonController
			# Place a test enemy nearby & inspect it
			var adj := dc.player.grid_pos + Vector2i(1, 0)
			if not dc.grid.is_walkable(adj):
				dc.grid.set_walkable(adj, true, "decon")
			var stalker := dc._spawn_enemy(&"spore_stalker", adj)
			stalker.max_hp = 48
			stalker.current_hp = 48
			dc.refresh_visibility()
			dc.player_controller.enter_weapon_art(&"sword_feint")
			dc._on_inspect_requested(adj)
			_step = 7
			_wait_frames = 3
		7:
			_shot("08_dungeon_inspect_and_art.png")
			var dc := wr.get_child(0) as DungeonController
			dc.hud.toggle_body_inspector(dc.player)
			_step = 8
			_wait_frames = 3
		8:
			_shot("09_dungeon_body_inspector.png")
			var dc := wr.get_child(0) as DungeonController
			dc.hud.toggle_body_inspector(dc.player)
			var adj := dc.player.grid_pos + Vector2i(1, 0)
			var enemy := dc.grid.get_actor_at(adj)
			if enemy != null:
				enemy.current_hp = 5
				dc.turn_manager.request_action({"type": "weapon_art", "art_id": &"sword_quick_cut", "target_pos": adj})
			dc._on_inspect_requested(adj)
			_step = 9
			_wait_frames = 3
		9:
			_shot("10_dungeon_remains_recover.png")
			var dc := wr.get_child(0) as DungeonController
			dc.hud.toggle_map(dc.active_rooms, dc._current_room_id())
			_step = 10
			_wait_frames = 3
		10:
			_shot("11_dungeon_map_modal.png")
			var dc := wr.get_child(0) as DungeonController
			dc.hud.toggle_map(dc.active_rooms, dc._current_room_id())
			dc.hud.toggle_inventory()
			_step = 11
			_wait_frames = 3
		11:
			_shot("12_dungeon_inventory_modal.png")
			var dc := wr.get_child(0) as DungeonController
			dc.hud.toggle_inventory()
			var summary := CampaignState.complete_expedition(true)
			SceneRouter.show_expedition_summary(summary)
			_step = 12
			_wait_frames = 4
		12:
			_shot("13_expedition_summary.png")
			SaveManager.delete_save()
			print("SCREENSHOT AUDIT CAPTURE COMPLETE")
			get_tree().quit(0)
