extends "res://tests/z_close_save.gd"

const Brave := preload("res://scripts/brave.gd")
const Player := preload("res://scripts/player.gd")
const MeadowBot := preload("res://tests/b_run.gd")
const SnowBot := preload("res://tests/l_snow_run.gd")
const ForestBot := preload("res://tests/f_forest_run.gd")
const DesertBot := preload("res://tests/d_desert_run.gd")
const SkyBot := preload("res://tests/g_sky_run.gd")
const LanternBot := preload("res://tests/o_lantern_run.gd")
const CaveBot := preload("res://tests/cave_run.gd")
const PalmBot := preload("res://tests/palm_run.gd")

# Reuse the real input routes without their normal-mode setup or verdict.
class Meadow extends MeadowBot:
	func _ready() -> void:
		pass

class Snow extends SnowBot:
	func _ready() -> void:
		pass

class Forest extends ForestBot:
	func _ready() -> void:
		pass

class Desert extends DesertBot:
	func _ready() -> void:
		pass

class SkyRoute extends SkyBot:
	func _ready() -> void:
		pass

class Lantern extends LanternBot:
	func _ready() -> void:
		pass

class Cave extends CaveBot:
	func _ready() -> void:
		pass

class Palm extends PalmBot:
	func _ready() -> void:
		pass

const ROUTES := {"meadow": Meadow, "snow": Snow, "forest": Forest, "desert": Desert, "sky": SkyRoute, "lantern": Lantern, "cave": Cave, "palm": Palm}

func exercise() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0] if not args.is_empty() else "meadow"
	if not ROUTES.has(id):
		check(false, "unknown route " + id)
		return
	Game.save.level = id
	Game.in_hub = false
	Game.brave = true
	Game.reset_run()
	var bot: Node3D = ROUTES[id].new()
	add_child(bot)
	var entry := Game.level_entry(id)
	var level: Node3D = load(entry.script).new()
	bot._level = level
	bot.add_child(level)
	var player := Player.new()
	bot._p = player
	player.transform = Game.checkpoint
	bot.add_child(player)
	Game.respawn_requested.connect(func(_where: Transform3D) -> void: bot._respawns += 1)
	if bot.has_method("_on_hearts"):
		bot._log_hearts = Game.hearts
		Game.hearts_changed.connect(bot._on_hearts)
	await bot._ticks(20)
	Game.start_level()
	check(Game.max_hearts == 2, id + " brave hearts")
	if bot.has_method("_main_way"):
		var arrived: bool = await bot._main_way()
		check(arrived, id + " route traversed")
	else:
		await bot._main_run()
	check(bot._fails == 0 and Game.state == Game.State.WON and Brave.record(id).done, id + " brave finish")
	check(Game.time > 0 and is_equal_approx(Brave.record(id).best_time, Game.time), id + " brave time")
	check(not Game.level_record(id).done, id + " normal record stays separate")
	bot._release()
	bot.free()
