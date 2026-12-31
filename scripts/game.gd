extends Node
## Autoload "Game": shared run state and the contract between player, level, camera and HUD.
## Nothing here knows how the player, the level or the HUD are built.

signal coins_changed(count: int)
signal friends_changed(rescued: int, total: int)
signal hearts_changed(hearts: int, max_hearts: int)
signal state_changed(state: int)
signal preparing_saved_level
## Something is about to be played: a title that still builds its world has to finish it now.
signal world_wanted
## The player must move to this transform (after a fall or losing all hearts).
signal respawn_requested(xform: Transform3D)
## The camera should go behind the player (double tap on the camera side, right stick pressed).
signal recentre_requested
signal checkpoint_reached(xform: Transform3D)
signal level_completed(stats: Dictionary)
## Pixels dragged on the camera area of the screen. Emitted by the touch controls, used by the camera.
signal look_input(delta: Vector2)
## Short message for the player, shown by the HUD.
signal toast(text: String)
## Cancels a queued or visible toast with this key/text.
signal toast_cancelled(text: String)
## Camera shake request, 0..1.
signal shake(amount: float)
## The player picked another animal on the title screen.
signal character_changed(id: String)
## A worn slot changed. The argument remains the current head id for old listeners.
signal hat_changed(id: String)
signal trail_changed
signal village_treats_changed
## Coins in the wallet (kept between runs, spent on hats).
signal bank_changed(bank: int)
## A setting changed (see SETTING_DEFAULTS).
signal settings_changed
## A hidden treasure of the current level was found for the first time: its number, how many now.
signal treasure_collected(index: int, count: int)
## The treasures now in hand are enough for this animal.
signal character_unlocked(id: String)
## The village wants a menu on screen: "shop" (hats) or "animals". Shown by the HUD.
signal menu_requested(menu: String)
## The player stands before the village gate of this level ("" = left it). Shown by the HUD.
signal gate_near(id: String)
## Another whole second of the run has passed.
signal seconds_changed(seconds: int)
## Another fall, a new checkpoint, or help taken or used up: see assist_offer() and shield.
signal assist_changed
## The player's animal began a dance (things/dance_list.gd) or stopped ("").
signal dance_changed(id: String)
## Villagers have joined in the dance for a moment.
signal villagers_danced
## A picture of the photo mode has been kept.
signal photo_taken

const I18n := preload("res://scripts/i18n.gd")
const TouchPlaces := preload("res://scripts/ui/touch_places.gd")

enum State { TITLE, PLAYING, PAUSED, WON }

## Development stage: every animal, hat, accessory, dance, level and brave run is open and free.
## None of this is written into the save: set it to false and the old rules are back.
var everything_open := true

## Selectable animals. All play the same; only the look differs.
const CHARACTERS: Array[Dictionary] = [
	{"id": "chick", "name": "Civciv", "coat": "Şeftali"},
	{"id": "cat", "name": "Kedi", "coat": "Gece Mavisi"},
	{"id": "rabbit", "name": "Tavşan", "coat": "Pembe"},
	{"id": "frog", "name": "Kurbağa", "coat": "Gök Mavisi"},
	{"id": "fox", "name": "Tilki", "coat": "Kutup Beyazı"},
	{"id": "penguin", "name": "Penguen", "coat": "Gri"},
	{"id": "raccoon", "name": "Rakun"},
	{"id": "crocodile", "name": "Timsah"},
]

## Treasures (over all levels) needed to play as an animal. An animal that is not listed is free.
const FROG_TREASURES := 2
const FOX_TREASURES := 4
const PENGUIN_TREASURES := 6
const RACCOON_TREASURES := 8
const CROCODILE_TREASURES := 10
const CHARACTER_TREASURES := {"frog": FROG_TREASURES, "fox": FOX_TREASURES, "penguin": PENGUIN_TREASURES,
	"raccoon": RACCOON_TREASURES, "crocodile": CROCODILE_TREASURES}

## Hidden treasures in every level, kept as bits in the level record. Found once, found for good.
const TREASURES_PER_LEVEL := 3

## Levels in play order. `needs` is the id of the level that must be finished first ("" = open).
const LEVELS: Array[Dictionary] = [
	{"id": "meadow", "name": "Çayır Adaları", "script": "res://scripts/level.gd", "needs": ""},
	{"id": "snow", "name": "Kar Tepeleri", "script": "res://scripts/levels/level_snow.gd", "needs": ""},
	{"id": "forest", "name": "Mantar Ormanı", "script": "res://scripts/levels/level_forest.gd", "needs": ""},
	{"id": "desert", "name": "Kum Harabeleri", "script": "res://scripts/levels/level_desert.gd", "needs": ""},
	{"id": "sky", "name": "Bulut Şatosu", "script": "res://scripts/levels/level_sky.gd", "needs": ""},
	{"id": "lantern", "name": "Fener Vadisi", "script": "res://scripts/levels/level_lantern.gd", "needs": ""},
	{"id": "cave", "name": "Kristal Mağara", "script": "res://scripts/levels/level_cave.gd", "needs": ""},
	{"id": "palm", "name": "Palmiye Adası", "script": "res://scripts/levels/level_palm.gd", "needs": ""},
]

## The village between the levels. Not a level: no stars, treasures, timer, friends or medal.
const HUB := {"id": "hub", "name": "Pawhop Köyü", "script": "res://scripts/levels/level_hub.gd"}

const WEAR_SLOTS: Array[String] = ["head", "face", "neck", "back"]
const WEAR_KEYS := {"head": "hat", "face": "face", "neck": "neck", "back": "back"}
const BODY_WEAR_ORDER: Array[String] = ["back", "neck", "face"]

