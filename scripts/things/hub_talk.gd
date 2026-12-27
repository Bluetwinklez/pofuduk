extends RefCounted
## What the villagers say. Hints come from the save: the next thing that is not done yet.

const MEDALS: Array[String] = ["", "bronz", "gümüş", "altın"]
## Said once the level of the villager is finished: its monument stands in the village.
const HOME := {
	"meadow": "Kafesten çıkardığın için sağ ol! Bayrağımızı gördün mü?",
	"snow": "Kar fenerimiz ne güzel parlıyor! Burada hiç üşümüyorum.",
	"forest": "Mantar lambamız geceleri de yanıyor. Kendimi evde gibi hissediyorum!",
	"desert": "Güneş taşımızı kapının yanına diktik. Parıl parıl!",
	"sky": "Bulut sancağımız rüzgârda dalgalanıyor. Yukarıdan geldim ben!",
	"cave": "Mağaradan getirdiğimiz kristaller geceleri meydanı renklendiriyor.",
	"palm": "Adadaki sıcak buhar bizi bulutlara kadar kaldırdı!",
	"lantern": "Kapının yanına vadimizden bir fener astık. Artık gece hiç karanlık değil!",
}
const THANKS := "Beni kafesten kurtardığın için çok sağ ol!"


## Two or three hints, the most urgent first. Never empty.
static func hints() -> Array[String]:
	var out: Array[String] = []
	for line: String in [_next_level(), _friends(), _treasure(), _medal(), _goals()]:
		if line != "" and out.size() < 3:
			out.append(line)
	if out.size() < 3 and Game.all_levels_done():
		out.append(Game.tr("Bütün adaları dolaştın! Köyümüz artık bayram yeri gibi."))
	if out.is_empty():
		out.append(Game.tr("Köyümüze hoş geldin!"))
	return out


## Lines of a freed friend from this level: thanks, then a hint, another one for every villager.
static func lines_of(level: String, number: int) -> Array[String]:
	var all := hints()
	return [Game.tr(HOME[level] if Game.level_record(level).done and HOME.has(level) else THANKS), all[number % all.size()]]


static func _next_level() -> String:
	for entry in Game.LEVELS:
		if Game.level_unlocked(entry.id) and not Game.level_record(entry.id).done:
			return Game.tr("Sıradaki durak: %s! Kapısının önündeki halkada biraz bekle.") % Game.level_name(entry.id)
	return ""


## Levels that were finished without all friends come first.
static func _friends() -> String:
	for entry in Game.LEVELS:
		var record := Game.level_record(entry.id)
		if record.done and int(record.stars) & Game.STAR_FRIENDS == 0:
			return Game.tr("%s bölümünde hâlâ kafeste dostlarımız var. Hepsini tek koşuda bulabilir misin?") % Game.level_name(entry.id)
	return ""


static func _treasure() -> String:
	for entry in Game.LEVELS:
		var left: int = Game.TREASURES_PER_LEVEL - Game.level_treasures(entry.id)
		if left == 1:
			return Game.tr("Bir hazine hâlâ %s bölümünde saklı!") % Game.level_name(entry.id)
		if left > 1:
			return Game.tr("%s bölümünde %d gizli hazine varmış. Köşelere iyi bak!") % [Game.level_name(entry.id), left]
	return ""


static func _medal() -> String:
	for entry in Game.LEVELS:
		var record := Game.level_record(entry.id)
		if record.done and record.medal < 3:
			return Game.tr("%s: biraz daha hızlı koşarsan %s madalya senin!") % [Game.level_name(entry.id), Game.tr(MEDALS[record.medal + 1])]
	return ""


static func _goals() -> String:
	return Game.tr("Panoda %d hedef asılı. Bitirene altın var!") % Game.goals.active().size() if not Game.goals.active().is_empty() else ""
