class_name FeatureFlags
extends RefCounted

static var _override_config: PrototypeFeatureConfig = null


static func get_config() -> PrototypeFeatureConfig:
	if _override_config != null:
		return _override_config
	ContentRegistry.ensure_loaded()
	var cfg := ContentRegistry.config_curves.get(&"prototype_features", null) as PrototypeFeatureConfig
	if cfg == null:
		cfg = PrototypeFeatureConfig.new()
	return cfg


static func set_override_for_test(cfg: PrototypeFeatureConfig) -> void:
	_override_config = cfg


static func is_combat_first_mode() -> bool:
	return get_config().combat_first_mode


static func show_research_ui() -> bool:
	return get_config().show_research_ui


static func show_hq_progression_ui() -> bool:
	return get_config().show_hq_progression_ui


static func show_specimen_management_ui() -> bool:
	return get_config().show_specimen_management_ui


static func show_old_firearm_content() -> bool:
	return get_config().show_old_firearm_content


static func show_old_magic_content() -> bool:
	return get_config().show_old_magic_content


static func show_debug_combat_panel() -> bool:
	return get_config().show_debug_combat_panel and OS.is_debug_build()


static func unlock_all_weapons_for_test() -> bool:
	return get_config().unlock_all_weapons_for_test


static func unlock_all_weapon_arts_for_test() -> bool:
	return get_config().unlock_all_weapon_arts_for_test


static func show_anatomy_debug_detail() -> bool:
	return get_config().show_anatomy_debug_detail
