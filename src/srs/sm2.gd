class_name SM2
extends RefCounted
## Algorithme SuperMemo-2 (P. Wozniak, 1990). Fonctions pures, sans état global.
##
## quality : 0..5
##   0-2 = échec (la carte repart de zéro, l'E-Factor n'est pas modifié)
##   3   = correct mais difficile
##   4   = correct
##   5   = facile
## Les dates sont des numéros de jour (jours depuis l'époque Unix, heure locale).

const MIN_EF := 1.3
const START_EF := 2.5


static func review(state: Dictionary, quality: int, today: int) -> Dictionary:
	quality = clampi(quality, 0, 5)
	var ef := float(state.get("ef", START_EF))
	var reps := int(state.get("reps", 0))
	var interval := int(state.get("interval", 0))
	var lapses := int(state.get("lapses", 0))

	if quality < 3:
		reps = 0
		interval = 1
		lapses += 1
	else:
		reps += 1
		match reps:
			1:
				interval = 1
			2:
				interval = 6
			_:
				interval = maxi(1, roundi(interval * ef))
		var d := 5 - quality
		ef = maxf(MIN_EF, ef + (0.1 - d * (0.08 + d * 0.02)))

	return {
		"ef": snappedf(ef, 0.001),
		"reps": reps,
		"interval": interval,
		"lapses": lapses,
		"due": today + interval,
		"last": today,
	}


## Numéro du jour courant, en heure locale.
static func today() -> int:
	var d := Time.get_date_dict_from_system()
	return int(Time.get_unix_time_from_datetime_dict(d) / 86400)
