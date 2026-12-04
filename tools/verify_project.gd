extends SceneTree

var _stage := 0
var _frames := 0
var _main_inst: Node = null

func _init() -> void:
	# 1. Verify TileSet metadata
	var ts: TileSet = load("res://resources/catacombs_tileset.tres")
	assert(ts != null, "TileSet failed to load")
	assert(ts.tile_size == Vector2i(16, 16), "Expected 16x16 tile size")
	assert(ts.get_physics_layers_count() >= 1, "Expected Physics Layer 0")
	assert(ts.get_occlusion_layers_count() >= 1, "Expected Occlusion Layer 0")
	assert(ts.get_custom_data_layers_count() >= 3, "Expected 3 Custom Data Layers")
	var src0 := ts.get_source(0) as TileSetAtlasSource
	var src1 := ts.get_source(1) as TileSetAtlasSource
	assert(src0 != null and src1 != null, "Expected both atlas sources")
	var arch_td := src0.get_tile_data(Vector2i(20, 1), 0)
	assert(not bool(arch_td.get_custom_data("blocks_movement")), "Arch lintel must be passable")
	var wall_td := src0.get_tile_data(Vector2i(15, 4), 0)
	assert(bool(wall_td.get_custom_data("blocks_movement")) and bool(wall_td.get_custom_data("blocks_sight")), "Wall must block movement & sight")
	var coffin_td := src1.get_tile_data(Vector2i(5, 4), 0)
	assert(bool(coffin_td.get_custom_data("blocks_movement")) and not bool(coffin_td.get_custom_data("blocks_sight")), "Coffin blocks movement, not sight")
	print("TileSet verification PASSED.")

	# 2. Load pure test scene first
	var test_packed: PackedScene = load("res://scenes/test_catacombs_scene.tscn")
	var test_inst := test_packed.instantiate()
	test_inst.name = "TestScene"
	root.add_child(test_inst)


func _process(_delta: float) -> bool:
	_frames += 1
	if _stage == 0 and _frames >= 3:
		root.get_texture().get_image().save_png("C:/Users/Warp/.gemini/antigravity-cli/brain/cce35b13-347d-494b-a207-3fc7c65e6ed1/scratch/godot_test_render.png")
		print("Saved godot_test_render.png")
		root.get_node("TestScene").queue_free()
		var main_packed: PackedScene = load("res://scenes/main.tscn")
		_main_inst = main_packed.instantiate()
		root.add_child(_main_inst)
		_stage = 1
		_frames = 0
	elif _stage == 1 and _frames >= 4:
		# Simulate wait turn (Space) & check state
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_SPACE
		ev.keycode = KEY_SPACE
		ev.pressed = true
		_main_inst._unhandled_input(ev)
		root.get_texture().get_image().save_png("C:/Users/Warp/.gemini/antigravity-cli/brain/cce35b13-347d-494b-a207-3fc7c65e6ed1/scratch/godot_main_procedural.png")
		print("Saved godot_main_procedural.png (turns=%d)" % _main_inst._turns)
		if _main_inst._turns != 1:
			push_error("Turn counter should advance")
			quit(1)
			return true
		# Toggle to Reference Test Map mode
		var tab := InputEventKey.new()
		tab.keycode = KEY_TAB
		tab.pressed = true
		_main_inst._unhandled_input(tab)
		_stage = 2
		_frames = 0
	elif _stage == 2 and _frames >= 3:
		root.get_texture().get_image().save_png("C:/Users/Warp/.gemini/antigravity-cli/brain/cce35b13-347d-494b-a207-3fc7c65e6ed1/scratch/godot_main_testmode.png")
		print("Saved godot_main_testmode.png (use_test_map=%s)" % _main_inst._use_test_map)
		quit(0)
		return true
	return false