## Stable atlas and outfit index order, including pieces waiting for their models.
const WEAR: Array[Dictionary] = [
	{"id": "cap", "name": "Kasket", "slot": "head", "price": 40},
	{"id": "bucket", "name": "Kova Şapka", "slot": "head", "price": 50},
	{"id": "straw", "name": "Hasır Şapka", "slot": "head", "price": 60},
	{"id": "flowers", "name": "Çiçek Tacı", "slot": "head", "price": 70},
	{"id": "party", "name": "Parti Şapkası", "slot": "head", "price": 80},
	{"id": "chef", "name": "Aşçı Şapkası", "slot": "head", "price": 90},
	{"id": "beanie", "name": "Bere", "slot": "head", "price": 100},
	{"id": "pompom", "name": "Ponponlu Bere", "slot": "head", "price": 110},
	{"id": "mushroom", "name": "Mantar Şapka", "slot": "head", "price": 120},
	{"id": "explorer", "name": "Kâşif Şapkası", "slot": "head", "price": 130},
	{"id": "cowboy", "name": "Kovboy Şapkası", "slot": "head", "price": 140},
	{"id": "tophat", "name": "Silindir Şapka", "slot": "head", "price": 150},
	{"id": "propeller", "name": "Pervaneli Şapka", "slot": "head", "price": 160},
	{"id": "pirate", "name": "Korsan Şapkası", "slot": "head", "price": 180},
	{"id": "headphones", "name": "Kulaklık", "slot": "head", "price": 200},
	{"id": "wizard", "name": "Büyücü Şapkası", "slot": "head", "price": 240},
	{"id": "knight", "name": "Şövalye Miğferi", "slot": "head", "price": 280},
	{"id": "crown", "name": "Taç", "slot": "head", "price": 300},
	{"id": "bowtie", "name": "Papyon", "slot": "neck", "price": 50},
	{"id": "bandana", "name": "Bandana", "slot": "neck", "price": 70},
	{"id": "scarf", "name": "Atkı", "slot": "neck", "price": 90},
	{"id": "glasses", "name": "Gözlük", "slot": "face", "price": 120},
	{"id": "backpack", "name": "Sırt Çantası", "slot": "back", "price": 180},
	{"id": "cape", "name": "Pelerin", "slot": "back", "price": 300},
	{"id": "nest", "name": "Kuş Yuvası", "slot": "head", "price": 0, "kind": "hat", "earned": true},
	{"id": "medal", "name": "Şampiyon Madalyası", "slot": "neck", "price": 0, "kind": "acc", "earned": true},
	{"id": "astronaut", "name": "Astronot Kaskı", "slot": "head", "price": 160},
	{"id": "viking", "name": "Viking Miğferi", "slot": "head", "price": 160},
	{"id": "plant", "name": "Filizli Saksı", "slot": "head", "price": 160},
	{"id": "nightcap", "name": "Uyku Başlığı", "slot": "head", "price": 160},
	{"id": "sailor", "name": "Denizci Şapkası", "slot": "head", "price": 160},
	{"id": "detective", "name": "Dedektif Kasketi", "slot": "head", "price": 160},
	{"id": "strawberry", "name": "Çilek Şapkası", "slot": "head", "price": 160},
	{"id": "snail", "name": "Salyangoz Kabuğu", "slot": "head", "price": 160},
	{"id": "jester", "name": "Soytarı Şapkası", "slot": "head", "price": 160},
	{"id": "stars", "name": "Yıldız Halesi", "slot": "head", "price": 160},
	{"id": "starglasses", "name": "Yıldız Gözlüğü", "slot": "face", "price": 120},
	{"id": "heartglasses", "name": "Kalp Gözlüğü", "slot": "face", "price": 120},
	{"id": "roundglasses", "name": "Yuvarlak Gözlük", "slot": "face", "price": 120},
	{"id": "divemask", "name": "Dalış Maskesi", "slot": "face", "price": 120},
	{"id": "eyepatch", "name": "Göz Bandı", "slot": "face", "price": 120},
	{"id": "moustache", "name": "Kıvrık Bıyık", "slot": "face", "price": 120},
	{"id": "garland", "name": "Çiçek Kolyesi", "slot": "neck", "price": 140},
	{"id": "bell", "name": "Çanlı Tasma", "slot": "neck", "price": 140},
	{"id": "ribbon_medal", "name": "Kurdeleli Madalya", "slot": "neck", "price": 140},
	{"id": "pearls", "name": "İnci Kolye", "slot": "neck", "price": 140},
	{"id": "stripes", "name": "Çizgili Atkı", "slot": "neck", "price": 140},
	{"id": "leaves", "name": "Yaprak Yaka", "slot": "neck", "price": 140},
	{"id": "butterfly", "name": "Kelebek Kanatları", "slot": "back", "price": 200},
	{"id": "wings", "name": "Tüylü Kanatlar", "slot": "back", "price": 200},
	{"id": "jetpack", "name": "Roket Çantası", "slot": "back", "price": 200},
	{"id": "shell", "name": "Kaplumbağa Kabuğu", "slot": "back", "price": 200},
	{"id": "guitar", "name": "Gitar", "slot": "back", "price": 200},
	{"id": "balloons", "name": "Balon Demeti", "slot": "back", "price": 200},
	{"id": "basket", "name": "Havuç Sepeti", "slot": "back", "price": 200},
	{"id": "starcape", "name": "Yıldızlı Pelerin", "slot": "back", "price": 200},
	{"id": "teapot", "name": "Çaydanlık", "slot": "head", "price": 160},
	{"id": "cupcake", "name": "Minik Kek", "slot": "head", "price": 160},
	{"id": "raincloud", "name": "Yağmur Bulutu", "slot": "head", "price": 160},
	{"id": "sprig_nest", "name": "Dallı Yuva", "slot": "head", "price": 160},
	{"id": "pineapple", "name": "Ananas", "slot": "head", "price": 160},
	{"id": "egg", "name": "Sahanda Yumurta", "slot": "head", "price": 160},
	{"id": "watermelon", "name": "Karpuz", "slot": "head", "price": 160},
	{"id": "sailboat", "name": "Yelkenli", "slot": "head", "price": 160},
	{"id": "acorn", "name": "Meşe Palamudu", "slot": "head", "price": 160},
	{"id": "volcano", "name": "Yanardağ", "slot": "head", "price": 160},
	{"id": "aviator", "name": "Pilot Gözlüğü", "slot": "face", "price": 120},
	{"id": "partymask", "name": "Parti Maskesi", "slot": "face", "price": 120},
	{"id": "ruffle", "name": "Fırfırlı Yaka", "slot": "neck", "price": 140},
	{"id": "kite", "name": "Uçurtma", "slot": "back", "price": 200},
	{"id": "beewings", "name": "Arı Kanatları", "slot": "back", "price": 200},
	{"id": "ribbon", "name": "Büyük Kurdele", "slot": "back", "price": 200},
	{"id": "forest_hood", "name": "Tüylü Kapüşon", "slot": "head", "price": 160},
	{"id": "trail_wrap", "name": "Bakır Tokalı Atkı", "slot": "neck", "price": 140},
	{"id": "forest_pack", "name": "Yapraklı Çanta", "slot": "back", "price": 200},
	{"id": "survey_tie", "name": "Kâşif Fuları", "slot": "neck", "price": 140},
	{"id": "survey_satchel", "name": "Harita Çantası", "slot": "back", "price": 200},
	{"id": "work_helmet", "name": "Sarı Baret", "slot": "head", "price": 160},
	{"id": "signal_collar", "name": "Reflektörlü Yaka", "slot": "neck", "price": 140},
	{"id": "tool_pack", "name": "Alet Çantası", "slot": "back", "price": 200},
	{"id": "ridge_collar", "name": "Dağcı Boyunluğu", "slot": "neck", "price": 140},
	{"id": "ridge_pack", "name": "Dağcı Çantası", "slot": "back", "price": 200},
	{"id": "rune_hood", "name": "Büyücü Kapüşonu", "slot": "head", "price": 160},
	{"id": "star_pendant", "name": "Yıldız Kolye", "slot": "neck", "price": 140},
	{"id": "scroll_pack", "name": "Parşömen Çantası", "slot": "back", "price": 200},
]

## Compatibility lists for callers that still group wear into hats and accessories.
var HATS: Array[Dictionary] = _legacy_stock(true)
var ACCS: Array[Dictionary] = _legacy_stock(false)

## sensitivity: camera turn speed multiplier (0.4 .. 2.0). quality: 0 low, 1 medium, 2 high.
## music, sound: volume 0 .. 1.
## Three stars per level, kept as bits in the level record. A star stays once earned.
const STAR_FINISH := 1
const STAR_FRIENDS := 2
const STAR_TIME := 4
const STAR_NAMES: Array[String] = ["Bölümü bitir", "Bütün dostları kurtar", "Gümüş süreyi geç"]

## shake: camera shake on. cam_assist: the camera helps by turning on its own.
## left_handed: stick right, buttons left. button_size: touch buttons, 0 small, 1 normal, 2 large.
## haptics: vibration. game_speed: index into GAME_SPEEDS. pad_sensitivity: like sensitivity, for
## the right stick of a controller. fall_assist: offer help after several falls.
## language: "tr", "en" or "" = as the device, see language().
## fixed_stick: the movement stick stays in its corner. button_opacity: 0 faint, 1 normal, 2 solid.
## invert_x, invert_y: the camera turns against the finger (and against the right stick of a pad).
## reduce_motion: calmer effects and camera, see scripts/motion.gd.
## ghost: show the own best run of the level, see scripts/things/ghost.gd.
const SETTING_DEFAULTS := {"sensitivity": 1.0, "quality": 1, "music": 1.0, "sound": 1.0,
	"shake": true, "cam_assist": true, "left_handed": false, "button_size": 1,
	"haptics": true, "game_speed": 0, "pad_sensitivity": 1.0, "fall_assist": true, "language": "",
	"fixed_stick": false, "button_opacity": 1, "invert_x": false, "invert_y": false,
	"reduce_motion": false, "ghost": true,
	"landing_ring": true, "show_clock": true, "stick_size": 1, "haptic_strength": 1, "pad_rest": 0.2,
	"sensitivity_y": 1.0, "cam_distance": 1, "auto_quality": true, "fps_limit": 2, "shadows": true,
	"particles": 1, "show_fps": false, "master": 1.0, "ui_sound": 1.0, "button_places": {},
	"room_name": -1, "room_players": true, "room_emotes": true}
