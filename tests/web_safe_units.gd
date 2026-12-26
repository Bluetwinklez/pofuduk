extends Node
## Safe area in the browser: what native.gd makes of the text its page probe gives.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 3000 res://tests/web_safe_units.tscn

var fails := 0


func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		fails += 1


func insets(page: String, view: Vector2) -> Vector4:
	Native.safe_area_source = func() -> Array: return Native.web_safe_area(page)
	var free: Vector4 = Native.safe_insets(view)
	Native.safe_area_source = Callable()
	return free


func _ready() -> void:
	var view := Vector2(844, 390) * (720.0 / 390.0)
	var unit := 720.0 / 390.0
	check(insets("", view) == Vector4.ZERO, "no probe in the page: nothing changes")
	check(insets("1,2,3", view) == Vector4.ZERO, "text that is cut off: nothing changes")
	check(insets("0,0,0,0,0,0,844,390,844,390", view).is_equal_approx(Vector4.ZERO), "zero insets: nothing changes")
	var notch := insets("47,0,47,21,0,0,844,390,844,390", view)
	check(notch.distance_to(Vector4(47, 0, 47, 21) * unit) < 0.01, "notch and home bar: %s" % notch)
	# A canvas that already starts inside the page needs only what is left of the inset.
	var inner := insets("47,0,47,21,47,0,750,369,844,390", Vector2(750, 369))
	check(inner.distance_to(Vector4.ZERO) < 0.01, "canvas inside the safe area: %s" % inner)
	check(Native.safe_insets(view) == Vector4.ZERO, "outside a browser and a phone there is no safe area")
	print("RESULT web_safe_units: %s" % ("ok" if fails == 0 else "%d FAIL" % fails))
	get_tree().quit(mini(fails, 1))
