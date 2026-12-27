extends RefCounted

const PRESET_COUNT := 3
const TRAILS := {"": "Yok", "leaves": "Yapraklar", "stars": "Yıldızlar", "bubbles": "Baloncuklar",
	"snow": "Kar Taneleri", "petals": "Taç Yapraklar", "sparks": "Kıvılcımlar"}
const TREATS := {
	"balloons": {"name": "Meydan Balonları", "price": 60},
	"lanterns": {"name": "Fener Dizisi", "price": 80},
	"music_box": {"name": "Müzik Kutusu", "price": 100},
	"flowers": {"name": "Çiçek Tarhları", "price": 50},
}
## Coordinated looks. Each column follows Game.WEAR_SLOTS.
const LOOKS: Array[Array] = [
	["explorer", "aviator", "bandana", "backpack"],
	["flowers", "heartglasses", "garland", "butterfly"],
	["stars", "starglasses", "pearls", "starcape"],
	["sailor", "divemask", "stripes", "kite"],
	["party", "partymask", "ruffle", "balloons"],
	["beanie", "roundglasses", "scarf", "basket"],
	["tophat", "moustache", "bowtie", "cape"],
	["pirate", "eyepatch", "bandana", "cape"],
	["plant", "roundglasses", "leaves", "beewings"],
	["forest_hood", "", "trail_wrap", "forest_pack"],
	["explorer", "", "survey_tie", "survey_satchel"],
	["work_helmet", "", "signal_collar", "tool_pack"],
	["beanie", "aviator", "ridge_collar", "ridge_pack"],
	["rune_hood", "", "star_pendant", "scroll_pack"],
]


static func presets(value: Variant) -> Array:
	var slots: Array = [{}, {}, {}]
	if value is Array:
		for i: int in mini(value.size(), PRESET_COUNT):
			var item: Variant = value[i]
			if not item is Dictionary or not item.get("animal") is String or item.animal.is_empty() or Game.character_name(item.animal).is_empty():
				continue
			var outfit: Dictionary = {"animal": item.animal}
			for slot: String in Game.WEAR_SLOTS:
				var id: Variant = item.get(slot, "")
				# Keep known pieces even when their model is absent in this build.
				outfit[slot] = id if id is String and Game.wear_slot(id) == slot else ""
			slots[i] = outfit
	return slots


static func save_preset(index: int, clear := false) -> void:
	if index < 0 or index >= PRESET_COUNT:
		return
	var slots: Array = presets(Game.save.outfit_presets)
	slots[index] = {} if clear else Game.worn()
	if not clear:
		slots[index].animal = Game.character_id()
	Game.save.outfit_presets = slots
	Game._save()


static func can_wear(outfit: Dictionary) -> bool:
	if outfit.is_empty() or not Game.character_free(outfit.animal):
		return false
	for slot: String in Game.WEAR_SLOTS:
		if not Game.owns_wear(slot, outfit[slot]):
			return false
	return true


static func wear_preset(index: int) -> bool:
	if index < 0 or index >= PRESET_COUNT:
		return false
	var outfit: Dictionary = presets(Game.save.outfit_presets)[index]
	return can_wear(outfit) and Game.apply_outfit(outfit.animal, outfit)


static func surprise() -> bool:
	var now: Dictionary = Game.worn()
	var choices: Array[Dictionary] = []
	for look: Array in LOOKS:
		var outfit: Dictionary = {}
		for i: int in Game.WEAR_SLOTS.size():
			var slot: String = Game.WEAR_SLOTS[i]
			outfit[slot] = look[i] if Game.owns_wear(slot, look[i]) else ""
		if outfit != now and outfit.values().any(func(id: String) -> bool: return not id.is_empty()):
			choices.append(outfit)
	if choices.is_empty():
		# With a small collection, a single available piece or the plain look can be the match.
		for slot: String in Game.WEAR_SLOTS:
			for entry: Dictionary in Game.wear_list(slot):
				if now[slot] != entry.id and Game.owns_wear(slot, entry.id):
					var outfit: Dictionary = now.duplicate()
					outfit[slot] = entry.id
					choices.append(outfit)
	if choices.is_empty():
		return false
	var chosen: Dictionary = choices.pick_random()
	return Game.apply_outfit(Game.character_id(), chosen)


static func trail_id() -> String:
	var id: String = Game.save.trail
	return id if TRAILS.has(id) else ""


static func set_trail(id: String) -> void:
	if TRAILS.has(id) and trail_id() != id:
		Game.save.trail = id
		Game._save()
		Game.trail_changed.emit()


static func treat_states(value: Variant) -> Dictionary:
	var states: Dictionary = {}
	if value is Dictionary:
		for id: String in TREATS:
			var state: Variant = value.get(id)
			if state is Dictionary and state.get("on") is bool and state.get("bought") is bool:
				states[id] = {"on": state.on, "bought": state.bought}
	return states


static func owns_treat(id: String) -> bool:
	var state: Variant = Game.save.village_treats.get(id)
	return state is Dictionary and state.get("bought") == true


static func treat_on(id: String) -> bool:
	var state: Variant = Game.save.village_treats.get(id)
	return state is Dictionary and state.get("on") == true and (Game.everything_open or owns_treat(id))


static func toggle_treat(id: String) -> bool:
	if not TREATS.has(id):
		return false
	var states: Dictionary = treat_states(Game.save.village_treats)
	var owned := owns_treat(id)
	var cost: int = 0 if Game.everything_open or owned else TREATS[id].price
	if Game.bank() < cost:
		return false
	states[id] = {"on": not treat_on(id), "bought": owned or cost > 0}
	Game.save.village_treats = states
	Game.save.bank -= cost
	Game._save()
	if cost > 0:
		Game.bank_changed.emit(Game.bank())
	Game.village_treats_changed.emit()
	return true