## Setting "fps_limit": frames per second, 0 = as many as the screen shows.
const FPS_LIMITS: Array[int] = [30, 60, 0]
## Parts of the save that are neither settings nor progress: they outlive erase_progress().
const KEPT: Array[String] = ["muted", "compass", "ads"]
const GAME_SPEEDS: Array[float] = [1.0, 0.85, 0.7]
## Falls (or lost lives) since the last checkpoint after which help is offered.
const SHIELD_FALLS := 3
const SKIP_FALLS := 5
const QUALITY_SCALE: Array[float] = [0.6, 0.8, 1.0]

# Physics layer bits (see project.godot layer names).
const WORLD := 1
const PLAYER := 2
const ENEMY := 4
const TRIGGER := 8
const HITTABLE := 16

## Runs of a scene in res://tests/ get a file of their own, so that they never touch the real save.
var SAVE_PATH := "user://pofuduk_save_test.json" if _is_test_run() else "user://pofuduk_save.json"
var net: Node
var room_flow: Node
var room_active := false
var _default_room_name := 0
## The place currently played through a room, separate from the selected solo level.
var room_place := ""
## Seconds without damage before one heart comes back.
const REGEN_SECONDS := 14.0

var state: int = State.TITLE
var coins := 0
var friends_rescued := 0
var friends_total := 0
## Rescued friends needed to open the gate. Set by the level.
var friends_needed := 3
var max_hearts := 3
var hearts := 3
## Seconds played in this run.
var time := 0.0
## Where the player returns after a fall. Set by the level and by checkpoints.
var checkpoint := Transform3D.IDENTITY
## Below this height the player has fallen off the world. Set by the level.
var kill_y := -25.0
## Gold, silver, bronze times in seconds. Set by the level.
var medal_times: Array[float] = [150.0, 240.0, 400.0]
## Falls and lost lives since the last checkpoint.
var falls := 0
## The blue heart: takes the next hit or fall instead of a real one.
var shield := false
## A checkpoint was skipped in this run: no gold medal.
var assisted := false
## The player node, set by the player itself in _ready.
var player: Node3D
## Set by the challenges of the level (things/challenges.gd): asked with "was it a fall" before a hit
## or a fall costs anything. True = it was dealt with there, the player is back at the post.
var hit_taker := Callable()
## The dance the player's animal does now, "" = none.
var dance := ""
## Language of the device, for players who have not picked one. Tests set it.
var device_locale := OS.get_locale()
## True after "play again": the title screen is skipped.
var skip_title := false
## The village is built instead of the level in the save. Survives scene reloads.
var in_hub := false
## The village already built behind the opening picture, until either route leaves the title.
var title_village: Node3D
## Scripts that main.gd loaded ahead of their use.
var kept_scripts: Array[Resource] = []
## Only this run; restarting keeps it, leaving the level clears it.
var brave := false
## Saved between sessions. `levels` is level id -> {best_time, best_friends, medal, done, stars, treasures}.
## `hub_coins` has one bit for every village coin found; each is found once, for good.
## `bank` is the coin wallet. `best_time` is the current level's best, kept for older code.
var save := {
	"ads": {},
	"best_time": 0.0, "best_friends": 0, "bank": 0, "muted": false, "character": "chick",
	"level": "meadow", "levels": {}, "hat": "", "hats": [], "face": "", "neck": "", "back": "", "accs": [], "hub_coins": 0,
	"sensitivity": 1.0, "quality": 1, "music": 1.0, "sound": 1.0,
	"shake": true, "cam_assist": true, "left_handed": false, "button_size": 1,
	"haptics": true, "game_speed": 0, "pad_sensitivity": 1.0, "fall_assist": true, "language": "",
	"fixed_stick": false, "button_opacity": 1, "invert_x": false, "invert_y": false,
	"reduce_motion": false, "ghost": true,
	"landing_ring": true, "show_clock": true, "stick_size": 1, "haptic_strength": 1, "pad_rest": 0.2,
	"sensitivity_y": 1.0, "cam_distance": 1, "auto_quality": true, "fps_limit": 2, "shadows": true,
	"particles": 1, "show_fps": false, "master": 1.0, "ui_sound": 1.0, "button_places": {},
	"room_name": -1, "room_players": true, "room_emotes": true,
	# goals: see scripts/goals.gd. level_coins: level id -> [most coins of one run, coins there are].
	# hub_party: the village has celebrated that all levels are finished.
	# challenges: see scripts/things/challenge_list.gd. compass: the arrow to what is missing is on.
	# brave: level id -> {done, best_time} of the brave runs. progress_backup: see scripts/save_code.gd.
	# album: the stickers, see scripts/album.gd.
	"goals": {}, "level_coins": {}, "hub_party": false, "challenges": {}, "compass": false,
	"brave": {}, "progress_backup": {}, "album": {},
	"bosses": {}, "coats": {},
	"outfit_presets": [{}, {}, {}], "daily_wish": {}, "trail": "", "village_treats": {},
	"hub_seen": false,
}

## The save of a new player.
var _fresh: Dictionary = save.duplicate(true)

const AUTOSAVE_MSEC := 4000

var _regen := 0.0
## Locked animal that is only looked at on the title screen, "" = none.
var _preview := ""
var _unsaved := false
var _saved_at := 0
var _shield_taken := false  ## since the last checkpoint
var _speed_set := 1.0  ## the time scale this node set last


func _ready() -> void:
	boot_begin()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	_use_test_save_suffix()
	_load()
	I18n.install()
	apply_language()
	if not _level_exists(save.level):
		save.level = LEVELS[0].id
	# A save from before levels existed has only one record: it belongs to the first level.
	if save.levels.is_empty() and float(save.best_time) > 0.0:
		save.levels[LEVELS[0].id] = {
			"best_time": float(save.best_time), "best_friends": int(save.best_friends),
			"medal": 0, "done": true, "stars": STAR_FINISH,
		}
	_drop_locked_character()
	save.best_time = level_record().best_time
	apply_settings.call_deferred()
	# Loaded here, because the script itself uses this autoload.
	goals = load("res://scripts/goals.gd").new()
	goals.name = "Goals"
	add_child(goals)
	ghost = load("res://scripts/things/ghost.gd").new()
	add_child(ghost)
	album = load("res://scripts/album.gd").new()
	album.name = "Album"
	add_child(album)
	# After the album: it knows what full pages have given.
	_drop_unowned_wear()
	_setup_rooms()


func _setup_rooms() -> void:
	var script: Script = load("res://scripts/net/net.gd")
	net = script.new()
	net.name = "Net"
	add_child(net)
	_enable_room_controls()


func _enable_room_controls() -> void:
	if room_flow != null or net.state == net.State.OFF:
		return
	var names: Script = load("res://scripts/net/net_names.gd")
	var pick: Vector2i = names.roll()
	_default_room_name = pick.x
	if int(setting("room_name")) < 0:
		save.room_name = _default_room_name
		_unsaved = true
	room_flow = load("res://scripts/net/room_flow.gd").new()
	room_flow.client = net
	net.add_child(room_flow)


func reroll_room_name() -> void:
	set_setting("room_name", (room_name_index() + randi_range(1, 19)) % 20)


func room_name_index() -> int:
	var saved := int(setting("room_name"))
	return _default_room_name if saved < 0 else saved


func room_display_name() -> String:
	var names: Script = load("res://scripts/net/net_names.gd")
	return names.display(room_name_index(), names.ANIMAL_IDS.find(character_id()), tr)


func _use_test_save_suffix() -> void:
	if not OS.is_debug_build():
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--save-suffix="):
			var suffix := arg.substr(14)
			if suffix.length() <= 9 and not suffix.is_empty() \
					and suffix.is_valid_int() and str(int(suffix)) == suffix and int(suffix) >= 0:
				SAVE_PATH = "user://pofuduk_save_test_%s.json" % suffix
				return


func _process(delta: float) -> void:
	# Coins collected just after a save would otherwise wait for the next pickup to be written.
	if _unsaved and Time.get_ticks_msec() - _saved_at > AUTOSAVE_MSEC:
		_save()
	if not world_playing() or in_hub:
		return
	var second := int(time)
	time += delta
	if int(time) != second:
		seconds_changed.emit(int(time))
	if hearts < max_hearts and not brave:
		_regen += delta
		if _regen >= REGEN_SECONDS:
			heal(1)


