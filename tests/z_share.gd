extends Node

const Share := preload("res://scripts/share.gd")
const Store := preload("res://scripts/photo_store.gd")

class Fake extends RefCounted:
	signal share_completed(activity: String)
	signal share_failed(message: String)
	signal share_canceled()
	var calls: Array[Dictionary] = []

	func share(data: Dictionary) -> void:
		calls.append(data)


var _fails := 0
var _toasts: Array[String] = []


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	var folder := Store.folder
	Store.folder = "user://share_test_%d/" % Time.get_ticks_usec()
	var number := Store.keep(Image.create_empty(320, 180, false, Image.FORMAT_RGB8))
	Game.skip_title = true
	Game.in_hub = false
	Game.save.level = "meadow"
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	for i in 150:
		await get_tree().physics_frame
	var hud: Node = main.get_node("Hud")
	var page: RefCounted = hud.photo_page
	var fake := Fake.new()
	Share.platform = func() -> String: return "iOS"
	Share.version = func() -> String: return "16.1"
	Share.singleton = func() -> Object: return null
	hud.open_photos("photo", number)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(page.shown == number and number > 0 and not page.share_button.visible, "no singleton")
	var row: HBoxContainer = page._row
	var original := row.get_combined_minimum_size()
	_check(original.x == 460 and page.back_button.size.x == 224 and page.delete_button.size.x == 224,
			"two original buttons and 12 pixels between them")
	Share.singleton = func() -> Object: return fake
	Share.version = func() -> String: return "15.7"
	page.show_picture_buttons()
	_check(not page.share_button.visible, "iOS 15")
	Share.version = func() -> String: return "16.0"
	page.show_picture_buttons()
	_check(page.share_button.is_visible_in_tree(), "iOS 16")
	Game.toast.connect(_toast)
	var button: Button = page.share_button
	button.pressed.emit()
	button.pressed.emit()
	_check(fake.calls == [{
		"title": "Pawhop", "subject": "", "content": "", "mime_type": "image/*",
		"file_path": ProjectSettings.globalize_path(Store.path_of(number)),
	}], "one call with the saved picture")
	fake.share_completed.emit("done")
	button.pressed.emit()
	fake.share_canceled.emit()
	button.pressed.emit()
	fake.share_failed.emit("error")
	_check(_toasts == ["Fotoğraf paylaşılamadı"], "failure toast")
	button.pressed.emit()
	_check(fake.calls.size() == 4, "all outcomes allow another tap")
	# No answer from the sheet: the button stays blocked until the page is closed.
	button.pressed.emit()
	_check(fake.calls.size() == 4, "blocked while no answer came")
	hud.close_overlay()
	hud.close_overlay()
	await get_tree().process_frame
	_check(not page.screen.visible, "page closed with the sheet open")
	hud.open_photos("photo", number)
	await get_tree().process_frame
	button.pressed.emit()
	_check(fake.calls.size() == 5, "closing the page frees the button")
	fake.share_canceled.emit()
	Share.platform = func() -> String: return "Android"
	page.show_picture_buttons()
	await get_tree().process_frame
	_check(not button.visible and row.get_combined_minimum_size() == original, "original layout restored")
	Game.toast.disconnect(_toast)
	Share.platform = Callable(OS, "get_name")
	Share.version = Callable(OS, "get_version")
	Share.singleton = Callable()
	main.queue_free()
	Store.forget(number)
	DirAccess.remove_absolute(Store.folder)
	Store.folder = folder
	Game.skip_title = false
	Game.save = saved
	Game._save()
	print("RESULT z_share: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _toast(message: String) -> void:
	_toasts.append(message)
