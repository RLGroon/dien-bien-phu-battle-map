extends Node
## FROM THE GAME. From the tactical map to the soldiers: keeps a path of points for each unit and hands one point after the other to the one order
## function of the battle, order_unit(). It gives no orders to single men.
##
## THE PLAYER ONLY SAYS "GO HERE" (give). What the unit does there is decided here, from what its side knows (_kind_for):
##   the enemy is known at the point (the trench there is held by him or contested, or he was seen near it): "attack";
##   nobody known there: "go", which means take up the defence round the point;
##   Alt held: "exact", stay exactly here, no search for cover.
## If the enemy turns up at the point while the unit is on its way, "go" becomes "attack". Clearing a trench the unit is in is started by the soldier
## code itself (hill_clear.gd).
##
## WAYPOINTS: all points but the last are only passed. The unit is sent to each with "exact", so that it comes to the point itself and does not look for cover
## all round it, and gets the next one when most of its men or its leader are there (waypoint_share, leader_there_m), or half of them and no more came for PASS_WAIT_S (so the last men do not cut the
## corner). If not even half of it gets there in the time its way should take, it goes on to the next one all the same (the log says "late").
##
## The path is kept in the unit's own data, u["path"]. An order from anywhere else (the scene, the test controls) ends it.
## All numbers are guesses, named here so they can be tuned.

const PASS_SHARE := 0.9        # so many of the men have to be at the last point
static var pass_share := float(preload("res://map/base_data.gd").num("trench", "waypoint_share"))   # at a waypoint: most of its men ...
static var leader_m := float(preload("res://map/base_data.gd").num("trench", "leader_there_m"))     # ... or its leader, the first man of the unit, this near it
const PASS_WAIT_S := 12.0      # ... or half of them and nobody more for this long (one man who is stuck does not hold up the unit)
const PASS_R := 8.0            # metres from the waypoint that count as there; a man on his place for this order counts as there too
const LATE_S := 45.0           # late: this long and a second more for each LATE_M of the straight way
const LATE_M := 1.0
const LOOK_S := 0.5
const FOE_NEAR_M := 12.0       # an enemy seen this near the point: the unit attacks

var fight: Node
var sightings: Node            # enemy_sightings.gd
var log: Array = []            # every order given: {"t", "unit", "by", "what": "go here", "stay" or "waypoint" from the player, "next", "late" or "enemy there" from this file, "kind", "at"}
var _next := 0.0


func setup(the_fight: Node, the_sightings: Node) -> void:
	fight = the_fight
	sightings = the_sightings


## THE ORDER FROM THE MAP. `stay`: Alt held. `add`: Shift held, the point is put behind the ones the unit already has.
func give(u: Dictionary, at: Vector3, stay := false, add := false, by := "player") -> void:
	var leg := {"at": at, "stay": stay}
	log.append({"t": fight._t, "unit": u["id"], "by": by, "what": "waypoint" if add else ("stay" if stay else "go here"), "kind": "", "at": at})
	var path := path_of(u)
	if add and not path.is_empty() and not path["done"]:
		(path["legs"] as Array).append(leg)
		if int(path["k"]) == (path["legs"] as Array).size() - 2:
			_send(u, "waypoint")   # (the point it is going to was the last one, now it is only passed)
		return
	if add and path.is_empty() and str(u["order"]) != "" and not _there(u, u["at"], PASS_SHARE):
		u["path"] = {"legs": [{"at": u["at"], "stay": u["order"] == "exact"}, leg], "k": 0, "done": false}   # (still on its way with an order from elsewhere)
	else:
		u["path"] = {"legs": [leg], "k": 0, "done": false}
	_send(u, "order")


## The unit's path, {} when it has none or got another order since.
func path_of(u: Dictionary) -> Dictionary:
	if not u.has("path"):
		return {}
	var path: Dictionary = u["path"]
	if path.has("sent") and (float(path["sent"][0]) != float(u["t0"]) or path["sent"][1] != u["at"] or path["sent"][2] != u["order"]):
		u.erase("path")
		return {}
	return path


## The points still before the unit, the one it is going to first: [{"at", "stay", "n": its number, from 1}].
func points_left(u: Dictionary) -> Array:
	var path := path_of(u)
	if path.is_empty():
		return [] if str(u["order"]) == "" else [{"at": u["at"], "stay": u["order"] == "exact", "n": 1}]
	var out: Array = []
	for k in range(int(path["k"]), (path["legs"] as Array).size()):
		out.append({"at": path["legs"][k]["at"], "stay": path["legs"][k]["stay"], "n": k + 1})
	return out


