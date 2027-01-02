extends SceneTree

## Packs the unlockable tunes as QOA. They stay out of the game package and are loaded when first needed, so the
## start does not get slower. Usage: godot --headless --path . -s tools/pack_music.gd -- <folder with the wavs of make_music.mjs extra>

func _init() -> void:
	var from: String = OS.get_cmdline_user_args()[0]
	for id: String in Career.TUNES:
		if not FileAccess.file_exists("%s/%s.wav" % [from, id]): # only what has been rendered anew
			continue
		var s := AudioStreamWAV.load_from_file("%s/%s.wav" % [from, id], { "compress/mode": 2 })
		for dir: String in ["res://assets/music/extra", "res://export/web/music"]:
			DirAccess.make_dir_recursive_absolute(dir)
			var f := FileAccess.open("%s/%s.qoa" % [dir, id], FileAccess.WRITE)
			f.store_buffer(s.data)
			f.close()
		var back := Jukebox.parse(s.data)
		print("%s %d KB %.1f s %s" % [id, s.data.size() / 1024, back.get_length(), "stereo" if s.stereo else "mono"])
	quit()
