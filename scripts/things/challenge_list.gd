extends RefCounted
## The challenges of all levels: small optional games that start at a post beside the way
## (things/challenges.gd runs them), and what the save remembers of them.
##
## The save keeps only the best time of every challenge that was won:
## Game.save.challenges = {level id: {challenge id: seconds}}. The medal follows from the times below.

## Coins for winning a challenge for the first time, and for each medal step gained on later wins.
const REWARD := 20
const MEDAL_REWARD := 10
const MEDAL_NAMES: Array[String] = ["", "Bronz", "Gümüş", "Altın"]

## id: never changes, it is in the save. name, goal: texts on the screen.
## post: foot of the post; face: the point its face looks at.
## times: gold, silver, bronze in seconds. The bronze time is also the end of the challenge.
## The bot (tests/challenge_bots.gd) needs about 85 % of the gold time.
## marks: where the stars are, every y is the ground (or the platform) below one; the numbers
##   in `lift` raise them. look: star, ring, drum, balloon or fly (what is drawn).
## order: the marks have to be taken one after the other, otherwise all of them count at once.
## act: "" = touch, "roll" = roll into it, "stomp" = jump on it.
## floor: "" = any; "ice" = only ice, "soft" = only clouds and bounce caps once the first mark is taken.
##   Touching other ground brings all marks back; the clock runs on.
## lit: which marks need lit lanterns (true) or dark ones (false).
## circle: every mark goes round this point: centre, seconds for one turn.
## drops, need: stars fall on these places, `at_once` of them at a time; so many have to be caught.
## chase: {"head": seconds before it starts moving, "look": "tide"|"stone", "from": where it waits, behind the
## player at the post}; it follows from -> marks and reaches the last mark at the bronze time.
const LIST := {
	"meadow": [
		{"id": "trail", "name": "Yıldız turu", "goal": "Yıldızları sırayla topla", "look": "star", "order": true,
			"post": Vector3(4.6, 0, 5.0), "face": Vector3(0, 0, 8), "times": [9.0, 16.0, 35.0],
			"marks": [Vector3(0.5, 0, 2.5), Vector3(-3.6, 0, 0.6), Vector3(-2.4, 0, -6.4), Vector3(3.2, 0, -7.0), Vector3(4.4, 0, -2.4), Vector3(-1.0, 0, -2.0), Vector3(-4.6, 0, 6.0), Vector3(-2.0, 0, 10.0), Vector3(3.4, 0, 10.0), Vector3(1.6, 0, 5.4)],
			"lift": [0, 0, 1.3, 0, 1.3, 0, 0, 1.3, 0, 0]},
		{"id": "drums", "name": "Davul yuvarla", "goal": "Davullara yuvarlanarak çarp", "look": "drum", "act": "roll",
			"post": Vector3(32.4, 12.6, -150.6), "face": Vector3(34.4, 12.6, -152.2), "times": [5.0, 10.0, 30.0],
			"marks": [Vector3(35.0, 12.6, -150.2), Vector3(38.6, 12.6, -151.4), Vector3(42.2, 12.6, -153.2), Vector3(39.0, 12.6, -154.4), Vector3(34.6, 12.6, -153.8), Vector3(31.8, 12.6, -153.6), Vector3(42.6, 12.6, -149.8), Vector3(38.8, 12.6, -148.2), Vector3(36.6, 12.6, -155.4), Vector3(40.6, 12.6, -156.0)]},
		{"id": "rain", "name": "Yıldız yağmuru", "goal": "Düşen 12 yıldızı yakala", "look": "star", "need": 12, "at_once": 3,
			"post": Vector3(5.8, 2.4, -85.0), "face": Vector3(0, 2.4, -84), "times": [9.5, 18.0, 40.0],
			"drops": [Vector3(1.5, 2.4, -86), Vector3(3.4, 2.4, -89), Vector3(-1.6, 2.4, -85.4), Vector3(0.4, 2.4, -89.6), Vector3(4.0, 2.4, -86.4), Vector3(-2.6, 2.4, -88.4), Vector3(1.0, 2.4, -84.0)]},
	],
	"snow": [
		{"id": "ice", "name": "Buz dansı", "goal": "Buzdan inmeden topla", "look": "star", "floor": "ice", "order": true,
			"post": Vector3(5.9, 0, -4.8), "face": Vector3(3, 0, 1), "times": [9.5, 18.0, 40.0],
			"marks": [Vector3(3.2, 0.06, -3), Vector3(-1.6, 0.06, -5.8), Vector3(-1.6, 0.06, -0.2), Vector3(1.6, 0.06, -5.8), Vector3(-3.2, 0.06, -3), Vector3(1.6, 0.06, -0.2), Vector3(0, 0.06, -3), Vector3(-1.6, 0.06, -5.8)]},
		{"id": "wind", "name": "Rüzgâr yolu", "goal": "Rüzgârla tepeye çık", "look": "ring", "order": true,
			"post": Vector3(-44.2, 4.2, -78.4), "face": Vector3(-46.2, 4.2, -77.4), "times": [4.5, 9.0, 30.0],
			"marks": [Vector3(-47, 4.2, -80), Vector3(-47, 7.2, -80), Vector3(-47, 10.6, -80), Vector3(-47, 10.4, -84.8), Vector3(-50, 10.4, -88), Vector3(-50.6, 10.4, -91.0), Vector3(-47.6, 10.4, -93.4), Vector3(-46.8, 10.4, -88.6)]},
	],
	"forest": [
		{"id": "caps", "name": "Mantar sıçraması", "goal": "Yere değmeden topla", "look": "star", "floor": "soft",
			"post": Vector3(4.2, 0, -6.4), "face": Vector3(1, 0, -2), "times": [5.5, 12.0, 40.0],
			"marks": [Vector3(0, 5.0, -8.8), Vector3(2.3, 3.4, -8.8), Vector3(-2.3, 3.4, -8.8), Vector3(0, 3.4, -6.5), Vector3(0, 3.4, -11.1), Vector3(1.7, 4.4, -7.1), Vector3(-1.7, 4.4, -10.5)]},
		{"id": "balloons", "name": "Balon zinciri", "goal": "Yere değmeden balonlara bas", "look": "balloon", "act": "stomp", "floor": "soft", "order": true,
			"post": Vector3(-0.6, 15.6, -76.6), "face": Vector3(-4, 15.6, -78), "times": [6.0, 13.0, 45.0],
			"marks": [Vector3(0.6, 15.6, -79.6), Vector3(1.2, 15.6, -83.0), Vector3(0.0, 15.6, -86.4), Vector3(-3.2, 15.6, -87.6), Vector3(-6.4, 15.6, -86.0), Vector3(-8.6, 15.6, -83.2), Vector3(-7.6, 15.6, -79.8)]},
	],
	"desert": [
		{"id": "door", "name": "Güneş kapısı", "goal": "Kapıdan geç ve geri dön", "look": "ring", "order": true,
			"post": Vector3(5.5, 0, 0.75), "face": Vector3(4.3, 0, -0.9), "times": [4.5, 9.0, 30.0],
			"marks": [Vector3(3.2, 0, 0.5), Vector3(0, 0, -4.2), Vector3(0, 0, -9), Vector3(0, 0, -4.2), Vector3(-4.4, 0, 0.4), Vector3(-1.2, 0, 3.6)]},
		{"id": "stones", "name": "Taşlardan kaç", "goal": "Yuvarlanan taşlara değme", "look": "star", "order": true,
			"post": Vector3(31.2, 7, -65.8), "face": Vector3(36, 7, -64), "times": [5.5, 12.0, 40.0],
			"marks": [Vector3(35.4, 7, -66), Vector3(35.4, 7, -70.8), Vector3(35.0, 7, -75.4), Vector3(38.6, 7, -75.4), Vector3(38.6, 7, -70.8), Vector3(38.2, 7, -66)]},
	],
	"sky": [
		{"id": "tower", "name": "Yüksek uçuş", "goal": "Halkalardan kuleye uç", "look": "ring", "order": true,
			"post": Vector3(-3.4, 5, -41.6), "face": Vector3(-2, 5, -37), "times": [5.5, 12.0, 40.0],
			"marks": [Vector3(-6.4, 6.1, -43.6), Vector3(-6.4, 9.0, -43.8), Vector3(-6.4, 12.5, -47.2), Vector3(-2.0, 5, -44.6), Vector3(-6.4, 6.1, -43.6), Vector3(-6.4, 10.0, -43.8), Vector3(-6.4, 12.5, -47.2)]},
		{"id": "clouds", "name": "Bulut koşusu", "goal": "Buluttan inmeden karşıya geç", "look": "ring", "order": true, "floor": "soft",
			"post": Vector3(8.6, 5, -41.6), "face": Vector3(6, 5, -44), "times": [8.0, 16.0, 50.0],
			"marks": [Vector3(15.2, 5.2, -44), Vector3(18.4, 8.4, -45), Vector3(21.4, 6.4, -46), Vector3(24.6, 9.6, -45), Vector3(27.6, 7.6, -44), Vector3(31.0, 10.6, -44), Vector3(35.4, 9.0, -44)]},
	],
	"palm": [
		{"id": "beach_loop", "name": "Kumsal turu", "goal": "Yıldızları sırayla topla", "look": "star", "order": true,
			"post": Vector3(6, 0, 11), "face": Vector3(6, 0, 8), "times": [6.2, 14.0, 42.0],
			"marks": [Vector3(4, 0, 7), Vector3(5, 0, 1), Vector3(0, 0, -2), Vector3(-4, 0, 0), Vector3(-4, 0, 8), Vector3(-2, 0, 12), Vector3(4, 0, 11)]},
		{"id": "grass_loop", "name": "Çimen çemberi", "goal": "Yıldızları sırayla topla", "look": "ring", "order": true,
			"post": Vector3(14, 4, -99), "face": Vector3(14, 4, -96), "times": [8.0, 17.0, 42.0],
			"marks": [Vector3(11, 4, -93), Vector3(8, 4, -86), Vector3(13, 4, -80), Vector3(19, 4, -82), Vector3(21, 4, -90), Vector3(19, 4, -98), Vector3(14, 4, -100)]},
		{"id": "tide_run", "name": "Dalgadan kaç", "goal": "Dalga yetişmeden yıldızları topla", "look": "star", "order": true,
			"chase": {"head": 3.0, "look": "tide", "from": Vector3(4.0, 0, 12.0)},
			"post": Vector3(3.6, 0, 9.8), "face": Vector3(0.0, 0, 9.8), "times": [6.0, 14.0, 21.0],
			"marks": [Vector3(-2.0, 0, 9.8), Vector3(-3.8, 0, 7.0), Vector3(-2.4, 0, 1.5), Vector3(1.2, 0, -2.6), Vector3(4.5, 0, 2.2), Vector3(9.5, 0, 3.0), Vector3(15.5, 0, 3.0)]},
	],
	"cave": [
		{"id": "crystal_circuit", "name": "Kristal turu", "goal": "Yıldızları sırayla topla", "look": "star", "order": true,
			"post": Vector3(7.6, 0, 6.4), "face": Vector3(7.6, 0, 9.4), "times": [7.7, 16.0, 42.0],
			"marks": [Vector3(3, 0, 7), Vector3(-2, 0, 10), Vector3(-6.5, 0, 6), Vector3(-3, 0, 0), Vector3(2, 0, 2), Vector3(7, 0, 0), Vector3(8, 0, 8), Vector3(3, 0, 7)]},
		{"id": "cave_loop", "name": "Mağara çemberi", "goal": "Yıldızları sırayla topla", "look": "ring", "order": true,
			"post": Vector3(-8, 1, -90), "face": Vector3(-8, 1, -88), "times": [7.1, 15.0, 42.0],
			"marks": [Vector3(-5, 1, -87), Vector3(0, 1, -90), Vector3(6, 1, -89), Vector3(11, 1, -87), Vector3(9, 1, -83), Vector3(3, 1, -83), Vector3(-2, 1, -85), Vector3(-8, 1, -87)]},
		{"id": "stone_run", "name": "Taştan kaç", "goal": "Taş yetişmeden yıldızları topla", "look": "star", "order": true,
			"chase": {"head": 3.0, "look": "stone", "from": Vector3(3.0, 0, 12.4)},
			"post": Vector3(3.6, 0, 10.5), "face": Vector3(2.8, 0, 7.5), "times": [7.8, 16.0, 26.0],
			"marks": [Vector3(2.0, 0, 5.5), Vector3(0.5, 0, 0.0), Vector3(0.0, 0, -6.5), Vector3(0.0, 0, -13.0), Vector3(0.0, 0, -19.5), Vector3(0.0, 0, -26.5), Vector3(3.5, 0, -33.0)]},
	],
	"lantern": [
		{"id": "switch", "name": "Yak söndür", "goal": "Fenere vurup yıldızı uyandır", "look": "star", "order": true,
			"post": Vector3(5.4, 0, -2.4), "face": Vector3(3, 0, 2), "times": [8.5, 18.0, 50.0],
			"marks": [Vector3(-4.6, 1.1, -2.4), Vector3(0, 1.7, -5.6), Vector3(0.8, 0, 4.2), Vector3(0, 0, -3.4)],
			"lit": [true, false, true, false]},
		{"id": "flies", "name": "Ateşböcekleri", "goal": "Dönen ateşböceklerini yakala", "look": "fly",
			"post": Vector3(61.4, 15.4, -87.6), "face": Vector3(57.2, 15.4, -90.4), "times": [5.5, 12.0, 40.0],
			"circle": [Vector3(57.2, 15.4, -90.4), 8.0],
			"marks": [Vector3(60.4, 15.4, -90.4), Vector3(60.6, 15.4, -87.0), Vector3(57.2, 15.4, -87.2), Vector3(53.8, 15.4, -87.0), Vector3(54.0, 15.4, -90.4), Vector3(53.8, 15.4, -93.8), Vector3(57.2, 15.4, -93.6), Vector3(60.6, 15.4, -93.8)],
			"lift": [0, 1.3, 0, 1.3, 0, 1.3, 0, 1.3]},
	],
}


