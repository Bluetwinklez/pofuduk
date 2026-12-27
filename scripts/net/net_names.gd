extends RefCounted
## Keep the order stable. Only the two indices travel across the network.

const ADJECTIVES: Array[String] = [
	"Neşeli", "Meraklı", "Uykucu", "Tüylü", "Minik", "Cesur", "Tatlı", "Şen",
	"Çevik", "Sakin", "Oyuncu", "Zıpır", "Parlak", "Sevimli", "Benekli", "Çizgili",
	"Pırıltılı", "Yumuşak", "Kıvırcık", "Gülümseyen",
]
const ANIMALS: Array[String] = ["Civciv", "Kedi", "Tavşan", "Kurbağa", "Tilki", "Penguen", "Rakun", "Timsah"]
const ANIMAL_IDS: Array[String] = ["chick", "cat", "rabbit", "frog", "fox", "penguin", "raccoon", "crocodile"]
const FIRST_COAT := 8
const MAX_APPEARANCE := 13


static func roll() -> Vector2i:
	return Vector2i(randi_range(0, ADJECTIVES.size() - 1), randi_range(0, ANIMALS.size() - 1))


static func display(adj: int, animal: int, translate: Callable = Callable()) -> String:
	var species := animal_index(animal)
	if adj < 0 or adj >= ADJECTIVES.size() or species < 0:
		return ""
	var first: String = ADJECTIVES[adj]
	var last: String = ANIMALS[species]
	if translate.is_valid():
		first = translate.call(first)
		last = translate.call(last)
	return first + " " + last


static func known_appearance(appearance: int) -> int:
	return appearance if appearance >= 0 and appearance <= MAX_APPEARANCE else 0


static func animal_id(animal: int) -> String:
	var species := animal_index(animal)
	return ANIMAL_IDS[species] if species >= 0 else ""


static func animal_index(appearance: int) -> int:
	if appearance < 0 or appearance > MAX_APPEARANCE:
		return -1
	return appearance - FIRST_COAT if appearance >= FIRST_COAT else appearance


static func appearance_of(id: String, alternate: bool) -> int:
	var index: int = ANIMAL_IDS.find(id)
	return index + FIRST_COAT if alternate and index >= 0 and index <= MAX_APPEARANCE - FIRST_COAT else index
