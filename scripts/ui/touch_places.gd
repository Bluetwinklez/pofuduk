extends RefCounted
## Where the player has put the touch buttons and the resting stick (setting "button_places"): for
## each moved one how far it is from its usual place, in units of a normal button size and for the
## right-handed layout. The usual place hangs on a corner of the safe area, so the same numbers fit
## every screen, both hands and all button sizes. Everything here works on circles:
## key -> middle, key -> radius.

const KEYS: Array[String] = ["jump", "attack", "roll", "stick"]
const FARTHEST := 2000.0
## Nearest that an edge of a circle comes to the sides, the top (counters, pause button) and the end
## of the room, and to another circle.
const SIDE := 54.0
const TOP := 124.0
const END := 12.0
const GAP := 10.0
const PASSES := 24


## Only what is usable of a saved value.
static func clean(value: Variant) -> Dictionary:
	var out := {}
	if not value is Dictionary:
		return out
	for key in KEYS:
		var entry: Variant = value.get(key)
		if not entry is Array or entry.size() != 2:
			continue
		if entry.any(func(part: Variant) -> bool: return not (part is float or part is int) or not is_finite(part)):
			continue
		var off := Vector2(entry[0], entry[1]).clampf(-FARTHEST, FARTHEST)
		if off.length() > 0.5:
			out[key] = [snappedf(off.x, 0.1), snappedf(off.y, 0.1)]
	return out


## Middle of a circle, moved into the room. The stick stays in its half of the screen: only there a
## finger can take it.
static func inside(key: String, at: Vector2, radius: float, room: Vector2) -> Vector2:
	var right := room.x * 0.5 - 10.0 - radius if key == "stick" else room.x - SIDE - radius
	return Vector2(clampf(at.x, SIDE + radius, maxf(right, SIDE + radius)),
			clampf(at.y, TOP + radius, maxf(room.y - END - radius, TOP + radius)))


## The circles inside the room and apart from one another; {} when there is no way. With `moved` only
## that one gives way.
static func settle(spots: Dictionary, radii: Dictionary, room: Vector2, moved := "") -> Dictionary:
	var out := spots.duplicate()
	for key: String in out:
		if moved == "" or key == moved:
			out[key] = inside(key, out[key], radii[key], room)
	for turn in PASSES:
		var clear := true
		for i in KEYS.size():
			for j in range(i + 1, KEYS.size()):
				var keep := KEYS[i]
				var give := KEYS[j]
				if keep == moved:
					keep = give
					give = moved
				var away: Vector2 = out[give] - out[keep]
				var need: float = radii[give] + radii[keep] + GAP
				if away.length() >= need - 0.01:
					continue
				clear = false
				if moved != "" and give != moved:
					continue
				# A little to the side as well, or two could stay behind one another at an edge.
				var way := away.normalized() if away.length() > 1.0 else Vector2.LEFT
				out[give] = inside(give, out[keep] + way.rotated(0.12 * turn) * need, radii[give], room)
		if clear:
			return out
	return {}