## Only single movement speeds change. Clocks, pauses and attack warnings keep their timing.
func danger_speed() -> float:
	return (1.1 if save.level == "forest" else 1.2) if brave else 1.0


func is_playing() -> bool:
	return state == State.PLAYING


func world_playing() -> bool:
	return state == State.PLAYING or (room_active and state == State.PAUSED)


## Called by main.gd before the level is built.
func reset_run() -> void:
	coins = 0
	friends_rescued = 0
	friends_total = 0
	max_hearts = 2 if brave else 3
	hearts = max_hearts
	time = 0.0
	_regen = 0.0
	_preview = ""
	player = null
	hit_taker = Callable()
	dance = ""
	falls = 0
	shield = false
	assisted = false
	_shield_taken = false
	get_tree().paused = false
	state = State.TITLE
	_apply_speed()


func start_level() -> void:
	if state == State.TITLE and not in_hub:
		world_wanted.emit()
		preparing_saved_level.emit()
	cancel_preview()
	_set_state(State.PLAYING)
	coins_changed.emit(coins)
	friends_changed.emit(friends_rescued, friends_total)
	hearts_changed.emit(hearts, max_hearts)
	boot_started_play()


func set_paused(paused: bool) -> void:
	if paused and state == State.PLAYING:
		get_tree().paused = not room_active
		_set_state(State.PAUSED)
		_save_if_changed()
	elif not paused and state == State.PAUSED:
		get_tree().paused = false
		_set_state(State.PLAYING)


func restart_level() -> void:
	if room_active:
		room_flow.choose(room_flow.current_place())
		return
	_save()
	skip_title = true
	get_tree().paused = false
	get_tree().reload_current_scene()


func return_to_title() -> void:
	if room_flow != null:
		room_flow.leave()
	room_place = ""
	brave = false
	in_hub = false
	skip_title = false
	get_tree().paused = false
	_save_if_changed()
	get_tree().reload_current_scene.call_deferred()


func add_coins(count := 1) -> void:
	coins += count
	coins_changed.emit(coins)
	# Coins go straight into the wallet; it is written to disk at checkpoints and at the goal.
	save.bank += count
	bank_changed.emit(save.bank)
	# Written at once at checkpoints, the goal and on pause; otherwise a few seconds later,
	# so closing the page loses at most the last handful of coins.
	_unsaved = true
	if Time.get_ticks_msec() - _saved_at > AUTOSAVE_MSEC:
		_save()


## Every cage calls this once in _ready.
func register_friend() -> void:
	friends_total += 1
	friends_changed.emit(friends_rescued, friends_total)


func rescue_friend() -> void:
	friends_rescued += 1
	friends_changed.emit(friends_rescued, friends_total)
	if friends_rescued == 1 and friends_rescued < friends_needed:
		toast.emit(tr("Kapı için %d dost daha") % (friends_needed - friends_rescued))


func heal(amount := 1) -> void:
	hearts = mini(hearts + amount, max_hearts)
	_regen = 0.0
	hearts_changed.emit(hearts, max_hearts)


## Takes hearts away. Returns false when the player lost the last one;
## the player is then sent back to the checkpoint with full hearts.
func damage(amount := 1) -> bool:
	if not world_playing() or in_hub:
		return true
	if hit_taker.is_valid() and hit_taker.call(false):
		return false
	_regen = 0.0
	if shield:
		shield = false
		toast.emit("Kalkan seni korudu!")
		assist_changed.emit()
		return true
	hearts = maxi(hearts - amount, 0)
	hearts_changed.emit(hearts, max_hearts)
	if hearts > 0:
		return true
	hearts = max_hearts
	hearts_changed.emit(hearts, max_hearts)
	toast.emit("Tekrar dene!")
	_count_fall()
	respawn_requested.emit(checkpoint)
	return false


## The player fell off the world: one heart, back to the checkpoint.
func fall_out() -> void:
	if not world_playing():
		respawn_requested.emit(checkpoint)
		return
	if hit_taker.is_valid() and hit_taker.call(true):
		return
	if damage(1):
		_count_fall()
		respawn_requested.emit(checkpoint)


## "Takıldım" in the pause menu: back to the checkpoint, no heart and no fall counted.
func unstuck() -> void:
	set_paused(false)
	respawn_requested.emit(checkpoint)


func set_checkpoint(xform: Transform3D, announce := true) -> void:
	checkpoint = xform
	falls = 0
	_shield_taken = false
	assist_changed.emit()
	if announce:
		checkpoint_reached.emit(xform)
		_save()


## Called by the goal when the player reaches it.
func complete_level() -> void:
	if state != State.PLAYING or in_hub:
		return
	if brave:
		load("res://scripts/brave.gd").finish()
		return
	var medal := 0
	for i in medal_times.size():
		if time <= medal_times[i]:
			medal = 3 - i
			break
	if assisted:
		medal = mini(medal, 2)
	var record := level_record()
	var new_best: bool = not assisted and (record.best_time <= 0.0 or time < record.best_time)
	# Old records use best_time for both clocks. Store the solo time only when they differ.
	var solo_time: float = record.get("ghost_time", record.best_time)
	var new_ghost := not assisted and not room_active and (solo_time <= 0.0 or time < solo_time)
	if new_ghost:
		solo_time = time
	if new_best:
		record.best_time = time
	if not assisted:
		if solo_time != record.best_time:
			record["ghost_time"] = solo_time
		else:
			record.erase("ghost_time")
	record.best_friends = maxi(record.best_friends, friends_rescued)
	record.medal = maxi(record.medal, medal)
	record.done = true
	var run_stars := STAR_FINISH
	if friends_total > 0 and friends_rescued >= friends_total:
		run_stars |= STAR_FRIENDS
	if medal >= 2:
		run_stars |= STAR_TIME
	var new_stars: int = run_stars & ~int(record.stars)
	record.stars = int(record.stars) | run_stars
	save.levels[level_id()] = record
	if level_id() == save.level:
		save.best_time = record.best_time
		save.best_friends = record.best_friends
	_save()
	_set_state(State.WON)
	## medal: 3 gold, 2 silver, 1 bronze, 0 none.
	level_completed.emit({
		"time": time, "coins": coins, "friends": friends_rescued, "friends_total": friends_total,
		"medal": medal, "best_time": record.best_time, "new_best": new_best, "new_ghost": new_ghost,
		"assisted": assisted,
		## Bit masks of STAR_*: earned in this run, held in total, earned for the first time now.
		"stars": run_stars, "stars_best": record.stars, "new_stars": new_stars,
	})


# --- Fall assist ---

func _count_fall() -> void:
	if in_hub:
		return
	falls += 1
	assist_changed.emit()


## The help the player may take now: "shield", "skip" or "" for none.
func assist_offer() -> String:
	if in_hub or not setting("fall_assist"):
		return ""
	if falls >= SKIP_FALLS and next_checkpoint() != null:
		return "skip"
	if falls >= SHIELD_FALLS and not _shield_taken:
		return "shield"
	return ""


## Takes what assist_offer() says. The shield is given once between two checkpoints.
func accept_assist() -> void:
	if state != State.PLAYING:
		return
	match assist_offer():
		"shield":
			_shield_taken = true
			shield = true
			assist_changed.emit()
		"skip":
			assisted = true
			# As if the player had walked into it: flag, toast, save, falls back to 0.
			next_checkpoint().body_entered.emit(player)
			respawn_requested.emit(checkpoint)


## The first checkpoint after the furthest one reached, null after the last.
func next_checkpoint() -> Area3D:
	var reached := -1
	for flag in get_tree().get_nodes_in_group(&"checkpoints"):
		if flag.used:
			reached = maxi(reached, flag.order)
	var next: Area3D = null
	for flag in get_tree().get_nodes_in_group(&"checkpoints"):
		if flag.order > reached and (next == null or flag.order < next.order):
			next = flag
	return next


