extends RefCounted
## Keep the order stable. Only the two indices travel across the network.

const ADJECTIVES: Array[String] = [
	"Neşeli", "Meraklı", "Uykucu", "Pofuduk", "Minik", "Cesur", "Tatlı", "Şen",
	"Çevik", "Sakin", "Oyuncu", "Zıpır", "Parlak", "Sevimli", "Benekli", "Çizgili",
	"Pırıltılı", "Yumuşak", "Kıvırcık", "Gülümseyen",
]
const ANIMALS: Array[String] = ["Civciv", "Kedi", "Tavşan", "Kurbağa", "Tilki", "Penguen"]
const ANIMAL_IDS: Array[String] = ["chick", "cat", "rabbit", "frog", "fox", "penguin"]


static func roll() -> Vector2i:
	return Vector2i(randi_range(0, ADJECTIVES.size() - 1), randi_range(0, ANIMALS.size() - 1))


static func display(adj: int, animal: int, translate: Callable = Callable()) -> String:
	if adj < 0 or adj >= ADJECTIVES.size() or animal < 0 or animal >= ANIMALS.size():
		return ""
	var first: String = ADJECTIVES[adj]
	var last: String = ANIMALS[animal]
	if translate.is_valid():
		first = translate.call(first)
		last = translate.call(last)
	return first + " " + last


static func animal_id(animal: int) -> String:
	return ANIMAL_IDS[animal] if animal >= 0 and animal < ANIMAL_IDS.size() else ""
