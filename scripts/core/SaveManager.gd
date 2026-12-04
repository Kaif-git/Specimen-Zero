extends Node

const DEFAULT_SAVE_PATH := "user://specimen_zero_save.json"

var save_path: String = DEFAULT_SAVE_PATH
var _save_disabled_for_tests: bool = false


func _ready() -> void:
	if has_save():
		load_campaign()


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_campaign() -> bool:
	if _save_disabled_for_tests:
		return true
	var payload := CampaignState.to_save_dict()
	var json_str := JSON.stringify(payload, "\t")
	var tmp_path := save_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: failed to open temp save file %s" % tmp_path)
		return false
	f.store_string(json_str)
	f.flush()
	f.close()

	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(abs_dst)
	var err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		# Fallback direct write
		var f2 := FileAccess.open(save_path, FileAccess.WRITE)
		if f2 == null:
			return false
		f2.store_string(json_str)
		f2.close()
	return true


func load_campaign() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed
	var ver := int(d.get("save_version", 0))
	if ver < 2 or ver > CampaignState.SAVE_VERSION:
		return false
	if ver < CampaignState.SAVE_VERSION:
		# Save explicit backup before migrating older schemas forward
		var backup_path := "%s.v%d_backup.json" % [save_path, ver]
		var bf := FileAccess.open(backup_path, FileAccess.WRITE)
		if bf != null:
			bf.store_string(JSON.stringify(d, "\t"))
			bf.close()
	CampaignState.from_save_dict(d)
	if ver < CampaignState.SAVE_VERSION:
		save_campaign()
	return true


func delete_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	CampaignState.reset_to_new_campaign()
