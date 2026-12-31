extends RefCounted
## Reads the table of tuning numbers, data/base_game.json, once. Numbers live in the file and not in the scripts. The "from" entries say
## which are design decisions and which are guesses still to be tuned.

const FILE := "res://data/base_game.json"

static var _all := {}


static func all() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _all


## One part of the table: "medic", "trench", "text" and so on.
static func part(what: String) -> Dictionary:
	return all()[what]


static func num(what: String, key: String) -> float:
	return float(all()[what][key])


## A kind of unit: {"name", "look", "guns"}; an unknown kind is a line unit.
static func unit(side: String, kind: String) -> Dictionary:
	var of: Dictionary = all()["units"][side]
	return of.get(kind, of["line"])


static func kinds(side: String) -> Array:
	return (all()["units"][side] as Dictionary).keys()


## The weapons of `men` men of a kind, mixed the same way every time (no random draw): the shares of the table, spread through the unit.
static func guns_for(side: String, kind: String, men: int) -> Array:
	var guns: Dictionary = unit(side, kind)["guns"]
	var total := 0.0
	for g: String in guns:
		total += float(guns[g])
	var given := {}
	var out: Array = []
	for i in men:
		var best := ""
		var most := -INF
		for g: String in guns:
			var due := float(guns[g]) / total * (i + 1) - float(given.get(g, 0))
			if due > most + 0.0001:
				most = due
				best = g
		given[best] = int(given.get(best, 0)) + 1
		out.append(best)
	return out
