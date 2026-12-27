extends RefCounted
## The short dances of the animals. How they move is in dance_pose.gd, their little pictures in
## ui/dance_icon.gd. Two are free, the others come from full pages of the sticker album.

## `seconds`: how long it lasts. `stills`: the best moments, for the photo mode. `mood`: the face.
const LIST: Array[Dictionary] = [
	{"id": "wave", "name": "El salla", "seconds": 2.8, "stills": [0.8, 1.1], "mood": &"happy", "free": true},
	{"id": "hop", "name": "Zıp zıp", "seconds": 3.4, "stills": [0.72, 1.1], "mood": &"happy", "free": true},
	{"id": "twirl", "name": "Fırıl fırıl", "seconds": 2.8, "stills": [0.62, 2.1], "mood": &"happy", "free": false},
	{"id": "sit", "name": "Otur dinlen", "seconds": 14.0, "stills": [2.0, 5.4], "mood": &"", "free": false},
	{"id": "wiggle", "name": "Göbek dansı", "seconds": 3.6, "stills": [1.12, 1.57], "mood": &"happy", "free": false},
	{"id": "cheer", "name": "Yaşasın!", "seconds": 3.0, "stills": [0.72, 1.12], "mood": &"happy", "free": false},
]


static func entry(id: String) -> Dictionary:
	for one in LIST:
		if one.id == id:
			return one
	return {}


## The player may do this dance.
static func owned(id: String) -> bool:
	var one := entry(id)
	return not one.is_empty() and (one.free or Game.everything_open or (Game.album != null and Game.album.has_reward("dance", id)))
