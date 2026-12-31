extends RefCounted
## FROM THE GAME. The rules of a skirmish: tickets, the summit count, the time limit, and who has won.
## Only counting: it knows no soldiers, no map and no pictures. stand_in/skirmish.gd tells it four times a second what is going on, and a
## check can do the same with made-up numbers. All numbers come from a settings file (data/skirmish.json).
##
## TICKETS (300 for the attacker, 120 for the defender). A side loses one for each of its men who dies, not when he is wounded. They are NOT a cap on
## how many men it may have or call. The design note says: "You can have 120 tickets and 200 men. It's just that once you lose 120 of them, it's over.
## It's not a cap. It's a measurement of whether or not you're going to lose." Calling men costs points and nothing else.
##
## THE SUMMIT. The attacker holds it while at least one of his men is up within radius_m of it and no defender is. Held for hold_s (2 minutes)
## the attacker has won. While men of both sides are up there the count stands still. When the last attacker there is down or gone he is pushed off:
## with pushed_off "reset" the count goes back to 0, with "pause" it stays where it is and goes on when he is back.
##
## POINTS. Each side has a purse: `start` points, every_10_s more every 10 seconds, per_kill for every
## enemy killed, never more than `most` (guesses). The price of a man's kind of unit
## (kinds in the settings, for a full unit of unit_men, fewer men cost less) is all that calling him takes (100 basic, 120 better, 130 best).
## Map strikes are paid from the same purse with pay().
##
## THE END: a side whose last ticket is gone has lost at once, however many men it has up. Both in the same quarter of a second: the defender has won (a guess). With the time limit on (off as given) the defender also wins when the time is up.

var set_up := {}
var attacker := "vm"
var defender := "fr"
var dead := {"fr": 0, "vm": 0}
var hold := 0.0                # seconds the summit has been held
var summit := "defender"       # "defender" (no attacker there), "attacker" (held) or "contested"
var clock := 0.0               # seconds since the attack began
var winner := ""               # "fr" or "vm" when it is over
var reason := ""               # "summit", "tickets" or "time"
var pushed_off := 0            # how often a count that had begun was broken off
var longest_hold := 0.0
var points := {"fr": 0.0, "vm": 0.0}
var paid := {"fr": 0, "vm": 0}


func setup(settings: Dictionary) -> void:
	set_up = settings
	attacker = settings["attacker"]["side"]
	defender = settings["defender"]["side"]
	for which: String in points:
		var first: Variant = settings["points"]["start"]   # (one number, or one for each side)
		points[which] = float(first[which] if first is Dictionary else first)


func side(which: String) -> Dictionary:
	return set_up["attacker"] if which == attacker else set_up["defender"]


func tickets(which: String) -> int:
	return maxi(0, int(side(which)["tickets"]) - int(dead[which]))


## So many tickets are left from now on (the console, and a crate that gives tickets).
func set_tickets(which: String, left: int) -> void:
	side(which)["tickets"] = maxi(0, left) + int(dead[which])


## What `men` men of a kind cost in points, or -1 when the side has no such kind, or its soldiers do not exist yet ("ready" false).
func price(which: String, kind: String, men: int) -> int:
	var k: Dictionary = side(which)["kinds"].get(kind, {})
	if k.is_empty() or not k["ready"]:
		return -1
	return ceili(float(k["points"]) * men / float(side(which)["unit_men"]) - 0.0001)


## Takes `cost` points from the side's purse. False, and nothing taken, when there are not enough.
func pay(which: String, cost: int) -> bool:
	if cost < 0 or float(points[which]) + 0.0001 < cost:
		return false
	points[which] = float(points[which]) - cost
	paid[which] = int(paid[which]) + cost
	return true


func time_left() -> float:
	return maxf(0.0, float(set_up["time_limit"]["seconds"]) - clock) if set_up["time_limit"]["on"] else INF


## `delta` seconds have passed. `killed` and `there`: men dead so far, and men up on the summit, each {"fr": n, "vm": n}.
func tick(delta: float, killed: Dictionary, there: Dictionary) -> void:
	if winner != "":
		return
	var purse: Dictionary = set_up["points"]
	for which: String in points:
		var foe := "vm" if which == "fr" else "fr"
		var more := delta * float(purse["every_10_s"]) / 10.0 + float(purse["per_kill"]) * maxi(0, int(killed[foe]) - int(dead[foe]))
		points[which] = minf(maxf(float(purse["most"]), float(points[which])), float(points[which]) + more)
	dead = {"fr": int(killed["fr"]), "vm": int(killed["vm"])}
	clock += delta
	if int(there[attacker]) == 0:
		if summit != "defender" and hold > 0.0:
			pushed_off += 1
		summit = "defender"
		if str(set_up["summit"]["pushed_off"]) == "reset":
			hold = 0.0
	elif int(there[defender]) > 0:
		summit = "contested"
	else:
		summit = "attacker"
		hold += delta
		longest_hold = maxf(longest_hold, hold)
	if hold >= float(set_up["summit"]["hold_s"]) - 0.001:
		_over(attacker, "summit")
	elif tickets(attacker) == 0:
		_over(defender, "tickets")
	elif tickets(defender) == 0:
		_over(attacker, "tickets")
	elif time_left() <= 0.001:
		_over(defender, "time")


func _over(who: String, why: String) -> void:
	winner = who
	reason = why
