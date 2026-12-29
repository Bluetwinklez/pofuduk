extends RefCounted
## Hands a photo to the phone's share sheet. Share.image(path) is all a caller needs.
## Only on iOS 16 or newer and only where the SharePlugin is built in (trial builds, ios/add_share.py).
## While the sheet is open a second tap does nothing; release() frees it when no answer comes.

## Tests put functions here that stand in for the device and the plugin.

static var platform := Callable(OS, "get_name")
static var version := Callable(OS, "get_version")
static var singleton := Callable()
static var _busy := false


static func available() -> bool:
	if platform.call() != "iOS":
		return false
	var major := str(version.call()).get_slice(".", 0)
	return major.is_valid_int() and major.to_int() >= 16 and _plugin() != null


static func _plugin() -> Object:
	if singleton.is_valid():
		return singleton.call()
	return Engine.get_singleton("SharePlugin") if Engine.has_singleton("SharePlugin") else null


static func image(path: String) -> void:
	if _busy or not available():
		return
	if not FileAccess.file_exists(path):
		_failed("")
		return
	var plugin := _plugin()
	if not plugin.is_connected("share_completed", _finish):
		plugin.connect("share_completed", _finish)
		plugin.connect("share_canceled", _finish)
		plugin.connect("share_failed", _failed)
	_busy = true
	plugin.call("share", {
		"title": "Pawhop",
		"subject": "",
		"content": "",
		"file_path": ProjectSettings.globalize_path(path),
		"mime_type": "image/*",
	})


## The photo page closes: whether or not the plugin ever answers, the next tap works again.
static func release() -> void:
	_busy = false


static func _finish(_activity := "") -> void:
	_busy = false


static func _failed(_message: String) -> void:
	_busy = false
	Game.toast.emit("Fotoğraf paylaşılamadı")
