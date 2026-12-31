extends Node
## MADE FOR THIS EXCERPT, cut down from the game's own file. Mortar and artillery fire called on the map and paid with points. The prices, the number of rounds and the
## size of the danger circle are the game's. How a round hurts is simpler: by distance and by trench, where the game follows single fragments.

const SIDE := "fr"

var sk: Node
var fight: Node
var tactical: CanvasLayer
var rounds: Array = []         # [when it lands, where, how far it reaches]


func setup(skirmish: Node) -> void:
	sk = skirmish
	fight = sk.fight


func kinds() -> Dictionary:
	return sk.settings["strikes"]


## Nobody further than this from the place clicked can be hit.
func danger_m(id: String) -> float:
	return float(kinds()[id]["spread_m"]) + float(kinds()[id]["reach_m"])


## Why this strike cannot be called now, "" when it can.
func why(id: String) -> String:
	if not fight.running or sk.rules.winner != "":
		return "the fight is over"
	if float(sk.rules.points[SIDE]) < int(kinds()[id]["points"]):
		return "too few points"
	return ""


func call_strike(id: String, at: Vector3) -> bool:
	var e: Dictionary = kinds()[id]
	if why(id) != "" or not sk.rules.pay(SIDE, int(e["points"])):
		return false
	var t: float = fight._t + float(e["lands_s"])
	for i in int(e["rounds"]):
		var off := Vector2.from_angle(fight.luck.randf() * TAU) * float(e["spread_m"]) * sqrt(fight.luck.randf())
		rounds.append([t, Vector2(at.x, at.z) + off, float(e["reach_m"])])
		t += fight.luck.randf_range(e["gap_s"][0], e["gap_s"][1])
	tactical.add_strike(e["name"], Vector2(at.x, at.z), danger_m(id), float(e["lands_s"]), rounds[-1][0] - fight._t)
	return true


func own_men_in(at: Vector2, r: float) -> int:
	return fight.men.filter(func(m: Dictionary) -> bool: return m["up"] and m["side"] == SIDE and Vector2(m["node"].position.x, m["node"].position.z).distance_to(at) <= r).size()


## A round hurts men of both sides.
func _physics_process(_delta: float) -> void:
	for e: Array in rounds.filter(func(r: Array) -> bool: return r[0] <= fight._t):
		rounds.erase(e)
		for m: Dictionary in fight.men:
			var d := Vector2(m["node"].position.x, m["node"].position.z).distance_to(e[1])
			if m["up"] and d < e[2] and fight.luck.randf() < 0.85 * pow(1.0 - d / e[2], 1.5) * (0.3 if m["trench"] else 1.0):
				fight.hit(m)