static func of(level: String) -> Array:
	return LIST.get(level, [])


## Best time of a challenge, 0 when it was never won. An old or damaged save counts as never won.
static func best(level: String, id: String) -> float:
	var all: Variant = Game.save.get("challenges")
	var one: Variant = all.get(level) if all is Dictionary else null
	var value: Variant = one.get(id) if one is Dictionary else null
	if (value is float or value is int) and is_finite(value) and value > 0.0:
		return float(value)
	return 0.0


## 3 gold, 2 silver, 1 bronze, 0 none.
static func medal_for(entry: Dictionary, time: float) -> int:
	if time <= 0.0:
		return 0
	for i in 3:
		if time <= entry.times[i]:
			return 3 - i
	return 1


static func medal(level: String, entry: Dictionary) -> int:
	return medal_for(entry, best(level, entry.id))


## Medals of a level in the order of its posts.
static func medals(level: String) -> Array[int]:
	var found: Array[int] = []
	for entry: Dictionary in of(level):
		found.append(medal(level, entry))
	return found


static func won(level: String) -> int:
	return medals(level).filter(func(one: int) -> bool: return one > 0).size()


## Notes a win. True when it is the first one.
static func note(level: String, id: String, time: float) -> bool:
	var before := best(level, id)
	if before > 0.0 and before <= time:
		return false
	# New dictionaries, so a copy of the save taken earlier stays as it was.
	var stored: Variant = Game.save.get("challenges")
	var all: Dictionary = stored.duplicate() if stored is Dictionary else {}
	var own: Dictionary = all[level].duplicate() if all.get(level) is Dictionary else {}
	own[id] = snappedf(time, 0.01)
	all[level] = own
	Game.save.challenges = all
	return before <= 0.0
