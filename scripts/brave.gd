extends RefCounted
## Rules only: the same level, two hearts, its own finish and time. No challenge or normal medal.
## The forest keeps every warning and dizzy window; only movement is a little faster there.
## What is picked up in a brave run: coins go into the wallet as in every run; freed friends count
## for this run only; hidden treasures that were not found yet stay away until a normal run, so
## nothing is lost. Stars, medals, times, the ghost, goals and level_coins do not notice the run.

const REWARD := 60


static func available(id: String) -> bool:
	return Game._level_exists(id) and (Game.everything_open or (Game.level_unlocked(id) and Game.level_record(id).done))


static func record(id: String) -> Dictionary:
	var all: Variant = Game.save.get("brave")
	var value: Variant = all.get(id) if all is Dictionary else null
	if value is Dictionary and value.get("done") is bool and value.done:
		var best: Variant = value.get("best_time")
		if (best is float or best is int) and is_finite(best) and best > 0.0:
			return {"done": true, "best_time": float(best)}
	return {"done": false, "best_time": 0.0}


static func finish() -> void:
	var id: String = Game.save.level
	var before := record(id)
	var best: float = Game.time if not before.done else minf(before.best_time, Game.time)
	var all: Variant = Game.save.get("brave")
	var records: Dictionary = all.duplicate(true) if all is Dictionary else {}
	records[id] = {"done": true, "best_time": best}
	Game.save.brave = records
	if not before.done:
		Game.reward_coins(REWARD)
	else:
		Game._save()
	Game._set_state(Game.State.WON)
	Game.level_completed.emit({
		"brave": true, "time": Game.time, "coins": Game.coins + (0 if before.done else REWARD),
		"friends": Game.friends_rescued, "friends_total": Game.friends_total,
		"medal": 0, "best_time": best, "new_best": false,
		"stars": 0, "stars_best": 0, "new_stars": 0,
	})
