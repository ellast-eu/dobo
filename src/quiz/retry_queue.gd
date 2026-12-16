class_name RetryQueue
extends RefCounted
## File de questions d'une séance : chaque élément est posé une fois ; un
## élément raté revient GAP questions plus loin (ou en fin de file s'il en
## reste moins), jusqu'à être trouvé. Pur et testable : pas d'aléatoire ici,
## l'ordre de départ est fourni par l'appelant (déjà mélangé).

const GAP := 3

var _queue: Array = []
var first_try := {}  # clé -> true (trouvé du premier coup) / false
var asked := 0


func _init(items: Array) -> void:
	_queue = items.duplicate()


func is_done() -> bool:
	return _queue.is_empty()


func current() -> Variant:
	return null if _queue.is_empty() else _queue[0]


func remaining() -> int:
	return _queue.size()


## Résultat de la question en cours. `key` identifie l'élément (stats).
func answered(key: String, ok: bool) -> void:
	if _queue.is_empty():
		return
	asked += 1
	if not first_try.has(key):
		first_try[key] = ok
	var item = _queue.pop_front()
	if not ok:
		_queue.insert(mini(GAP, _queue.size()), item)


func first_try_score() -> int:
	return first_try.values().count(true)
