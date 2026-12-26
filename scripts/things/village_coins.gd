extends "res://scripts/things/coin_field.gd"
## The hidden coins of the village. Real coins for the wallet, but each is found only once: its
## number is kept in the save and it is not placed again on later visits.

## Number of each placed coin in the village's list.
var _numbers: Array[int] = []
var _all := 0


## Places the coins of the list that have not been found yet.
func place_new(positions: PackedVector3Array) -> void:
	_all = positions.size()
	var left := PackedVector3Array()
	for i in positions.size():
		if not Game.has_hub_coin(i):
			_numbers.append(i)
			left.append(positions[i])
	place(left)


func on_collected(index: int, pos: Vector3) -> void:
	Game.mark_hub_coin(_numbers[index])
	super(index, pos)
	var found := 0
	for i in _all:
		found += int(Game.has_hub_coin(i))
	if found == _all:
		Game.toast.emit("Köydeki bütün altınları buldun!")
	else:
		Game.toast.emit(tr("Gizli altın: %d/%d") % [found, _all])