func set_dance(id: String) -> void:
	if dance != id:
		dance = id
		dance_changed.emit(id)


func set_muted(muted: bool) -> void:
	save.muted = muted
	_save()
	Sfx.set_muted(muted)


# --- Levels ---

func level_id() -> String:
	return room_place if not room_place.is_empty() and room_place != HUB.id else save.level


## The LEVELS entry of a level (default: the current one).
func level_entry(id := "") -> Dictionary:
	var wanted: String = level_id() if id == "" else id
	for entry in LEVELS:
		if entry.id == wanted:
			return entry
	return LEVELS[0]


func level_name(id := "") -> String:
	return tr(level_entry(id).name)


## {best_time (0 = none), best_friends, medal (0..3), done, stars, treasures (both bits)} of a level (default: the current one).
func level_record(id := "") -> Dictionary:
	var wanted: String = level_id() if id == "" else id
	var record := {"best_time": 0.0, "best_friends": 0, "medal": 0, "done": false, "stars": 0, "treasures": 0}
	var stored: Variant = save.levels.get(wanted)
	if stored is Dictionary:
		record.best_time = float(stored.get("best_time", 0.0))
		if stored.has("ghost_time"):
			record["ghost_time"] = float(stored.ghost_time)
		record.best_friends = int(stored.get("best_friends", 0))
		record.medal = int(stored.get("medal", 0))
		record.done = bool(stored.get("done", false))
		record.stars = int(stored.get("stars", STAR_FINISH if record.done else 0))
		record.treasures = int(stored.get("treasures", 0)) & ((1 << TREASURES_PER_LEVEL) - 1)
	return record


## How many of the three stars a level has (default: the current level).
func level_stars(id := "") -> int:
	var bits: int = level_record(id).stars
	return (bits & 1) + ((bits >> 1) & 1) + ((bits >> 2) & 1)


func total_stars() -> int:
	var total := 0
	for entry in LEVELS:
		total += level_stars(entry.id)
	return total


func max_stars() -> int:
	return LEVELS.size() * 3


## Marks a treasure (0..2) of the current level as found and saves at once.
## Returns false when it was found before or does not exist.
func collect_treasure(index: int) -> bool:
	if in_hub or brave or index < 0 or index >= TREASURES_PER_LEVEL or has_treasure(level_id(), index):
		return false
	var before := total_treasures()
	var record := level_record()
	record.treasures = int(record.treasures) | (1 << index)
	# A new dictionary, so a copy of the save taken earlier stays as it was.
	save.levels = save.levels.duplicate()
	save.levels[level_id()] = record
	_save()
	treasure_collected.emit(index, level_treasures())
	for id: String in CHARACTER_TREASURES:
		var needed: int = CHARACTER_TREASURES[id]
		if not everything_open and before < needed and total_treasures() >= needed:
			character_unlocked.emit(id)
	return true


func has_treasure(id: String, index: int) -> bool:
	return index >= 0 and int(level_record(id).treasures) & (1 << index) != 0


## How many treasures of a level have been found (default: the current level).
func level_treasures(id := "") -> int:
	var count := 0
	for i in TREASURES_PER_LEVEL:
		count += (int(level_record(id).treasures) >> i) & 1
	return count


func total_treasures() -> int:
	var total := 0
	for entry in LEVELS:
		total += level_treasures(entry.id)
	return total


func max_treasures() -> int:
	return LEVELS.size() * TREASURES_PER_LEVEL


func level_unlocked(id: String) -> bool:
	var needs: String = level_entry(id).needs
	return everything_open or needs == "" or level_record(needs).done


## Id of the level after the current one, "" when this is the last.
func next_level_id() -> String:
	for i in LEVELS.size() - 1:
		if LEVELS[i].id == level_id():
			return LEVELS[i + 1].id
	return ""


## Switches to another level. Title cards only save the selection; other callers rebuild the world.
## Returns false when the level is unknown or locked.
func set_level(id: String, start := false, as_brave := false, title_card := false) -> bool:
	if room_active:
		return not as_brave and start and room_flow.choose(id)
	if not _level_exists(id) or not level_unlocked(id):
		return false
	if as_brave and (not start or not (everything_open or level_record(id).done)):
		return false
	brave = as_brave
	room_place = ""
	save.level = id
	save.best_time = level_record().best_time
	_save()
	if title_card and not start:
		return true
	skip_title = start
	in_hub = false
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()
	return true


## Next (step 1) or previous (step -1) unlocked level; rebuilds the world when it changes.
func cycle_level(step: int) -> void:
	var index := 0
	for i in LEVELS.size():
		if LEVELS[i].id == save.level:
			index = i
	for k in range(1, LEVELS.size()):
		var entry: Dictionary = LEVELS[posmod(index + step * k, LEVELS.size())]
		if level_unlocked(entry.id):
			set_level(entry.id)
			return


func _level_exists(id: String) -> bool:
	for entry in LEVELS:
		if entry.id == id:
			return true
	return false


# --- Village ---

func _has_title_village() -> bool:
	return state == State.TITLE and not in_hub and not skip_title \
			and is_instance_valid(title_village) and title_village.is_inside_tree() \
			and not title_village.is_queued_for_deletion()


## True once the player has visited the village or has older progress (a finished level or coins).
func is_hub_seen() -> bool:
	if bool(save.get("hub_seen", false)) or int(save.get("bank", 0)) > 0:
		return true
	var levels: Variant = save.get("levels")
	if levels is Dictionary:
		for record: Variant in levels.values():
			if record is Dictionary and bool(record.get("done", false)):
				return true
	return false


## Reuses the village behind the title when available. Returns true for an in-place start.
func enter_hub() -> bool:
	if room_active:
		room_flow.choose(HUB.id)
		return false
	if not save.get("hub_seen", false):
		save.hub_seen = true
		_unsaved = true
	room_place = ""
	world_wanted.emit()
	var body: CharacterBody3D = player as CharacterBody3D if is_instance_valid(player) else null
	var reuse := _has_title_village() and body != null and body.is_inside_tree()
	brave = false
	in_hub = true
	skip_title = true
	get_tree().paused = false
	if reuse:
		title_village = null
		_save_if_changed()
		body.global_transform = checkpoint
		body.velocity = Vector3.ZERO
		body.reset_physics_interpolation()
		start_level()
		return true
	_save()
	get_tree().reload_current_scene.call_deferred()
	return false


# --- Boot timing ---------------------------------------------------------------------------------

var _boot_enabled := false
var _boot_title_origin_ms := 0
var _boot_web_draw_ms := -1.0
var _boot_ms: Dictionary[String, int] = {}


func boot_begin() -> void:
	_boot_ms["game_ready_ms"] = Time.get_ticks_msec()
	_boot_enabled = "--boot-log" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		_boot_enabled = _boot_enabled or JavaScriptBridge.eval(
				"new URLSearchParams(location.search).has('--boot-log')", true) == true


func boot_main_start(title: bool) -> void:
	var now := Time.get_ticks_msec()
	if title:
		var game_ready: int = _boot_ms["game_ready_ms"]
		_boot_title_origin_ms = now if _boot_ms.has("main_start_ms") else 0
		_boot_ms.clear()
		_boot_ms["game_ready_ms"] = game_ready
		_boot_ms["main_start_ms"] = now
	elif _boot_ms.has("press_ms") and not _boot_ms.has("play_frame_ms"):
		_boot_ms["play_main_start_ms"] = now


func boot_main_end(title: bool) -> void:
	if title and not _boot_ms.has("main_end_ms"):
		_boot_ms["main_end_ms"] = Time.get_ticks_msec()
		_boot_after_draw("first_draw_ms")
	elif _boot_ms.has("play_main_start_ms") and not _boot_ms.has("play_main_end_ms"):
		_boot_ms["play_main_end_ms"] = Time.get_ticks_msec()


func boot_pressed() -> void:
	if state == State.TITLE and not in_hub and _boot_ms.has("main_end_ms") and not _boot_ms.has("press_ms"):
		_boot_ms["press_ms"] = Time.get_ticks_msec()


