extends "res://tests/z_close_save.gd"

## What pack.py needs to find in an exported web build, and no more.
const SHELL := """<!DOCTYPE html>
<html><head><meta name="viewport" content="width=device-width, user-scalable=no, initial-scale=1.0">
<title>old</title><style>#status { background-color: #242424; }</style></head>
<body><div id="status"><img id="status-splash" src="index.png"><div id="status-notice"></div></div>
<canvas id="canvas"></canvas><script src="index.js"></script></body></html>"""


func exercise() -> void:
	var name_on_device: String = ProjectSettings.get_setting("application/config/name")
	check(name_on_device == "Pawhop", "installed title")
	var packaging := FileAccess.get_file_as_string("res://pack.py")
	check(packaging.contains("TITLE = '%s'" % name_on_device) or packaging.contains('TITLE = "%s"' % name_on_device), "web manifest, tab and loading title use the installed name")

	# The files the script really writes, made from a stand-in for the export.
	var folder := "user://z_web_title_%d" % OS.get_process_id()
	var export := folder + "/export"
	var packed := folder + "/packed"
	DirAccess.make_dir_recursive_absolute(export)
	var files := {"index.html": SHELL, "index.js": "getAudioBuffer(){return this._duplicateAudioBuffer()}",
			"index.wasm": "w", "index.pck": "p", "index.audio.worklet.js": "a",
			"index.audio.position.worklet.js": "b"}
	for file: String in files:
		FileAccess.open(export + "/" + file, FileAccess.WRITE).store_string(files[file])
	var output: Array = []
	var code := OS.execute("python", [ProjectSettings.globalize_path("res://pack.py"),
			ProjectSettings.globalize_path(packed), ProjectSettings.globalize_path(export)], output, true)
	check(code == 0, "pack.py runs %d %s" % [code, output])
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(packed + "/manifest.webmanifest"))
	check(manifest is Dictionary and manifest.get("name") == name_on_device
			and manifest.get("short_name") == name_on_device, "manifest name and short name")
	var page := FileAccess.get_file_as_string(packed + "/index.html")
	check(page.contains("<title>%s</title>" % name_on_device), "title of the tab")
	var splash := RegEx.create_from_string('<p id="status-splash"[^>]*>%s</p>' % name_on_device)
	check(splash.search(page) != null, "name on the loading page")

	for part: String in [export, packed]:
		for file in DirAccess.get_files_at(part):
			DirAccess.remove_absolute(part + "/" + file)
		DirAccess.remove_absolute(part)
	DirAccess.remove_absolute(folder)
