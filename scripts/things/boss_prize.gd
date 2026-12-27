extends RefCounted
## What the save remembers of the bosses at the end of the snow and the sky level: who became a
## friend. The first time pays COINS once.
## Game.save.bosses = {level id: true}. Anything else, from an old or damaged save, counts as not yet.

const COINS := 40
const LEVELS: Array[String] = ["snow", "sky"]


static func has(level: String) -> bool:
	if level not in LEVELS:
		return false
	var all: Variant = Game.save.get("bosses")
	var one: Variant = all.get(level) if all is Dictionary else null
	return one is bool and one


## Notes a win and pays for it. True when it is the first one.
static func win(level: String) -> bool:
	if Game.brave or level not in LEVELS or has(level):
		return false
	var all := {}
	for id in LEVELS:
		if id == level or has(id):
			all[id] = true
	Game.save.bosses = all
	Game.reward_coins(COINS)
	return true