func boot_started_play() -> void:
	if _boot_ms.has("press_ms") and not _boot_ms.has("play_frame_ms"):
		var stamp := _boot_after_draw.bind("play_frame_ms")
		if not get_tree().physics_frame.is_connected(stamp):
			get_tree().physics_frame.connect(stamp, CONNECT_ONE_SHOT)


func boot_warmed() -> void:
	var key := "play_warmed_ms" if _boot_ms.has("play_main_end_ms") else "warmed_ms"
	if not _boot_ms.has(key):
		_boot_ms[key] = Time.get_ticks_msec()
		_boot_report()


func boot_elapsed() -> Vector2i:
	var first: int = _boot_ms.get("first_draw_ms", -1)
	var play: int = _boot_ms.get("play_frame_ms", -1)
	return Vector2i(first - _boot_title_origin_ms if first >= 0 else -1,
			play - _boot_ms["press_ms"] if play >= 0 else -1)


func _boot_after_draw(key: String) -> void:
	var stamp := _boot_drawn.bind(key)
	var frame: Signal = get_tree().process_frame if DisplayServer.get_name() == "headless" else RenderingServer.frame_post_draw
	if not frame.is_connected(stamp):
		frame.connect(stamp, CONNECT_ONE_SHOT)


func _boot_drawn(key: String) -> void:
	_boot_ms[key] = Time.get_ticks_msec()
	if key == "first_draw_ms" and _boot_enabled and OS.has_feature("web"):
		_boot_web_draw_ms = float(JavaScriptBridge.eval("performance.now()", true))
	_boot_report()


func _boot_report() -> void:
	if not _boot_enabled or not _boot_ms.has("first_draw_ms") or not _boot_ms.has("play_frame_ms"):
		return
	if not _boot_ms.has("warmed_ms") and not _boot_ms.has("play_warmed_ms"):
		return
	if _boot_ms.has("play_main_end_ms") and not _boot_ms.has("play_warmed_ms"):
		return
	_boot_enabled = false
	var elapsed := boot_elapsed()
	var line := "BOOT %s title_ready_ms=%d play_to_control_ms=%d" % [
		JSON.stringify(_boot_ms), elapsed.x, elapsed.y]
	if OS.has_feature("web"):
		var download: Variant = JavaScriptBridge.eval("window.pofudukDownloadEndMs ?? -1", true)
		line += " download_end_ms=%.1f web_title_ready_ms=%.1f" % [float(download), _boot_web_draw_ms]
		JavaScriptBridge.eval("console.log(%s)" % JSON.stringify(line), true)
	else:
		print(line)


# --- End boot timing -----------------------------------------------------------------------------


## Opens a menu in the village. The player stands still meanwhile and the camera turns to its
## face, as on the title screen.
func open_hub_menu(menu: String) -> void:
	if in_hub and state == State.PLAYING:
		_set_state(State.TITLE)
		menu_requested.emit(menu)


func close_hub_menu() -> void:
	if in_hub and state == State.TITLE:
		cancel_preview()
		_set_state(State.PLAYING)


func has_hub_coin(index: int) -> bool:
	return int(save.hub_coins) & (1 << index) != 0


## Remembers a village coin for good, so it cannot be collected again on the next visit.
func mark_hub_coin(index: int) -> void:
	save.hub_coins = int(save.hub_coins) | (1 << index)
	_save()


# --- Village goals and coins per level ---

## The optional goals of the notice board (scripts/goals.gd).
var goals: Node
## The sticker album, see scripts/album.gd.
var album: Node
## Records the runs and shows the best one, see scripts/things/ghost.gd.
var ghost: MeshInstance3D


## Coins given for something else than a pickup: into the wallet, not onto the run's counter.
func reward_coins(count: int) -> void:
	save.bank += count
	bank_changed.emit(save.bank)
	_save()


## Most coins of one run in a level and how many there are, 0 before it was played once.
func level_coins(id := "") -> Vector2i:
	var stored: Variant = save.level_coins.get(level_id() if id == "" else id)
	return Vector2i(int(stored[0]), int(stored[1])) if stored is Array and stored.size() == 2 else Vector2i.ZERO


## Told by the goals while a level is played. Written to disk together with the wallet.
func note_level_coins(count: int, all: int) -> void:
	var most := mini(maxi(count, level_coins().x), all)
	if in_hub or all <= 0 or level_coins() == Vector2i(most, all):
		return
	# A new dictionary, so a copy of the save taken earlier stays as it was.
	save.level_coins = save.level_coins.duplicate()
	save.level_coins[level_id()] = [most, all]


## "Para 57/94" for the card of a level, "" before it was played once.
func level_coins_text(id := "") -> String:
	var found := level_coins(id)
	return tr("Para %d/%d") % [found.x, found.y] if found.y > 0 else ""


func all_levels_done() -> bool:
	return LEVELS.all(func(entry: Dictionary) -> bool: return level_record(entry.id).done)


# --- Wallet and hats ---

func bank() -> int:
	return save.bank


func wear_id(slot: String) -> String:
	if not WEAR_KEYS.has(slot):
		return ""
	var id: Variant = save.get(WEAR_KEYS[slot], "")
	return id if id is String and not wear_entry(slot, id).is_empty() else ""


func worn() -> Dictionary:
	var outfit: Dictionary = {}
	for slot: String in WEAR_SLOTS:
		outfit[slot] = wear_id(slot)
	return outfit


func wear_slot(id: String) -> String:
	return wear_catalog_entry(id).get("slot", "")


## Catalog lookup includes pieces whose assets have not arrived.
func wear_catalog_entry(id: String) -> Dictionary:
	for entry: Dictionary in WEAR:
		if entry.id == id:
			return entry
	return {}


var _wear_seen: Dictionary = {}


func wear_entry(slot: String, id: String) -> Dictionary:
	if slot not in WEAR_SLOTS:
		return {}
	if id.is_empty():
		return {"id": "", "name": "Yok", "slot": slot, "price": 0}
	var entry: Dictionary = wear_catalog_entry(id)
	return entry if entry.get("slot", "") == slot and _wear_ready(entry) else {}


