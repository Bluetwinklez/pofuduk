extends RefCounted

signal loaded(kind: StringName)
signal load_failed(kind: StringName)
signal shown(kind: StringName)
signal show_failed(kind: StringName)
signal closed(kind: StringName)

const SRC := "res://addons/admob/gdscript/src/"
const KIND := &"interstitial"

var _mobile
var _ump
var _loader
var _ad
var _pending := ""
var _initialized := false
var _starting := false


func start(_config: Dictionary) -> void:
	if OS.get_name() != "iOS" or not Engine.has_singleton("PoingGodotAdMob"):
		return
	_mobile = load(SRC + "api/MobileAds.gd")
	if not Engine.has_singleton("PoingGodotAdMobConsentInformation"):
		_initialize()
		return
	_ump = load(SRC + "ump/api/UserMessagingPlatform.gd")
	var params = load(SRC + "ump/core/ConsentRequestParameters.gd").new()
	params.tag_for_under_age_of_consent = true
	_ump.consent_information.update(params, _initialize, func(_error): _initialize())


func _initialize() -> void:
	if _starting:
		return
	_starting = true
	var config = load(SRC + "api/core/RequestConfiguration.gd").new()
	config.tag_for_child_directed_treatment = 1
	config.tag_for_under_age_of_consent = -1
	config.max_ad_content_rating = "G"
	_mobile.set_request_configuration(config)
	_mobile.set_publisher_first_party_id_enabled(false)
	var listener = load(SRC + "api/listeners/OnInitializationCompleteListener.gd").new()
	listener.on_initialization_complete = _initialized_callback
	_mobile.initialize(listener)


func _initialized_callback(_status) -> void:
	_initialized = true
	if not _pending.is_empty():
		load_ad(KIND, _pending)


func load_ad(_kind: StringName, unit_id: String) -> void:
	if not _initialized:
		_pending = unit_id
		return
	_pending = ""
	_destroy()
	var request = load(SRC + "api/core/AdRequest.gd").new()
	request.extras = {"npa": "1"}
	var callback = load(SRC + "api/listeners/InterstitialAdLoadCallback.gd").new()
	callback.on_ad_loaded = _on_loaded
	callback.on_ad_failed_to_load = _on_failed
	_loader = load(SRC + "api/InterstitialAdLoader.gd").new()
	_loader.load(unit_id, request, callback)


func _on_loaded(ad) -> void:
	_loader = null
	_ad = ad
	loaded.emit(KIND)


func _on_failed(_error) -> void:
	_loader = null
	load_failed.emit(KIND)


func is_ready(_kind: StringName) -> bool:
	return _ad != null


func show(_kind: StringName) -> void:
	if not _ad:
		show_failed.emit(KIND)
		return
	var callback = _ad.full_screen_content_callback
	var current = _ad.get_instance_id()
	callback.on_ad_showed_full_screen_content = func():
		if _ad and _ad.get_instance_id() == current:
			shown.emit(KIND)
	callback.on_ad_failed_to_show_full_screen_content = func(_error):
		if not _ad or _ad.get_instance_id() != current:
			return
		_destroy()
		show_failed.emit(KIND)
	callback.on_ad_dismissed_full_screen_content = func():
		if not _ad or _ad.get_instance_id() != current:
			return
		_destroy()
		closed.emit(KIND)
	_ad.show()


func discard() -> void:
	_destroy()


func _destroy() -> void:
	if _ad:
		_ad.destroy()
		_ad = null


func set_muted(value: bool) -> void:
	if _mobile:
		_mobile.set_app_muted(value)


func privacy_options_needed() -> bool:
	if not _ump:
		return false
	var info = _ump.consent_information
	return info.get_privacy_options_requirement_status() == info.PrivacyOptionsRequirementStatus.REQUIRED


func show_privacy_options() -> void:
	if privacy_options_needed():
		_ump.show_privacy_options_form()
