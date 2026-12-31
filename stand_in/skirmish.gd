extends Node
## MADE FOR THIS EXCERPT, cut down from the game's own file. It counts men and passes the counts to the real rules (map/skirmish_rules.gd), and brings in the men who
## are called. The attackers buy new units with points by the same rules as the player.

const Rules := preload("res://map/skirmish_rules.gd")
const Markers := preload("res://map/map_markers.gd")
const Data := preload("res://map/base_data.gd")
const LOOK_S := 0.25


## The player's own start place near the front in the full game. Here it only shows on the map, and that it closes when an enemy is near.
class Forward extends RefCounted:
	var open := true


signal ended(score: Dictionary)

var sc: Node
var fight: Node
var rules: RefCounted
var settings := {}
var forward := Forward.new()
var started_at := -1.0
var _next := 0.0
var _from := 0


func setup(scene: Node) -> void:
	sc = scene
	fight = sc.fight
	settings = JSON.parse_string(FileAccess.get_file_as_string("res://data/skirmish.json"))
	settings["strikes"] = Data.part("strikes").duplicate(true)
	settings["strikes"].erase("from")
	rules = Rules.new()
	rules.setup(settings)
	fight.goal = summit_at()


func summit_at() -> Vector2:
	return Vector2(settings["summit"]["at"][0], settings["summit"]["at"][1])


## The defender's first units go to their places; the attack waits for the player.
func begin() -> void:
	for u: Dictionary in settings["defender"]["units"]:
		call_men("fr", int(u["men"]), u["from"], u["to"], u["kind"], true)


func begin_attack() -> bool:
	if started_at >= 0.0:
		return false
	started_at = fight._t
	_next = fight._t + LOOK_S
	for u: Dictionary in settings["attacker"]["units"]:
		call_men("vm", int(u["men"]), u["from"], "", u["kind"], true)
	return true


func men_up(which: String) -> int:
	return fight.men.filter(func(m: Dictionary) -> bool: return m["side"] == which and m["up"]).size()


func can_call(which: String) -> int:
	var most := int(rules.side(which)["most_up"])
	return maxi(0, most - men_up(which)) if most > 0 else 9999


## Returns how many men came. `free`: the units both sides open with.
func call_men(which: String, men: int, marker := "", to := "", kind := "line", free := false) -> int:
	var n := mini(men, can_call(which))
	if n <= 0 or rules.winner != "" or not free and not rules.pay(which, rules.price(which, kind, n)):
		return 0
	var from: String = marker if marker != "" else str(settings["main_spawn"])
	var u: Dictionary = fight.add_unit(which, n, _marker(Markers.FRENCH if which == "fr" else Markers.VIET_MINH, from), kind, Data.unit(which, kind)["name"])
	if to != "":
		fight.order_unit(u, _marker(Markers.ATTACK, to)["at"])
	return n


func _marker(group: String, title: String) -> Dictionary:
	for m: Dictionary in Markers.list(sc.map, group):
		if m["name"] == title:
			return m
	return {}


func _physics_process(_delta: float) -> void:
	if started_at < 0.0 or rules.winner != "" or fight._t < _next:
		return
	_next += LOOK_S
	var there := {"fr": 0, "vm": 0}
	var near := settings["forward_spawn"] as Dictionary
	forward.open = true
	for m: Dictionary in fight.men:
		if m["up"]:
			var q := Vector2(m["node"].position.x, m["node"].position.z)
			there[m["side"]] += int(q.distance_to(summit_at()) <= float(settings["summit"]["radius_m"]))
			if m["side"] == "vm" and q.distance_to(Vector2(near["at"][0], near["at"][1])) <= float(near["close_m"]):
				forward.open = false
	rules.tick(LOOK_S, {"fr": fight.losses["fr_dead"], "vm": fight.losses["vm_dead"]}, there)
	if rules.winner != "":
		_finish()
	else:
		_buy()


## The attackers buy a whole unit whenever they have the points and the room, each time from the next side of the hill.
func _buy() -> void:
	var me: Dictionary = settings["attacker"]
	var kind := "assault" if _from % 2 == 1 else "line"
	if can_call("vm") >= int(me["unit_men"]) and rules.points["vm"] >= rules.price("vm", kind, int(me["unit_men"])):
		call_men("vm", int(me["unit_men"]), me["from"][(_from + 3) % me["from"].size()], "", kind)
		_from += 1


func _finish() -> void:
	fight.running = false
	var why: String = {"summit": "The Viet Minh held the summit for 2 minutes.", "tickets": "The other side has no tickets left.", "time": "Time ran out."}[rules.reason]
	ended.emit({"winner": rules.side(rules.winner)["name"], "why": why, "fr_left": rules.tickets("fr"), "vm_left": rules.tickets("vm"), "fr_dead": rules.dead["fr"], "vm_dead": rules.dead["vm"]})