func wear_list(slot: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if slot not in WEAR_SLOTS:
		return entries
	entries.append(wear_entry(slot, ""))
	for entry: Dictionary in WEAR:
		if entry.slot == slot and _wear_ready(entry):
			entries.append(entry)
	return entries


## Stable numbers for saved ghost looks and room profiles. Zero is the empty slot.
func wear_number(slot: String, id: String) -> int:
	var entry: Dictionary = wear_entry(slot, id)
	return WEAR.find(entry) + 1


func wear_from_number(slot: String, number: int) -> String:
	if number < 1 or number > WEAR.size():
		return ""
	var entry: Dictionary = WEAR[number - 1]
	return entry.id if slot == entry.slot and _wear_ready(entry) else ""


func _wear_ready(entry: Dictionary) -> bool:
	if entry.get("earned", false):
		return true  # The album's two pieces are built in code.
	if not _wear_seen.has(entry.id):
		# Asked many times over by the wardrobe; the files do not come or go while the game runs.
		var prefix: String = "hat" if entry.slot == "head" else "acc"
		_wear_seen[entry.id] = ResourceLoader.exists("res://models/%s_%s.glb" % [prefix, entry.id], "PackedScene")
	return _wear_seen[entry.id]


func owns_wear(slot: String, id: String) -> bool:
	var entry: Dictionary = wear_entry(slot, id)
	if entry.is_empty():
		return false
	if id.is_empty() or everything_open:
		return true
	if entry.get("earned", false):
		return album != null and album.has_reward(entry.kind, id)
	var bought: Array = save.hats if slot == "head" else save.accs
	return id in bought


func buy_wear(slot: String, id: String) -> bool:
	var entry: Dictionary = wear_entry(slot, id)
	if entry.is_empty() or entry.get("earned", false) or owns_wear(slot, id) or bank() < int(entry.price):
		return false
	var bought: Array = save.hats if slot == "head" else save.accs
	bought.append(id)
	save.bank -= int(entry.price)
	save[WEAR_KEYS[slot]] = id
	_save()
	bank_changed.emit(save.bank)
	hat_changed.emit(hat_id())
	return true


func set_wear(slot: String, id: String) -> void:
	if not owns_wear(slot, id) or wear_id(slot) == id:
		return
	save[WEAR_KEYS[slot]] = id
	_save()
	hat_changed.emit(hat_id())


func clear_wear(slots: Array[String] = WEAR_SLOTS) -> void:
	var changed: bool = false
	for slot: String in slots:
		if wear_id(slot) != "":
			save[WEAR_KEYS[slot]] = ""
			changed = true
	if changed:
		_save()
		hat_changed.emit(hat_id())


## Apply the complete look before saving or asking the player and previews to rebuild.
func apply_outfit(animal: String, outfit: Dictionary) -> bool:
	if animal.is_empty() or character_name(animal).is_empty() or not character_free(animal):
		return false
	for slot: String in WEAR_SLOTS:
		var id: Variant = outfit.get(slot, "")
		if not id is String or not owns_wear(slot, id):
			return false
	var animal_changed: bool = animal != character_id() or not _preview.is_empty()
	_preview = ""
	save.character = animal
	for slot: String in WEAR_SLOTS:
		save[WEAR_KEYS[slot]] = outfit.get(slot, "")
	_save()
	if animal_changed:
		character_changed.emit(animal)
	else:
		hat_changed.emit(hat_id())
	return true


## Resolves old acc only when the destination did not already have a slot key.
## Used by both local saves and portable progress before ownership checks.
func clean_outfit(data: Dictionary) -> Dictionary:
	var legacy: Variant = data.get("acc", "")
	var old_slot: String = wear_slot(legacy) if legacy is String else ""
	var outfit: Dictionary = {}
	for slot: String in WEAR_SLOTS:
		var fallback: Variant = legacy if slot == old_slot and slot != "head" else ""
		var id: Variant = data.get(WEAR_KEYS[slot], fallback)
		outfit[slot] = id if id is String and not wear_entry(slot, id).is_empty() else ""
	return outfit


func _legacy_stock(head: bool) -> Array[Dictionary]:
	var entries: Array[Dictionary] = [
		{"id": "", "name": "Şapkasız" if head else "Aksesuarsız", "price": 0},
	]
	for entry: Dictionary in WEAR:
		if (entry.slot == "head") == head and not entry.get("earned", false) and _wear_ready(entry):
			entries.append(entry)
	return entries


func hat_id() -> String:
	return wear_id("head")


func hat_entry(id: String) -> Dictionary:
	return HATS[0] if id.is_empty() else wear_entry("head", id)


func owns_hat(id: String) -> bool:
	return owns_wear("head", id)


func buy_hat(id: String) -> bool:
	return buy_wear("head", id)


func set_hat(id: String) -> void:
	set_wear("head", id)


## The old single accessory API reads the first occupied body slot.
func acc_id() -> String:
	for slot: String in BODY_WEAR_ORDER:
		var id: String = wear_id(slot)
		if not id.is_empty():
			return id
	return ""


func acc_entry(id: String) -> Dictionary:
	var slot: String = wear_slot(id)
	return ACCS[0] if id.is_empty() else (wear_entry(slot, id) if slot in BODY_WEAR_ORDER else {})


func owns_acc(id: String) -> bool:
	return id.is_empty() or (not acc_entry(id).is_empty() and owns_wear(wear_slot(id), id))


func buy_acc(id: String) -> bool:
	return not acc_entry(id).is_empty() and wear_slot(id) in BODY_WEAR_ORDER and buy_wear(wear_slot(id), id)


func set_acc(id: String) -> void:
	if id.is_empty():
		clear_wear(BODY_WEAR_ORDER)
	elif owns_acc(id):
		set_wear(wear_slot(id), id)


# --- Settings ---

func setting(key: String) -> Variant:
	return save.get(key, SETTING_DEFAULTS.get(key))


func set_setting(key: String, value: Variant) -> void:
	if not SETTING_DEFAULTS.has(key):
		return
	save[key] = _clean_setting(key, value)
	_save()
	apply_settings()


## A value inside the limits of its setting.
func _clean_setting(key: String, value: Variant) -> Variant:
	match key:
		"sensitivity", "pad_sensitivity": return clampf(float(value), 0.4, 2.0)
		"sensitivity_y": return clampf(float(value), 0.5, 1.5)
		"pad_rest": return clampf(float(value), 0.1, 0.4)
		"language": return value if value in I18n.LANGUAGES else ""
		"particles": return clampi(int(value), 0, 1)
		"room_name": return clampi(int(value), -1, 19)
		"button_places": return TouchPlaces.clean(value)
	match typeof(SETTING_DEFAULTS[key]):
		TYPE_BOOL: return bool(value)
		TYPE_INT: return clampi(int(value), 0, 2)
	return clampf(float(value), 0.0, 1.0)


## Puts these settings back to how the game came.
func reset_settings(keys: Array) -> void:
	for key: String in keys:
		if key == "muted":
			save.muted = false
			Sfx.set_muted(false)
		elif SETTING_DEFAULTS.has(key):
			save[key] = _clean_setting(key, SETTING_DEFAULTS[key])
	_save()
	apply_settings()


## Everything that was won, found and bought is gone, also from the backups; the settings stay. The
## world is built again on the title screen.
func erase_progress() -> void:
	erase_save_files()
	for key: String in _fresh:
		if not SETTING_DEFAULTS.has(key) and key not in KEPT:
			save[key] = _fresh[key].duplicate(true) if _fresh[key] is Dictionary or _fresh[key] is Array else _fresh[key]
	if room_active or not room_place.is_empty():
		return_to_title()
	else:
		set_level(save.level)


## Pushes the saved settings into the engine. Levels put their sun in the group "sun".
func apply_settings() -> void:
	var quality: int = clampi(int(save.quality), 0, 2)
	get_tree().root.scaling_3d_scale = QUALITY_SCALE[quality] * _dense_screen_factor()
	for sun in get_tree().get_nodes_in_group("sun"):
		if sun is DirectionalLight3D:
			sun.shadow_enabled = quality > 0 and bool(save.shadows)
	Engine.max_fps = FPS_LIMITS[clampi(int(save.fps_limit), 0, FPS_LIMITS.size() - 1)]
	apply_language()
	Sfx.set_volumes(float(save.music) * float(save.master), float(save.sound) * float(save.master), float(save.ui_sound))
	_apply_speed()
	settings_changed.emit()


## The language on screen, "tr" or "en": the player's choice, otherwise that of the device.
func language() -> String:
	return save.language if save.language in I18n.LANGUAGES else I18n.device_language(device_locale)


## Everything on screen follows by itself or on NOTIFICATION_TRANSLATION_CHANGED.
func apply_language() -> void:
	if TranslationServer.get_locale() != language():
		TranslationServer.set_locale(language())


## Speed of the world now: the setting during play, 1 in every menu.
func play_speed() -> float:
	return GAME_SPEEDS[clampi(int(save.game_speed), 0, GAME_SPEEDS.size() - 1)] if world_playing() else 1.0


## The level clock runs on game time, so it slows down with the world: a slow run needs the same
## clock time for a medal. The time scale is only touched when the speed changes. A hit-stop that
## is running then ends early, see Fx.hit_stop.
func _apply_speed() -> void:
	var speed := play_speed()
	if speed != _speed_set:
		_speed_set = speed
		Engine.time_scale = speed


## Phones with very dense screens (3 or more device pixels per point) would draw the 3D
## picture at nine times the pixel count for little visible gain. The 3D picture is drawn as if
## the screen had 2 device pixels per point; menus and text keep the full sharpness.
func _dense_screen_factor() -> float:
	if not OS.has_feature("web"):
		return 1.0
	var density := DisplayServer.screen_get_scale()
	return clampf(2.0 / density, 0.5, 1.0) if density > 2.0 else 1.0


## The animal that is played. Never a locked one.
func character_id() -> String:
	return save.character


## The animal on show on the title screen; may be a locked one.
func shown_character_id() -> String:
	return save.character if _preview == "" else _preview


## Treasures still missing for an animal, 0 when it can be played.
func character_missing(id: String) -> int:
	return 0 if everything_open else maxi(int(CHARACTER_TREASURES.get(id, 0)) - total_treasures(), 0)


func character_free(id: String) -> bool:
	return character_missing(id) == 0


## The treasures in hand are enough for this animal, whatever everything_open says: what is saved
## as progress (goals, stickers) goes by this.
func character_earned(id: String) -> bool:
	return total_treasures() >= int(CHARACTER_TREASURES.get(id, 0))


## Picks an animal. A locked one is only shown: the choice in the save stays as it was.
func set_character(id: String) -> void:
	for entry in CHARACTERS:
		if entry.id == id:
			if character_free(id):
				_preview = ""
				save.character = id
				_save()
			else:
				_preview = id
			character_changed.emit(id)
			return


## Shows the animal that is played again when a locked one was on show.
func cancel_preview() -> void:
	if _preview != "":
		_preview = ""
		character_changed.emit(save.character)


## Shows the next (step 1) or previous (step -1) animal, locked ones too.
func cycle_character(step: int) -> void:
	var index := 0
	for i in CHARACTERS.size():
		if CHARACTERS[i].id == shown_character_id():
			index = i
	set_character(CHARACTERS[posmod(index + step, CHARACTERS.size())].id)


## Name of an animal (default: the one that is played).
func character_name(id := "") -> String:
	for entry in CHARACTERS:
		if entry.id == (save.character if id == "" else id):
			return tr(entry.name)
	return ""


## The alternate colour name, empty for an animal with only one colour.
static func coat_name(id: String) -> String:
	for entry: Dictionary in CHARACTERS:
		if entry.id == id:
			return entry.get("coat", "")
	return ""


func has_coat(id: String) -> bool:
	return not coat_name(id).is_empty() and save.get("coats", {}).get(id, false) == true


func coat_label(id: String) -> String:
	return tr("Renk: %s") % tr(coat_name(id) if has_coat(id) else "Doğal")


func toggle_coat(id: String) -> void:
	if id != shown_character_id() or not character_free(id) or coat_name(id).is_empty():
		return
	save.coats = save.coats.duplicate()
	if has_coat(id):
		save.coats.erase(id)
	else:
		save.coats[id] = true
	_save()
	character_changed.emit(id)


## A save from before animals had to be unlocked, or an unknown name: back to the first animal.
func _drop_locked_character() -> void:
	if character_name() == "" or not character_free(save.character):
		save.character = CHARACTERS[0].id


## Something that was only worn while everything was open comes off.
func _drop_unowned_wear() -> void:
	for slot: String in WEAR_SLOTS:
		var key: String = WEAR_KEYS[slot]
		if not save[key] is String or not owns_wear(slot, save[key]):
			save[key] = ""


func _set_state(new_state: int) -> void:
	state = new_state
	_apply_speed()
	state_changed.emit(state)


func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"jump": [KEY_SPACE],
		"attack": [KEY_J, KEY_ENTER],
		"roll": [KEY_K, KEY_SHIFT],
		"pause": [KEY_ESCAPE, KEY_P],
	}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for code: int in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)


