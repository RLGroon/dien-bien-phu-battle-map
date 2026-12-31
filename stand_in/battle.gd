extends Node
## MADE FOR THIS EXCERPT. A small stand-in for the full game's battle, so that the map has something true to report. Men are points that walk, look and
## fire. It has no 3D soldiers, no cover search, no grenades and no medics, and its numbers are guesses made to give the map a fair fight.
##
## What it does honestly, because the map depends on it: a man sees another only along a clear line over the real shape of the hill (_sees).

const Data := preload("res://map/base_data.gd")

const SIGHT_M := 220.0
const EYE_OPEN := 1.6                    # metres over the ground
const EYE_TRENCH := 0.35                 # a man in a trench has only his head and shoulders over the edge
const WALK := {"fr": 2.4, "vm": 1.5}     # metres a second
const GAP_M := 2.0                       # between two men on their places
const HALT_M := 70.0                     # an attacker who sees a Frenchman this near stops now and then to fire
const IN_TRENCH := 0.6                   # a man in a trench is hit 6 times where one in the open is hit 10 times
const AIM := {"fr": 0.75, "vm": 1.25}    # evens out the numbers, so that the hill can be lost and can be held
const DEAD_SHARE := 0.55                 # so many of the men who are hit are killed; the others are wounded, out of the fight, and cost no ticket
const GUNS := {                          # range in metres, seconds between two aimed shots, chance to hit a man in the open close by
	"rifle": [130.0, 4.0, 0.20], "smg": [55.0, 2.2, 0.17], "mg": [170.0, 1.3, 0.10]}
const KIND := {"mat49": "smg", "thompson": "smg", "type50": "smg", "fm2429": "mg", "m1919": "mg", "zb26": "mg"}   # (all others: rifle)

var men: Array = []
var units: Array = []
var running := false
var _t := 0.0
var trench_map: RefCounted
var losses := {"fr_dead": 0, "vm_dead": 0, "fr_wounded": 0, "vm_wounded": 0}
var goal := Vector2.ZERO                 # what the attackers go for
var luck := RandomNumberGenerator.new()
var _g: RefCounted
var _ways := AStar2D.new()               # the trenches as a net of points 2 m apart or less
var _spots := PackedVector2Array()       # places in the trenches where a man can stand
var _turn := 0


func setup(hill: RefCounted, start_number := 0) -> void:
	_g = hill.ground
	trench_map = hill.trenches
	if start_number != 0:
		luck.seed = start_number
	else:
		luck.randomize()
	_build_ways()
	for p: RefCounted in hill.pieces:    # two men on each machine gun, as in the game; they belong to no unit
		if p.kind == "ring" and str(p.name).begins_with("MG"):
			for i in 2:
				_man("fr", "m1919" if i == 0 else "mas36", p.pts[0] + Vector2(i * 1.2 - 0.6, 0))["trench"] = true
	running = true


# ------------------------------------------------------------------ what the map and the rules ask

func _active(m: Dictionary) -> bool:
	return m["up"]


func _sees(a: Dictionary, b: Dictionary) -> bool:
	var p: Vector3 = a["node"].position
	var q: Vector3 = b["node"].position
	var flat := Vector2(q.x - p.x, q.z - p.z)
	var far := flat.length()
	if far > SIGHT_M:
		return false
	if far < 8.0:
		return true
	var from := p.y + (EYE_TRENCH if a["trench"] else EYE_OPEN)
	var to := q.y + (EYE_TRENCH if b["trench"] else 1.3)
	var steps := int(far / 2.5)
	for i in range(1, steps):
		var k := float(i) / steps
		if _g.at(p.x + flat.x * k, p.z + flat.y * k) > lerpf(from, to, k):
			return false
	return true


## The one order of the game. `kind`: "go" (take up a defence round the point), "attack" (the enemy is known there) or "exact" (stay just there).
func order_unit(u: Dictionary, at: Vector3, kind := "go") -> void:
	u["order"] = kind
	u["at"] = at
	u["t0"] = _t
	var up: Array = (u["men"] as Array).filter(_active)
	var spots := _places(Vector2(at.x, at.z), up.size(), kind == "exact", u)
	for i in up.size():
		up[i]["spot"] = spots[i]
		up[i]["way"] = _way(_flat(up[i]), spots[i])
		up[i]["ordered"] = true
		up[i]["state"] = "walk"


