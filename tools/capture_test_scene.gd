extends SceneTree

var _frames := 0

func _init() -> void:
	var packed: PackedScene = load("res://scenes/test_catacombs_scene.tscn")
	var inst := packed.instantiate()
	root.add_child(inst)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 4:
		var img := root.get_texture().get_image()
		img.save_png("C:/Users/Warp/.gemini/antigravity-cli/brain/cce35b13-347d-494b-a207-3fc7c65e6ed1/scratch/godot_test_render.png")
		print("Captured Godot viewport: ", img.get_size())
		quit(0)
		return true
	return false
