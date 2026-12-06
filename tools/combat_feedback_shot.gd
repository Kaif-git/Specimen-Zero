extends Node

## Visual audit for v1.3 combat feedback: incoming/outgoing hit panels,
## target banner with wounds/weak points, and the inspect guidance block.

const OUT_DIR := "C:/Users/Warp/AppData/Local/Temp/opencode/combat_shots"

var _dc: DungeonController
var _enemy: Actor
var _step := 0
var _wait := 10


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	SaveManager.save_path = "user://combat_feedback_shot_save.json"
	SaveManager.delete_save()
	CampaignState.reset_to_new_campaign()
	CampaignState.update_setting("reduced_animation", true)
	CampaignState.equip_primary_weapon("arming_sword")


func _shot(fname: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s" % [OUT_DIR, fname]
	img.save_png(path)
	print("SAVED_SHOT: ", path, " (", img.get_width(), "x", img.get_height(), ")")


func _process(_delta: float) -> void:
	if _wait > 0:
		_wait -= 1
		return
	match _step:
		0:
			var packed: PackedScene = load("res://scenes/dungeon/Dungeon.tscn")
			_dc = packed.instantiate() as DungeonController
			add_child(_dc)
			_step = 1
			_wait = 8
		1:
			var adj := _dc.player.grid_pos + Vector2i(2, 0)
			if not _dc.grid.is_walkable(adj):
				_dc.grid.set_walkable(adj, true, "decon")
			_enemy = _dc._spawn_enemy(&"spore_crawler", adj)
			_enemy.anatomy_state.discovery_tier = "observed"
			_dc.refresh_visibility()
			_dc.player_controller.enter_weapon_art(&"sword_quick_cut")
			var st := _dc.player_controller.get_input_state()
			if st != null:
				st.selected_target_cell = _enemy.grid_pos
				st.selected_target_region = "mycelium_core"
			_dc._on_targeting_mode_changed(PlayerController.Mode.TARGET_WEAPON_ART, {
				"cell": _enemy.grid_pos, "actor": _enemy, "range": 3,
				"label": "Quick Cut", "valid": true,
			})

			var prof := AttackProfile.new()
			prof.source_id = "player"
			prof.source_name = "Operative"
			prof.action_id = &"sword_thrust"
			prof.action_name = "Arming Sword Thrust"
			prof.delivery_kind = &"melee"
			prof.damage_type = &"pierce"
			prof.base_damage = 14
			prof.penetration = 3
			prof.target_zone_id = "mycelium_core"
			_dc.combat_resolver.apply_attack_profile(_enemy, prof, _dc.player.grid_pos, 0.9)

			var ep := AttackProfile.new()
			ep.source_id = String(_enemy.entity_id)
			ep.source_name = "Spore Crawler"
			ep.action_id = &"crawler_snap"
			ep.action_name = "Crawler Snap"
			ep.delivery_kind = &"melee"
			ep.damage_type = &"cut"
			ep.base_damage = 9
			ep.target_zone_id = "right_arm"
			_dc.combat_resolver.apply_attack_profile(_dc.player, ep, _enemy.grid_pos, 0.8)
			_step = 2
			_wait = 6
		2:
			_shot("01_hit_feedback_and_banner.png")
			_dc.hud.hide_targeting_info()
			_dc.hud.show_inspect_actor(_enemy)
			_step = 3
			_wait = 6
		3:
			_shot("02_inspect_wounds_guidance.png")
			SaveManager.delete_save()
			print("COMBAT FEEDBACK SHOT COMPLETE")
			get_tree().quit(0)