func add_unit(side: String, count: int, area: Dictionary, kind: String, type: String) -> Dictionary:
	var u := {"id": units.size() + 1, "name": "unit %d" % (units.size() + 1), "side": side, "men": [], "order": "", "at": area["at"], "t0": _t, "kind": kind, "type": type, "spawn": area}
	for gun: String in Data.guns_for(side, kind, count):
		var half: Vector2 = area["size"] * 0.5
		var m := _man(side, gun, Vector2(area["at"].x + luck.randf_range(-half.x, half.x), area["at"].z + luck.randf_range(-half.y, half.y)))
		m["aside"] = luck.randf_range(-18.0, 18.0)
		u["men"].append(m)
	units.append(u)
	return u


func hit(m: Dictionary) -> void:
	if not m["up"]:
		return
	m["up"] = false
	m["state"] = "down"
	losses[m["side"] + ("_dead" if luck.randf() < DEAD_SHARE else "_wounded")] += 1


# ------------------------------------------------------------------ the men

func _man(side: String, gun: String, q: Vector2) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	var m := {"side": side, "node": node, "gun": gun, "state": "fight", "pt": 0, "up": true, "trench": false, "way": PackedVector2Array(), "fire_at": _t + luck.randf_range(0.0, 3.0), "halt": 0.0, "aside": 0.0}
	men.append(m)
	_put(m, q)
	return m


static func _flat(m: Dictionary) -> Vector2:
	return Vector2(m["node"].position.x, m["node"].position.z)


func _put(m: Dictionary, q: Vector2) -> void:
	m["node"].position = Vector3(q.x, _g.at(q.x, q.y), q.y)


func _physics_process(delta: float) -> void:
	if not running:
		return
	_t += delta
	trench_map.now = _t
	_turn = (_turn + 1) % 15
	for i in men.size():
		var m: Dictionary = men[i]
		if not m["up"]:
			continue
		_walk(m, delta)
		if i % 15 == _turn:                # (each man thinks four times a second, not all in one picture)
			_think(m)


func _walk(m: Dictionary, delta: float) -> void:
	var way: PackedVector2Array = m["way"]
	if way.is_empty() or m["halt"] > _t:
		return
	var q := _flat(m)
	var step: float = WALK[m["side"]] * delta
	while not way.is_empty() and step > 0.0:
		var d := q.distance_to(way[0])
		q = q.move_toward(way[0], step)
		step -= d
		if step >= 0.0:
			way.remove_at(0)
	m["way"] = way
	_put(m, q)
	if way.is_empty():
		m.erase("ordered")
		m["state"] = "fight"


func _think(m: Dictionary) -> void:
	var q := _flat(m)
	if not (m["way"].is_empty() and m["side"] == "fr" and m.has("known")):   # (a man who stands still stays where he is)
		var id: int = trench_map.stretch_at(q)
		m["trench"] = id >= 0 or (m["trench"] and m["way"].is_empty() and not m.has("spot"))
		m["stretch"] = id
		m["known"] = true
	if m["side"] == "fr" and int(m.get("stretch", -1)) >= 0:
		trench_map.held_until[m["stretch"]] = _t + trench_map.KEEP_S
	if m["side"] == "vm" and m["way"].is_empty():
		_go_on(m, q)
	if _t >= m["fire_at"]:
		_fire(m, q)


## An attacker goes for the summit in a wide line, and closes in near it.
func _go_on(m: Dictionary, q: Vector2) -> void:
	var to := goal - q
	if to.length() < 14.0:
		return
	var next := q + to.normalized() * minf(12.0, to.length())
	if to.length() > 45.0:
		next += to.normalized().orthogonal() * m["aside"] * luck.randf_range(0.0, 0.35)
	m["way"] = PackedVector2Array([next])