static func _is_test_run() -> bool:
	for argument in OS.get_cmdline_args():
		if argument.contains("tests/"):
			return true
	return false


## Next to the save: ".bak" is the save before the last one, ".tmp" one being written,
## ".broken" a copy of a save that could not be read.
func _load() -> void:
	var data: Variant = _read_save(SAVE_PATH)
	if data == null:
		if FileAccess.file_exists(SAVE_PATH):
			push_warning("Save cannot be read, trying the backup")
			DirAccess.copy_absolute(SAVE_PATH, SAVE_PATH + ".broken")
		data = _read_save(SAVE_PATH + ".bak")
		if data == null:
			data = _read_save(SAVE_PATH + ".tmp")
			if data == null:
				return
			# The only good copy: keep it before the next save writes over the temporary file.
			DirAccess.copy_absolute(SAVE_PATH + ".tmp", SAVE_PATH + ".bak")
		_unsaved = true  # write a good main file again soon
	_apply_save_data(data)
	_unsaved = _unsaved or data.has("acc")


func _apply_save_data(data: Dictionary) -> void:
	for key: String in _fresh:
		if not data.has(key):
			continue
		# JSON has only one number type, so whole numbers come back as floats.
		var value: Variant = data[key]
		match typeof(save[key]):
			TYPE_INT:
				if value is float or value is int:
					save[key] = int(value)
			TYPE_FLOAT:
				if value is float or value is int:
					save[key] = float(value)
			_:
				if typeof(value) == typeof(save[key]):
					save[key] = value
	var outfit: Dictionary = clean_outfit(data)
	for slot: String in WEAR_SLOTS:
		save[WEAR_KEYS[slot]] = outfit[slot]
	save.erase("acc")
	var coats := {}
	var stored_coats: Variant = data.get("coats")
	if stored_coats is Dictionary:
		for id: Variant in stored_coats:
			if id is String and not coat_name(id).is_empty() and stored_coats[id] is bool and stored_coats[id]:
				coats[id] = true
	save.coats = coats
	for key: String in ["hats", "accs"]:
		var ids: Array = save[key]
		var head: bool = key == "hats"
		save[key] = ids.filter(func(id: Variant) -> bool:
			if not id is String:
				return false
			var entry: Dictionary = wear_catalog_entry(id)
			return not entry.is_empty() and (entry.slot == "head") == head and not entry.get("earned", false))
	for key: String in SETTING_DEFAULTS:
		save[key] = _clean_setting(key, save[key])


## True when `data` is a JSON object holding at least one known save field with the right type.
static func _is_save(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key: String in ["bank", "best_time", "best_friends"]:
		if data.has(key) and (data[key] is int or data[key] is float):
			return true
	if data.get("levels") is Dictionary:
		return true
	for key: String in ["character", "level", "acc"]:
		if data.get(key) is String:
			return true
	return data.get("hats") is Array


## The contents of a save file, or null if it is missing or damaged.
func _read_save(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()  # unlike JSON.parse_string, quiet about damaged text
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not _is_save(json.data):
		return null
	return json.data


## Writes a file and reads it back.
func _write_checked(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(text)
	file.flush()
	var error := file.get_error()
	file.close()
	return stored and error == OK and FileAccess.get_file_as_string(path) == text \
			and _read_save(path) != null


## `by_rename` false is for the web, where the files live in IndexedDB and are copied there after
## a written file is closed: there the backup is copied and the save written in place.
func _write_save(by_rename := not OS.has_feature("web")) -> bool:
	var text := JSON.stringify(save)
	var backup := SAVE_PATH + ".bak"
	# A damaged main file never replaces the backup.
	var main_good := _read_save(SAVE_PATH) != null
	if not main_good and FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(SAVE_PATH, SAVE_PATH + ".broken")
	if not by_rename:
		if main_good and not _write_checked(backup, FileAccess.get_file_as_string(SAVE_PATH)):
			return false
		return _write_checked(SAVE_PATH, text)
	var temp := SAVE_PATH + ".tmp"
	if not _write_checked(temp, text):
		return false
	if main_good and DirAccess.rename_absolute(SAVE_PATH, backup) != OK:
		return false
	return DirAccess.rename_absolute(temp, SAVE_PATH) == OK


## For a "reset progress": removes every copy, so that old progress cannot come back.
func erase_save_files() -> void:
	_unsaved = false
	for suffix: String in ["", ".bak", ".tmp", ".broken"]:
		if FileAccess.file_exists(SAVE_PATH + suffix):
			DirAccess.remove_absolute(SAVE_PATH + suffix)
	ghost.erase_files()


func _save_if_changed() -> void:
	if _unsaved:
		_save()


func _notification(what: int) -> void:
	# The page or app is going to the background or closing: keep what was collected.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_if_changed()
		# On a phone a call or another app takes the screen: wait in the pause menu.
		if not room_active and what != NOTIFICATION_WM_CLOSE_REQUEST and state == State.PLAYING \
				and (OS.has_feature("web") or OS.has_feature("mobile")):
			set_paused(true)


func _save() -> void:
	_saved_at = Time.get_ticks_msec()
	_unsaved = not _write_save()
	if _unsaved:
		push_warning("Save could not be written, will try again")