static func up(u: Dictionary, the_fight: Node) -> Array:
	return (u["men"] as Array).filter(func(m: Dictionary) -> bool: return is_instance_valid(m["node"]) and the_fight._active(m))


## `share` of the unit's men are at the point, or on the places they took for this order.
func _there(u: Dictionary, at: Vector3, share: float) -> bool:
	var n := up(u, fight).size()
	return n > 0 and _come(u, at) >= share * n


## The unit's leader is its first man, or the next one still up when he is down.
func _leader_there(u: Dictionary, at: Vector3) -> bool:
	var ms := up(u, fight)
	return not ms.is_empty() and _flat((ms[0]["node"] as Node3D).global_position, at) <= leader_m


## How many are there.
func _come(u: Dictionary, at: Vector3) -> int:
	return up(u, fight).filter(func(m: Dictionary) -> bool: return on_place(m) or _flat((m["node"] as Node3D).global_position, at) <= PASS_R).size()


static func on_place(m: Dictionary) -> bool:
	return m["state"] == "fight" and int(m.get("pt", -1)) >= 0 and not m.has("ordered")


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## The enemy is known at the point `at`.
func foe_at(at: Vector3) -> bool:
	var q := Vector2(at.x, at.z)
	if fight.trench_map != null:
		var id: int = fight.trench_map.stretch_at(q, 1.0)
		if id >= 0 and fight.trench_map.holder(id, "fr") in ["enemy", "contested"]:
			return true
	return sightings != null and (sightings.list() as Array).any(func(e: Dictionary) -> bool: return _flat(e["at"], at) <= FOE_NEAR_M)


func _kind_for(path: Dictionary) -> String:
	var k := int(path["k"])
	var leg: Dictionary = path["legs"][k]
	var last := k == (path["legs"] as Array).size() - 1
	if last and leg["stay"]:
		return "exact"
	return "attack" if foe_at(leg["at"]) else ("go" if last else "exact")


## Hands the point the path is at to the soldier code.
func _send(u: Dictionary, why: String) -> void:
	var path: Dictionary = u["path"]
	var at: Vector3 = path["legs"][int(path["k"])]["at"]
	var kind := _kind_for(path)
	var ms := up(u, fight)
	var mid: Vector3 = ms.reduce(func(a: Vector3, m: Dictionary) -> Vector3: return a + (m["node"] as Node3D).global_position, Vector3.ZERO) / maxf(ms.size(), 1.0)
	fight.order_unit(u, at, kind)
	path["sent"] = [u["t0"], at, kind]
	path["until"] = fight._t + LATE_S + _flat(mid, at) / LATE_M
	path.erase("most")
	log.append({"t": fight._t, "unit": u["id"], "by": "map", "what": why, "kind": kind, "at": at})


func _physics_process(_delta: float) -> void:
	if fight == null or not is_instance_valid(fight) or not fight.running:
		return
	if fight._t < _next and _next - fight._t <= LOOK_S:
		return
	_next = fight._t + LOOK_S
	for u: Dictionary in fight.units:
		if u["side"] == "fr":
			_look(u)


func _look(u: Dictionary) -> void:
	var path := path_of(u)
	if path.is_empty() or path["done"]:
		return
	if up(u, fight).is_empty():
		u.erase("path")
		return
	var legs: Array = path["legs"]
	var k := int(path["k"])
	var at: Vector3 = legs[k]["at"]
	if k == legs.size() - 1:
		path["done"] = _there(u, at, PASS_SHARE)
		if not path["done"] and u["order"] == "go" and foe_at(at):
			_send(u, "enemy there")
		return
	var pass_it := _there(u, at, pass_share) or _leader_there(u, at)
	var late: bool = fight._t > float(path["until"])
	if not pass_it and _there(u, at, 0.5):
		if _come(u, at) > int(path.get("most", 0)):
			path["most"] = _come(u, at)
			path["most_t"] = fight._t
		pass_it = late or fight._t - float(path["most_t"]) >= PASS_WAIT_S
	if pass_it or late:
		path["k"] = k + 1
		_send(u, "next" if pass_it else "late")