## Fires at the nearest enemy he sees. A man in a trench is hit far less often, and so is one far away.
func _fire(m: Dictionary, q: Vector2) -> void:
	var gun: Array = GUNS[KIND.get(m["gun"], "rifle")]
	m["fire_at"] = _t + gun[1] * luck.randf_range(0.7, 1.3)
	var near: Array = []
	for o: Dictionary in men:
		if o["up"] and o["side"] != m["side"]:
			var d := _flat(o).distance_to(q)
			if d <= gun[0]:
				near.append([d, o])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in mini(near.size(), 5):
		var o: Dictionary = near[k][1]
		if not _sees(m, o):
			continue
		if m["side"] == "fr":              # (the map is told: this one was seen just now, here)
			o["seen_t"] = _t
			o["seen_p"] = o["node"].position
		elif near[k][0] < HALT_M and luck.randf() < 0.6:
			m["halt"] = _t + luck.randf_range(1.5, 4.0)
		var chance: float = gun[2] * (1.0 - 0.8 * near[k][0] / gun[0]) * (IN_TRENCH if o["trench"] else 1.0) * AIM[m["side"]]
		if not m["way"].is_empty() and m["halt"] <= _t:
			chance *= 0.4                  # (fired on the move)
		if luck.randf() < chance:
			hit(o)
		return


# ------------------------------------------------------------------ places and ways

## A place for each man round a point: in the trenches near it, and in the open when there is no room. "exact": close together on the point itself.
func _places(at: Vector2, count: int, exact: bool, u: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	var taken := PackedVector2Array()
	for m: Dictionary in men:
		if m["up"] and m["side"] == u["side"] and m.has("spot") and not m in u["men"]:
			taken.append(m["spot"])
	if not exact:
		var near := Array(_spots).filter(func(q: Vector2) -> bool: return q.distance_to(at) <= 28.0)
		near.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
		for q: Vector2 in near:
			if out.size() == count:
				return out
			if _free(q, taken) and _free(q, out):
				out.append(q)
	var i := 0
	while out.size() < count:              # (a sunflower pattern: even gaps, growing outward)
		var q := at + Vector2.from_angle(i * 2.39996) * GAP_M * 0.62 * sqrt(i)
		i += 1
		if i > 4000 or _free(q, out) and _free(q, taken):
			out.append(q)
	return out


static func _free(q: Vector2, others: PackedVector2Array) -> bool:
	for o in others:
		if o.distance_squared_to(q) < GAP_M * GAP_M * 0.9:
			return false
	return true


## Along the trenches when that is not much longer than straight over the open.
func _way(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := _ways.get_closest_point(from)
	var b := _ways.get_closest_point(to)
	var line := _ways.get_point_path(a, b)
	var far := from.distance_to(_ways.get_point_position(a)) + to.distance_to(_ways.get_point_position(b))
	for i in line.size() - 1:
		far += line[i].distance_to(line[i + 1])
	if line.is_empty() or far > from.distance_to(to) * 1.8 + 10.0:
		return PackedVector2Array([to])
	line.append(to)
	return line


func _build_ways() -> void:
	var ends := {}                         # stretch -> the numbers of its points
	for s: Dictionary in trench_map.stretches:
		var line: PackedVector2Array = s["line"]
		var ids: Array = []
		for i in line.size():
			var id := _ways.get_point_count()
			_ways.add_point(id, line[i])
			if not ids.is_empty():
				_ways.connect_points(ids[-1], id)
			ids.append(id)
			if _free(line[i], _spots):
				_spots.append(line[i])
		ends[s["id"]] = ids
	for s: Dictionary in trench_map.stretches:
		for n: int in s["neighbours"]:     # (joined where the two come nearest to each other)
			var best := [INF, 0, 0]
			for a: int in ends[s["id"]]:
				for b: int in ends[n]:
					var d := _ways.get_point_position(a).distance_to(_ways.get_point_position(b))
					if d < best[0]:
						best = [d, a, b]
			_ways.connect_points(best[1], best[2])
