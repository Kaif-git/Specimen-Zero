extends Node

var main_root: Node = null


func register_main(node: Node) -> void:
	main_root = node


func go_to_main_menu() -> void:
	if main_root != null and main_root.has_method("show_main_menu"):
		main_root.show_main_menu()


func go_to_combat_setup() -> void:
	if main_root != null and main_root.has_method("show_combat_setup"):
		main_root.show_combat_setup()


func go_to_headquarters() -> void:
	if FeatureFlags.is_combat_first_mode() and not FeatureFlags.show_hq_progression_ui():
		go_to_combat_setup()
		return
	if main_root != null and main_root.has_method("show_headquarters"):
		main_root.show_headquarters()


func go_to_dungeon() -> void:
	if main_root != null and main_root.has_method("show_dungeon"):
		main_root.show_dungeon()


func show_expedition_summary(summary: Dictionary) -> void:
	if main_root != null and main_root.has_method("show_expedition_summary"):
		main_root.show_expedition_summary(summary)


func show_settings(return_target: String = "menu") -> void:
	if main_root != null and main_root.has_method("show_settings"):
		main_root.show_settings(return_target)


func show_toast(text: String) -> void:
	if main_root != null and main_root.has_method("show_toast"):
		main_root.show_toast(text)
