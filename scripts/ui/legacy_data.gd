## KAN-115: the game was renamed from "Monster's Gambit" to "Cavaldo". Godot keeps user:// in a folder
## named after the project, so the rename would orphan the player's save, settings, record and
## Bestiary. On start-up, copy each file from the old folder unless the new folder already has it.
class_name LegacyData
extends RefCounted

const OLD_NAME := "Monster's Gambit"
const FILES := ["settings.cfg", "run_save.json", "profile.json", "history.json"]

## Copies the player's files from the old data folder; returns how many were copied.
static func migrate(old_dir := "", new_dir := "") -> int:
	if new_dir == "":
		new_dir = OS.get_user_data_dir()
	if old_dir == "":
		old_dir = new_dir.get_base_dir().path_join(OLD_NAME)
	if old_dir == new_dir or not DirAccess.dir_exists_absolute(old_dir):
		return 0
	DirAccess.make_dir_recursive_absolute(new_dir)
	var copied := 0
	for f: String in FILES:
		var src := old_dir.path_join(f)
		var dst := new_dir.path_join(f)
		if FileAccess.file_exists(src) and not FileAccess.file_exists(dst):
			if DirAccess.copy_absolute(src, dst) == OK:
				copied += 1
	return copied
