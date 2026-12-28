extends Node


func _ready() -> void:
	var script := load("res://scripts/ads_ios.gd")
	var ok := script != null and Ads.backend == null and Ads._make_backend() == null
	if script:
		var adapter: Object = script.new()
		for method in ["start", "load_ad", "is_ready", "show", "set_muted", "privacy_options_needed", "show_privacy_options"]:
			ok = adapter.has_method(method) and ok
		for event in ["loaded", "load_failed", "shown", "show_failed", "closed"]:
			ok = adapter.has_signal(event) and ok
		adapter.start({})
		ok = ok and not adapter.is_ready(Ads.KIND) and not adapter.privacy_options_needed()
	print("RESULT ads_ios_parse ", "OK" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
