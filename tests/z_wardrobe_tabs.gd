extends "res://tests/z_close_save.gd"
## Four wear slots (head, face, neck, back) are the design; the extras have a button of their own.

func exercise() -> void:
	var hud := preload("res://scripts/hud.gd").new()
	add_child(hud)
	hud._open_overlay("shop")
	await get_tree().process_frame
	var view: Control = hud.wardrobe
	check(Game.WEAR_SLOTS == ["head", "face", "neck", "back"], "the four slots %s" % [Game.WEAR_SLOTS])
	var visible_tabs := _selectable(view.tabs)
	check(view.tabs.size() == 4 and visible_tabs == 4, "exactly four selectable wardrobe tabs, observed %d" % visible_tabs)
	check(view.extras_button.is_visible_in_tree() and not view.extras.visible, "extras are a button away")
	view.extras_button.pressed.emit()
	await get_tree().process_frame
	check(view.extras.is_visible_in_tree(), "extras open")
	view.extras_button.pressed.emit()
	await get_tree().process_frame
	check(not view.extras.visible and _selectable(view.tabs) == 4, "back from the extras to the four tabs")
	hud.free()


func _selectable(tabs: Array) -> int:
	var count := 0
	for tab: Button in tabs:
		if tab.is_visible_in_tree() and not tab.disabled:
			count += 1
	return count
